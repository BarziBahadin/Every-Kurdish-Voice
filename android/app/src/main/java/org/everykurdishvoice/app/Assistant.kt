package org.everykurdishvoice.app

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
import org.everykurdishvoice.core.calling.Person

/** One exchange, shown on screen: what was heard and what the app said. */
data class Exchange(val heard: String, val reply: String, val confirming: Boolean, val choices: List<Person>)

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

    suspend fun handle(text: String): Outcome = lock.withLock {
        val outcome = router.handle(text)
        history.record(text, outcome.history)
        var reply = outcome.reply
        outcome.dial?.let { dialer.dial(it) }
        when (val action = outcome.action) {
            is Action.Torch -> device.torch(action.on)?.let { reply = it }
            is Action.Brightness -> device.brightness(action.up)?.let { reply = it }
            Action.Stop -> speaker.stop()
            null -> Unit
        }
        if (reply.isNotBlank()) speaker.speak(reply)
        publish(text, reply)
        outcome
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
        _last.value = Exchange(heard, reply, router.confirming, router.calls.choices)
    }
}
