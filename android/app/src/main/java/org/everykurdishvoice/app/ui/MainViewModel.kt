package org.everykurdishvoice.app.ui

import android.util.Log
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.takeWhile
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.everykurdishvoice.app.AppContainer
import org.everykurdishvoice.app.Assistant
import org.everykurdishvoice.app.EkvApplication
import org.everykurdishvoice.app.audio.Microphone
import org.everykurdishvoice.core.Hints
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.screen.Newest
import org.everykurdishvoice.core.screen.Page
import java.io.IOException
import java.time.ZonedDateTime
import android.os.SystemClock
import kotlinx.coroutines.async
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.onStart
import org.everykurdishvoice.app.TIMING
import org.everykurdishvoice.app.speech.RecognizerStream

data class UiState(
    val listening: Boolean = false,
    /** Live text while speaking, then the final sentence. */
    val heard: String = "",
    val reply: String = "",
    val confirming: Boolean = false,
    val choices: List<Person> = emptyList(),
    /** The question is about a phone call, to [callee]. */
    val calling: Boolean = false,
    val callee: Person? = null,
    /** «کامیان؟»: the closest commands, or who a message could go to. */
    val commands: List<CommandMatch> = emptyList(),
    val people: List<Person> = emptyList(),
    val reminderChoices: List<String> = emptyList(),
    val modelMissing: Boolean = false,
    val wakeOn: Boolean = false,
    val yesNo: List<String> = listOf(YES, NO),
    val choiceTitles: List<String> = emptyList(),
    val commandTitles: List<String> = emptyList(),
    /** [reply] is the hint: show «چی بڵێم؟». */
    val hint: Boolean = false,
    /** The recording stopped at its longest length, not at the end of the sentence. */
    val limitNote: String = "",
    /** «ئەمە ڕاستە» would do something for [heard]. */
    val offersConfirm: Boolean = false,
    /** The interface is Kurmanji: for the correction buttons. */
    val kurmanji: Boolean = false,
    /** Show the button to the phone's notification settings. */
    val settings: Boolean = false,
    /** See [org.everykurdishvoice.app.Exchange]. */
    val working: Boolean = false,
    val done: Boolean = false,
    val undo: Boolean = false,
    val stillThere: String = "",
    /** Reminders whose notification was tapped. */
    val tapped: String? = null,
) {
    /** «کامیان؟»: several people, commands or reminders to tap. */
    val choosing get() = !listening && !confirming && (choices.isNotEmpty() || commands.isNotEmpty() || people.isNotEmpty() || reminderChoices.isNotEmpty())

    /** [edit] hides the question it was opened on, never a newer one. */
    fun page(edit: Edit?) = Page.of(listening, working, confirming && !hides(edit), choosing, tapped != null, edit != null, heard, reply, hint)
    fun hides(edit: Edit?) = edit != null && edit.over == reply
}

/** A correction being typed. [over]: the reply on the screen when it began. */
data class Edit(val draft: String, val over: String, val from: Assistant.Edited)

/** The yes/no words before any question names its own. */
private const val YES = "بەڵێ"
private const val NO = "نەخێر"

class MainViewModel(private val app: AppContainer) : ViewModel() {
    private val listening = MutableStateFlow(false)
    private val live = MutableStateFlow("")
    private val modelMissing = MutableStateFlow(false)
    private val limitNote = MutableStateFlow("")
    private var listenJob: Job? = null
    /** The recording is over and its sentence is being carried out. */
    @Volatile private var handling = false
    /** The tap on Stop. */
    @Volatile private var stopping = false
    /** Set by Clear: drop what was heard instead of acting on it. */
    private var discard = false
    /** The recording about to start: a newer tap cancels it. */
    private val starting = Newest()
    /** Kept here, so no reply, wake command, tapped reminder or turned phone loses it. */
    var edit by mutableStateOf<Edit?>(null)
        private set

    val state: StateFlow<UiState> = combine(listening, live, modelMissing, app.assistant.last, combine(app.wakeEnabled, limitNote, app.assistant.tapped, ::Triple)) { on, text, missing, last, (wake, note, tapped) ->
        UiState(
            listening = on,
            heard = if (on) text else last.heard,
            reply = if (on) "" else last.reply,
            confirming = last.confirming,
            choices = last.choices,
            calling = last.calling,
            callee = last.callee,
            commands = last.commands,
            people = last.people,
            reminderChoices = last.reminderChoices,
            modelMissing = missing,
            wakeOn = wake,
            yesNo = last.yesNo,
            choiceTitles = last.choiceTitles,
            commandTitles = last.commandTitles,
            hint = last.hint && !on,
            limitNote = if (on) "" else note,
            offersConfirm = last.offersConfirm,
            kurmanji = app.interfaceKurmanji(),
            settings = last.settings && !on,
            working = last.working,
            done = last.done,
            undo = last.undo,
            stillThere = last.stillThere,
            tapped = tapped,
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), UiState())

