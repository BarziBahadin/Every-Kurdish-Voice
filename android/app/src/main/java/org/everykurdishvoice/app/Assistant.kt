package org.everykurdishvoice.app

import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.everykurdishvoice.app.calling.Dialer
import org.everykurdishvoice.app.device.DeviceActions
import org.everykurdishvoice.app.speech.Speaker
import org.everykurdishvoice.core.Hints
import org.everykurdishvoice.core.Outcome
import org.everykurdishvoice.core.PersonalData
import org.everykurdishvoice.core.Router
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.calling.FamilyFile
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.speech.SpokenText
import org.everykurdishvoice.core.speech.Voice
import java.time.Instant
import java.time.ZoneId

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
    /** «کامیان؟» about saved reminders: the numbers that can be tapped. */
    val reminderChoices: List<String> = emptyList(),
    /** The words on the yes and no buttons, in the language of the question. */
    val yesNo: List<String> = listOf("بەڵێ", "نەخێر"),
    /** The buttons for [choices]: with the number when two have the same name. */
    val choiceTitles: List<String> = emptyList(),
    /** The buttons for [commands], in the language of the question. */
    val commandTitles: List<String> = emptyList(),
    /** [reply] is the hint for a request nothing understood: the screen offers «چی بڵێم؟». */
    val hint: Boolean = false,
    /** «ئەمە ڕاستە» would do something for [heard]. */
    val offersConfirm: Boolean = false,
    /** [reply] ends with something only the phone's notification settings can fix. */
    val settings: Boolean = false,
    /** The sentence, or the tap, is being carried out. */
    val working: Boolean = false,
    /** [reply] says that a reminder was just saved, changed or deleted. */
    val done: Boolean = false,
    /** ... and a new one can be deleted again. */
    val undo: Boolean = false,
    /** The reminder from before the person corrected the text still rings. */
    val stillThere: String = "",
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
    /** Of the interface language, for «نەمتوانی پاشەکەوتی بکەم». */
    private val replyDialect: () -> Dialect,
) {
    private val lock = Mutex()
    private val _last = MutableStateFlow(Exchange("", "", confirming = false, choices = emptyList()))
    val last: StateFlow<Exchange> = _last
    private val _tapped = MutableStateFlow<String?>(null)
    /** Reminders whose notification was tapped, until they were seen. Apart from [last], so nothing erases them. */
    val tapped: StateFlow<String?> = _tapped

    val waiting get() = router.waiting

    /** Stops a command still at work, such as a message being prepared: a newer sentence, a recording or Clear came. */
    fun interrupt() = router.commands.interrupt()

    suspend fun handle(text: String): Outcome {
        interrupt()
        return finish(lock.withLock {
            val answers = router.isAnswer(text)
            hideButtons(if (answers) null else text)
            try {
                carryOut(text, router.handle(text), answers = answers)
            } finally {
                stopped()
            }
        })
    }

    /** A tap on «بەڵێ», «نا» or a name: as if said, unless the question is gone or something is still at work. */
    suspend fun answer(text: String) = tap { if (router.waiting) carryOut(text, router.handle(text, tapped = true), tapped = true) else null }

    /** The History entry of the last sentence said, not of a yes or no: a correction replaces it. */
    private var entry: String? = null

    /** The text being corrected, from when the person began to type. */
    class Edited internal constructor(internal val router: Router.Edited, internal val entry: String?)

    fun edited() = Edited(router.edited(), entry)

    /**
     * «ئەمە ڕاستە», or saved corrected text: as if said, but it cancels an open question instead of answering it, and replaces
     * the misheard History entry. Unchanged text or a second tap only says the reply again. [from]: see [Edited].
     * [accepted]: it is being carried out; otherwise the phone was busy and the text must be kept.
     */
    suspend fun correct(text: String, from: Edited? = null, accepted: () -> Unit = {}) {
        if (!lock.tryLock()) return
        val done = try {
            accepted()
            val shown = _last.value
            hideButtons()
            val corrected = router.correct(text, shown.reply, from?.router)
            if (corrected == null) _last.value = shown // unchanged text of an older sentence: nothing happens
            corrected?.let { outcome ->
                if (from != null) entry = from.entry
                if (!outcome.again) return@let carryOut(text.trim(), outcome, corrected = true)
                if (outcome.reply.isNotBlank()) speaker.speak(outcome.reply)
                publish(text.trim(), outcome.reply.ifBlank { shown.reply }, hint = shown.hint && outcome.reply == shown.reply)
                null
            }
        } finally {
            stopped()
            lock.unlock()
        }
        done?.let { finish(it) }
    }

    /** A tap on one of the closest commands. */
    suspend fun pick(command: CommandMatch) = tap { router.pick(command)?.let { carryOut(command.spec.title, it, tapped = true) } }

    /** A tap on one of the people a call could go to. Not as if said: «هاوار» is also a name. */
    suspend fun pickCall(person: Person) = tap { router.pickCall(person)?.let { carryOut(person.name, it, tapped = true) } }

    /** A tap on a person for a message. It still asks «بەڵێ». */
    suspend fun pick(person: Person) = tap { router.pick(person)?.let { carryOut(person.name, it, tapped = true) } }

    private suspend fun tap(work: suspend () -> Done?) {
        if (!lock.tryLock()) return
        val done = try {
            hideButtons()
            work().also { if (it == null) publish("", "") } // older than 60 s: take it off the screen
        } finally {
            stopped()
            lock.unlock()
        }
        done?.let { finish(it) }
    }

    /** While the phone works, only Help and Home stay, and they stop the work. [said]: a new sentence; null for an answer or a tap. */
    private fun hideButtons(said: String? = null) {
        val shown = if (said == null) _last.value else Exchange(said, "", confirming = false, choices = emptyList())
        _last.value = shown.copy(working = true, hint = false, confirming = false, choices = emptyList(), commands = emptyList(), people = emptyList(), commandAsked = false, reminderChoices = emptyList())
    }

    /** Work that was cancelled halfway, such as a wake command when the person taps Speak, must not look busy for ever. */
    private fun stopped() { if (_last.value.working) publish(_last.value.heard, "") }

    private class Done(val heard: String, val outcome: Outcome, val speaking: Job?)

    /** Under the [lock]: history (of what was said, not of taps), the spoken reply and the screen. */
    private suspend fun carryOut(text: String, outcome: Outcome, tapped: Boolean = false, corrected: Boolean = false, answers: Boolean = false): Done {
        if (outcome.cancelled) {
            publish("", "")
            return Done("", outcome, null)
        }
        // After a yes the screen keeps the sentence it was about, so that can still be corrected.
        val heard = if (tapped || answers) _last.value.heard else text
        if (!tapped) history.record(text, outcome.history, replacing = if (corrected) entry else null).let { if (!answers) entry = it }
        val kurmanji = SpokenText.voiceFor(text) == Voice.KURMANJI
        var reply = outcome.reply
        // As on iOS: "saved" only when it was.
        if (corrected && outcome.hint && history.saveFailed.value) reply = Hints.text(replyDialect() == Dialect.KURMANJI)
        when (val action = outcome.action) {
            is Action.Torch -> device.torch(action.on, kurmanji)?.let { reply = it }
            is Action.Brightness -> device.brightness(action.up, kurmanji)?.let { reply = it }
            Action.Stop -> speaker.stop()
            null -> Unit
        }
        // Once, after the reply: the sentence was handled but isn't in History, because the phone is full.
        // While a call or question is open it waits for the next sentence.
        if (!tapped && outcome.dial == null && !router.waiting && history.takeFailure()) {
            reply = listOf(reply, Phrase.HISTORY_NOT_SAVED.text(replyDialect())).filter { it.isNotBlank() }.joinToString("\n\n")
        }
        val spoken = listOf(outcome.sayFirst, reply).filter { it.isNotBlank() }.joinToString("\n\n")
        val speaking = if (spoken.isNotBlank()) speaker.speak(spoken) else null
        publish(heard, reply, outcome.hint)
        outcome.app?.let { if (it !in AFTER_REPLY) perform(it) }
        return Done(heard, outcome, speaking)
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
            val failed = if (dial.whatsApp) router.calls.whatsAppFailed else router.calls.notMade
            speaker.speak(failed)
            publish(done.heard, failed)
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

    /** The red Help button: drops every other question and asks «بەڵێ» first, 112 when there is no emergency contact. */
    suspend fun askForHelp() {
        interrupt()
        lock.withLock {
            val reply = router.askForHelp().reply
            speaker.speak(reply)
            publish("", reply)
        }
    }

    /** The bin on a reminder: asks «بەڵێ» before removing it. */
    suspend fun askToRemove(reminder: Reminder) = askToRemove { listOf(reminder) }

    /** Undo for reminders just saved: deleting asks first, as everywhere. */
    suspend fun undo() = askToRemove { router.reminders.added }

    /** Deletes the reminder from before the correction ([Exchange.stillThere]), after «بەڵێ». */
    suspend fun removeFirst() = askToRemove { router.reminders.remaining(router.firstReminders) }

    private suspend fun askToRemove(which: () -> List<Reminder>) {
        interrupt()
        lock.withLock {
            val reminders = which().ifEmpty { return }
            router.calls.clear()
            router.commands.clear()
            router.reminders.propose(reminders, remove = true)
            speaker.speak(router.reminders.message)
            publish("", router.reminders.message)
        }
    }

    /** A tapped suggestion with a fixed reply, such as the time. */
    suspend fun tell(reply: String) {
        interrupt()
        lock.withLock {
            router.clear()
            speaker.speak(reply)
            publish("", reply)
        }
    }

    /** A tapped reminder notification: its words and time, in their own place. */
    suspend fun opened(title: String, at: Long) = lock.withLock {
        router.reminders.opened(title, Instant.ofEpochMilli(at).atZone(ZoneId.systemDefault()))
        _tapped.value = router.reminders.tapped
    }

    /** The tapped reminder left the screen after [shownFor] milliseconds. */
    suspend fun leftTapped(shownFor: Long) = lock.withLock {
        router.reminders.leftTapped(shownFor)
        _tapped.value = router.reminders.tapped
    }

    /** When the app opens: reminders are waiting but the phone would hide or mute them. Only over an empty screen, or the old warning. */
    suspend fun checkDelivery() = lock.withLock {
        val shown = _last.value
        val warned = shown.heard.isBlank() && router.reminders.needsSettings(shown.reply)
        val warning = router.reminders.checkDelivery()
        if (!router.waiting && shown.heard.isBlank() && (shown.reply.isBlank() || warned)) publish("", warning.orEmpty())
    }

    /** About once a second: drops a question nobody answered within 60 s. */
    suspend fun tick() = lock.withLock {
        val before = router.reminders.message
        router.reminders.expireIfDue()
        if (router.calls.expireIfDue()) publish(_last.value.heard, router.calls.notMade)
        if (router.reminders.message != before) publish(_last.value.heard, router.reminders.message)
        if (_last.value.commandAsked && !router.commands.waiting) publish(_last.value.heard, "")
    }

    /** "Delete all my data", between sentences: what was said, the open questions and everything kept on the phone. */
    suspend fun deleteAll(family: FamilyFile): Boolean {
        interrupt()
        return lock.withLock {
            speaker.stop()
            PersonalData.deleteAll(history.log, family, router).also {
                history.refresh()
                entry = null
                _tapped.value = null
                publish("", "")
            }
        }
    }

    /** Opening Reminders: every open question is cancelled, so a later «بەڵێ» does nothing. */
    suspend fun cancelQuestions() {
        interrupt()
        lock.withLock {
            val asked = router.waiting
            router.clear()
            if (asked) publish(_last.value.heard, "")
        }
    }

    /** Home: stops the voice (and so a call not yet dialled), cancels every question and clears the screen, not the History. */
    suspend fun clear() {
        interrupt() // first: the work to stop holds the lock
        lock.withLock {
            router.clear()
            speaker.stop()
            publish("", "")
        }
    }

    private fun publish(heard: String, reply: String, hint: Boolean = false) {
        val commands = router.commands
        val asked = commands.waiting
        val shown = if (asked) commands.choices else emptyList()
        val done = router.reminders.settled && reply.startsWith(router.reminders.message)
        _last.value = Exchange(
            heard, reply, router.confirming, router.calls.choices, router.calls.confirming, router.calls.pending,
            commands = shown, people = if (asked) commands.people else emptyList(), commandAsked = asked,
            reminderChoices = if (router.reminders.confirming) emptyList() else router.reminders.answers, // yes and no are the sheet's own buttons
            yesNo = router.yesNo, choiceTitles = router.calls.choiceTitles, commandTitles = shown.map { it.spec.title(commands.latin) }, hint = hint, offersConfirm = router.offers(heard),
            settings = router.reminders.needsSettings(reply),
            done = done, undo = done && router.reminders.added.isNotEmpty(),
            stillThere = if (heard.isBlank()) "" else router.stillThere.orEmpty(),
        )
    }

    private companion object {
        /** These use the speaker or the microphone. */
        val AFTER_REPLY = setOf(VoiceCommands.AppAction.ListenAgain, VoiceCommands.AppAction.FindPhone)
    }
}
