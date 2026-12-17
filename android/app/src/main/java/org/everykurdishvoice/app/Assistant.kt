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
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.commands.VoiceCommands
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
    /** «کامیان؟»: the closest commands, when the app was not sure. */
    val commands: List<CommandMatch> = emptyList(),
    /** Who a message could go to. */
    val people: List<Person> = emptyList(),
    /** One of the 100 commands waits for an answer. */
    val commandAsked: Boolean = false,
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
    /** Does what a spoken command asks of the app itself. */
    private val perform: (VoiceCommands.AppAction) -> Unit,
) {
    private val lock = Mutex()
    private val _last = MutableStateFlow(Exchange("", "", confirming = false, choices = emptyList()))
    val last: StateFlow<Exchange> = _last

    val waiting get() = router.waiting

    /** Stops a command still at work, such as a message being prepared: a newer sentence, a recording or Clear came. */
    fun interrupt() = router.commands.interrupt()

    suspend fun handle(text: String): Outcome {
        interrupt()
        return finish(lock.withLock {
            hideButtons()
            carryOut(text, router.handle(text))
        })
    }

    /** A tap on «بەڵێ», «نا» or a name: as if said, unless the question is gone or something is still at work. */
    suspend fun answer(text: String) = tap { if (router.waiting) carryOut(text, router.handle(text), tapped = true) else null }

    /** A tap on one of the closest commands. */
    suspend fun pick(command: CommandMatch) = tap { router.pick(command)?.let { carryOut(command.spec.title, it, tapped = true) } }

    /** A tap on a person for a message. It still asks «بەڵێ». */
    suspend fun pick(person: Person) = tap { router.pick(person)?.let { carryOut(person.name, it, tapped = true) } }

    private suspend fun tap(work: suspend () -> Done?) {
        if (!lock.tryLock()) return
        val done = try {
            hideButtons()
            work().also { if (it == null) publish("", "") } // older than 60 s: take it off the screen
        } finally {
            lock.unlock()
        }
        done?.let { finish(it) }
    }

    /** The question is being answered: while the phone works, only Clear stays, and it stops the work. */
    private fun hideButtons() {
        _last.value = _last.value.copy(confirming = false, choices = emptyList(), commands = emptyList(), people = emptyList(), commandAsked = false)
    }

    private class Done(val heard: String, val outcome: Outcome, val speaking: Job?)

    /** Under the [lock]: history (of what was said, not of taps), the spoken reply and the screen. */
    private suspend fun carryOut(text: String, outcome: Outcome, tapped: Boolean = false): Done {
        if (outcome.cancelled) {
            publish("", "")
            return Done(text, outcome, null)
        }
        if (!tapped) history.record(text, outcome.history)
        val kurmanji = SpokenText.voiceFor(text) == Voice.KURMANJI
        var reply = outcome.reply
        when (val action = outcome.action) {
            is Action.Torch -> device.torch(action.on, kurmanji)?.let { reply = it }
            is Action.Brightness -> device.brightness(action.up, kurmanji)?.let { reply = it }
            Action.Stop -> speaker.stop()
            null -> Unit
        }
        val speaking = if (reply.isNotBlank()) speaker.speak(reply) else null
        publish(text, reply)
        outcome.app?.let { if (it !in AFTER_REPLY) perform(it) }
        return Done(text, outcome, speaking)
    }

    /** As on iOS: say the reply first, so a call, a beep or the microphone doesn't cut it off. Clear or Stop meanwhile cancels it. */
    private suspend fun finish(done: Done): Outcome {
        val dial = done.outcome.dial
        val later = done.outcome.app?.takeIf { it in AFTER_REPLY }
        if (dial == null && later == null) return done.outcome
        done.speaking?.join()
        if (done.speaking?.isCancelled == true) return done.outcome
        later?.let(perform)
        if (dial != null && !dialer.dial(dial)) lock.withLock {
            speaker.speak(CallConversation.WHATSAPP_FAILED)
            publish(done.heard, CallConversation.WHATSAPP_FAILED)
        }
        return done.outcome
    }

    /** A tap on a family member: asks «بەڵێ» first, exactly as a spoken request. */
    suspend fun askToCall(person: Person) {
        interrupt()
        lock.withLock {
            router.reminders.clear()
            router.commands.clear()
            val reply = router.calls.confirm(person).message
            speaker.speak(reply)
            publish("", reply)
        }
    }

    /** The bin on a reminder: asks «بەڵێ» before removing it. */
    suspend fun askToRemove(reminder: Reminder) {
        interrupt()
        lock.withLock {
            router.calls.clear()
            router.commands.clear()
            router.reminders.propose(reminder, remove = true)
            speaker.speak(router.reminders.message)
            publish("", router.reminders.message)
        }
    }

    /** About once a second: drops a question nobody answered within 60 s. */
    suspend fun tick() = lock.withLock {
        val before = router.reminders.message
        router.reminders.expireIfDue()
        if (router.reminders.message != before) publish(_last.value.heard, router.reminders.message)
        if (_last.value.commandAsked && !router.commands.waiting) publish(_last.value.heard, "")
    }

    suspend fun clear() {
        interrupt() // first: the work to stop holds the lock
        lock.withLock {
            router.clear()
            speaker.stop()
            publish("", "")
        }
    }

    private fun publish(heard: String, reply: String) {
        val commands = router.commands
        val asked = commands.waiting
        _last.value = Exchange(
            heard, reply, router.confirming, router.calls.choices, router.calls.confirming, router.calls.pending,
            commands = if (asked) commands.choices else emptyList(), people = if (asked) commands.people else emptyList(), commandAsked = asked,
        )
    }

    private companion object {
        /** These use the speaker or the microphone. */
        val AFTER_REPLY = setOf(VoiceCommands.AppAction.ListenAgain, VoiceCommands.AppAction.FindPhone)
    }
}