    init {
        viewModelScope.launch {
            while (isActive) { delay(1_000); app.assistant.tick() }
        }
    }

    /** One tap: listen until 3 s of quiet (or a second tap), then act on what was said. */
    fun toggleListening() {
        val before = listenJob?.takeIf { it.isActive }
        if (before != null && !handling) {
            // Stop: what was already recorded is still written down. A third tap ends even that.
            // Not listening yet: it is about to start, and a double tap starts it once.
            if (listening.value) { if (stopping) before.cancel() else stopping = true }
            return
        }
        // The last sentence is still being carried out or answered aloud: stop that, as a new one is coming.
        app.speaker.stop()
        discard = false
        app.assistant.interrupt() // a message still being prepared must not open over the recording
        app.findPhone.stop()
        val wanted = starting.next()
        val tapped = SystemClock.elapsedRealtime()
        listenJob = viewModelScope.launch {
            before?.join()
            if (!wanted()) return@launch
            modelMissing.value = !app.hasSpeechModel
            if (modelMissing.value) return@launch
            app.speaker.stop()
            app.micBusy.value = true
            stopping = false
            listening.value = true
            live.value = ""
            limitNote.value = ""
            app.recognizer.hold()
            // Usually ready since Home came up. If not, recording starts at once and the model catches up, so no word is lost.
            // In the app's scope: Help must not wait for the load.
            val loading = app.scope.async(Dispatchers.IO) { app.recognizer.get() }
            var stream: RecognizerStream? = null
            var samples = 0
            try {
                // Decoding is heavy: keep it off the main thread.
                withContext(Dispatchers.Default) {
                    app.microphone.blocks()
                        .onStart { Log.i(TIMING, "recording ${SystemClock.elapsedRealtime() - tapped} ms after the tap") }
                        .takeWhile { !stopping }
                        .buffer(Channel.UNLIMITED) // at most LIMIT seconds, 1 MB
                        .takeWhile { block ->
                            val open = stream ?: loading.await()?.open()?.also { stream = it } ?: return@takeWhile false
                            open.accept(block)
                            live.value = open.text()
                            samples += block.size
                            !open.endpoint && samples < LIMIT * Microphone.SAMPLE_RATE
                        }
                        .collect()
                    modelMissing.value = loading.await() == null // the files are there but don't load
                }
                if (samples >= LIMIT * Microphone.SAMPLE_RATE) limitNote.value = Hints.limit(LIMIT, app.interfaceKurmanji())
            } catch (e: IOException) {
                Log.w("MainViewModel", "Microphone stopped", e) // another app took it: use what was heard
            } finally {
                withContext(NonCancellable + Dispatchers.Default) {
                    val text = stream?.finish().orEmpty()
                    stream?.close()
                    app.recognizer.letGo()
                    listening.value = false
                    app.micBusy.value = false
                    handling = true
                    try {
                        val outcome = if (text.isNotBlank() && !discard) app.assistant.handle(text) else null
                        // Said only when nothing else was: the sentence ended by itself otherwise.
                        if (!discard && outcome?.reply.isNullOrBlank() && outcome?.cancelled != true && limitNote.value.isNotEmpty()) app.speaker.speak(limitNote.value)
                    } finally {
                        handling = false
                    }
                }
            }
        }
    }

    /** «دووبارە گوێ بگرە»: starts once the sentence that asked for it is finished. */
    fun listenAgain() {
        val wanted = starting.next()
        viewModelScope.launch {
            listenJob?.join()
            if (wanted() && !listening.value) toggleListening()
        }
    }

    /** The big «بەڵێ» / «نەخێر» buttons and the contact choices: same path as speaking them. */
    fun answer(text: String) = tapped { app.assistant.answer(text) }
    fun pick(command: CommandMatch) = tapped { app.assistant.pick(command) }
    fun pickPerson(person: Person) = tapped { app.assistant.pick(person) }
    fun pickCallee(person: Person) = tapped { app.assistant.pickCall(person) }

    /** Opens the text for correcting. */
    fun startEdit() { state.value.let { edit = Edit(it.heard, it.reply, app.assistant.edited()) } }
    fun type(draft: String) { edit = edit?.copy(draft = draft) }
    fun closeEdit() { edit = null }

