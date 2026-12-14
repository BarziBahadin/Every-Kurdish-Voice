package org.everykurdishvoice.app

import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.everykurdishvoice.app.calling.Dialer
import org.everykurdishvoice.app.device.DeviceActions
import org.everykurdishvoice.app.speech.Speaker
import org.everykurdishvoice.core.Outcome
import org.everykurdishvoice.core.Router
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.speech.SpokenText
import org.everykurdishvoice.core.speech.Voice

/** One exchange, shown on screen: what was heard and what the app said. */
data class Exchange(
    val heard: String,
    val reply: String,
    val confirming: Boolean,
    val choices: List<Person>,
    /** The question is about a phone call: the screen shows the person and a phone on «بەڵێ». */
    val calling: Boolean = false,
    /** Who the call question is about, for the avatar. */
    val callee: Person? = null,
)

/**
 * Runs a final sentence through the [Router] and carries out the result: history, the spoken reply,
 * the call, the torch. Shared by the screen and the wake-word service, one sentence at a time.
 */
class Assistant(
    val router: Router,
    private val history: HistoryRepository,
    private val speaker: Speaker,
    private val dialer: Dialer,
    private val device: DeviceActions,
) {
    private val lock = Mutex()
    private val _last = MutableStateFlow(Exchange("", "", confirming = false, choices = emptyList()))
    val last: StateFlow<Exchange> = _last

    val waiting get() = router.waiting

    suspend fun handle(text: String): Outcome {
        var speaking: Job? = null
        val outcome = lock.withLock {
            val outcome = router.handle(text)
            history.record(text, outcome.history)
            val kurmanji = SpokenText.voiceFor(text) == Voice.KURMANJI
            var reply = outcome.reply
            when (val action = outcome.action) {
                is Action.Torch -> device.torch(action.on, kurmanji)?.let { reply = it }
                is Action.Brightness -> device.brightness(action.up, kurmanji)?.let { reply = it }
                Action.Stop -> speaker.stop()
                null -> Unit
            }
            if (reply.isNotBlank()) speaking = speaker.speak(reply)
            publish(text, reply)
            outcome
        }
        // As on iOS: say the reply first, so the call doesn't cut it off. Clear or Stop meanwhile cancels the call.
        outcome.dial?.let { dial ->
            speaking?.join()
            if (speaking?.isCancelled == true) return outcome
            if (!dialer.dial(dial)) lock.withLock {
                speaker.speak(CallConversation.WHATSAPP_FAILED)
                publish(text, CallConversation.WHATSAPP_FAILED)
            }
        }
        return outcome
    }

    /** A tap on a family member: asks «بەڵێ» first, exactly as a spoken request. */
    suspend fun askToCall(person: Person) = lock.withLock {
        router.reminders.clear()
        val reply = router.calls.confirm(person).message
        speaker.speak(reply)
        publish("", reply)
    }

    /** The bin on a reminder: asks «بەڵێ» before removing it. */
    suspend fun askToRemove(reminder: Reminder) = lock.withLock {
        router.calls.clear()
        router.reminders.propose(reminder, remove = true)
        speaker.speak(router.reminders.message)
        publish("", router.reminders.message)
    }

    /** About once a second: drops a question nobody answered within 60 s. */
    suspend fun tick() = lock.withLock {
        val before = router.reminders.message
        router.reminders.expireIfDue()
        if (router.reminders.message != before) publish(_last.value.heard, router.reminders.message)
    }

    suspend fun clear() = lock.withLock {
        router.clear()
        speaker.stop()
        publish("", "")
    }

    private fun publish(heard: String, reply: String) {
        _last.value = Exchange(heard, reply, router.confirming, router.calls.choices, router.calls.confirming, router.calls.pending)
    }
}