    /** «باشە، بیکە» under the corrected text. It stays open when the phone is busy. */
    fun submitEdit() {
        val edit = edit?.takeIf { it.draft.isNotBlank() } ?: return
        dropHeard()
        tapped { app.assistant.correct(edit.draft, edit.from) { this.edit = null } }
    }

    /** «ئەمە ڕاستە»: acted on as if said. It starts or drops a question, as a tap does. */
    fun correct(text: String) {
        dropHeard()
        tapped { app.assistant.correct(text) }
    }

    /** The red Help button works at any time: a recording is thrown away, work in progress stops. */
    fun help() {
        limitNote.value = ""
        dropHeard()
        starting.drop()
        edit = null
        discard = true
        listenJob?.cancel()
        app.speaker.stop()
        viewModelScope.launch(Dispatchers.Default) { app.assistant.askForHelp() }
    }

    /** A tap never runs during a recording. */
    private fun tapped(work: suspend () -> Unit) {
        if (listening.value) return
        starting.drop()
        if (!handling) listenJob?.cancel()
        viewModelScope.launch(Dispatchers.Default) { work() }
    }

    /** Home: one tap back to the home screen. The History stays, and so does a tapped reminder that wasn't on the screen ([seen]). */
    fun clear(seen: Boolean = false) {
        limitNote.value = ""
        dropHeard()
        starting.drop()
        edit = null
        if (seen) leftTapped(Long.MAX_VALUE)
        discard = true
        listenJob?.cancel()
        viewModelScope.launch { app.assistant.clear() }
    }

    fun setWake(on: Boolean) = app.setWakeEnabled(on)

    /** A tap on a family member's phone: asks «بەڵێ» first. */
    fun call(person: Person) {
        dropHeard()
        tapped { app.assistant.askToCall(person) }
    }

    /** A tap starts or drops a question: what «برادەر» listening is hearing now was for the old one (Help, Clear, a photo, Reminders). */
    fun dropHeard() = app.deafness.deafen(300)

    /** Opening Reminders cancels every open question, and drops what «برادەر» listening is hearing for it. */
    fun cancelQuestions() {
        dropHeard()
        tapped { app.assistant.cancelQuestions() }
    }

    /** A tapped reminder notification opened the app. */
    fun opened(title: String, at: Long) = viewModelScope.launch(Dispatchers.Default) { app.assistant.opened(title, at) }

    fun leftTapped(shownFor: Long) { viewModelScope.launch(Dispatchers.Default) { app.assistant.leftTapped(shownFor) } }

    fun undo() {
        dropHeard()
        tapped { app.assistant.undo() }
    }

    fun removeFirst() {
        dropHeard()
        tapped { app.assistant.removeFirst() }
    }

    /** The speaker button. Not while the app speaks: a confirmed call waits for the end of its own reply, and starting again would drop it. */
    fun hearAgain(text: String) { if (!app.speaker.speaking.value) app.speaker.speak(text) }

    /** What to say for a new reminder: Android has no page to type one. */
    fun tell(reply: String) {
        dropHeard()
        tapped { app.assistant.tell(reply) }
    }

    /** A tap opens another page: a recording about to start would run behind it, without its Stop button. */
    fun cancelStart() = starting.drop()

    /** The browser opens over the app: its voice and a recording about to start would talk into it. */
    fun leave() {
        dropHeard()
        cancelStart()
        app.speaker.stop()
    }

    /** For Home: the reminder that rings first from now on. */
    suspend fun nextReminder(): String? = withContext(Dispatchers.IO) { app.assistant.router.reminders.nextOne() }

    /** The app came to the front: warn if waiting reminders would be hidden or silent. */
    fun checkReminders() = viewModelScope.launch(Dispatchers.Default) { app.assistant.checkDelivery() }

    /** A tap on a reminder's bin: asks «بەڵێ» first. */
    fun remove(reminder: Reminder) = tapped { app.assistant.askToRemove(reminder) }

    /** Upcoming reminders with their spoken-style summary, soonest first. */
    fun reminders(): List<Pair<Reminder, String>> {
        val conversation = app.assistant.router.reminders
        val now = ZonedDateTime.now()
        return conversation.items().map { it to it.summary(conversation.dialect, now) }
    }

    companion object {
        /** Seconds, as on iOS; the speech model's own 30 s limit (SpeechEngines) never comes first. */
        const val LIMIT = 29

        val Factory: ViewModelProvider.Factory = viewModelFactory {
            initializer { MainViewModel((this[ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY] as EkvApplication).container) }
        }
    }
}
