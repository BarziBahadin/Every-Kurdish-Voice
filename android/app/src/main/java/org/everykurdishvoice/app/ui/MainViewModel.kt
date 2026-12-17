package org.everykurdishvoice.app.ui

import android.util.Log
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
import org.everykurdishvoice.app.EkvApplication
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.reminders.Reminder
import java.io.IOException
import java.time.ZonedDateTime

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
    val modelMissing: Boolean = false,
    val wakeOn: Boolean = false,
) {
    /** A question with buttons is open. */
    val asking get() = !listening && (confirming || choices.isNotEmpty() || commands.isNotEmpty() || people.isNotEmpty())
}

class MainViewModel(private val app: AppContainer) : ViewModel() {
    private val listening = MutableStateFlow(false)
    private val live = MutableStateFlow("")
    private val modelMissing = MutableStateFlow(false)
    private var listenJob: Job? = null
    /** The recording is over and its sentence is being carried out. */
    @Volatile private var handling = false
    /** Set by Clear: drop what was heard instead of acting on it. */
    private var discard = false

    val state: StateFlow<UiState> = combine(listening, live, modelMissing, app.assistant.last, app.wakeEnabled) { on, text, missing, last, wake ->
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
            modelMissing = missing,
            wakeOn = wake,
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
        if (before != null && !handling) { before.cancel(); return }
        // The last sentence is still being carried out or answered aloud: stop that, as a new one is coming.
        app.speaker.stop()
        discard = false
        app.assistant.interrupt() // a message still being prepared must not open over the recording
        app.findPhone.stop()
        listenJob = viewModelScope.launch {
            before?.join()
            val recognizer = app.recognizer()
            modelMissing.value = recognizer == null
            if (recognizer == null) return@launch
            app.speaker.stop()
            app.micBusy.value = true
            listening.value = true
            live.value = ""
            val stream = recognizer.open()
            try {
                // Decoding is heavy: keep it off the main thread.
                withContext(Dispatchers.Default) {
                    app.microphone.blocks()
                        .takeWhile { block ->
                            stream.accept(block)
                            live.value = stream.text()
                            !stream.endpoint
                        }
                        .collect()
                }
            } catch (e: IOException) {
                Log.w("MainViewModel", "Microphone stopped", e) // another app took it: use what was heard
            } finally {
                withContext(NonCancellable + Dispatchers.Default) {
                    val text = stream.finish()
                    stream.close()
                    listening.value = false
                    app.micBusy.value = false
                    handling = true
                    try {
                        if (text.isNotBlank() && !discard) app.assistant.handle(text)
                    } finally {
                        handling = false
                    }
                }
            }
        }
    }

    /** «دووبارە گوێ بگرە»: starts once the sentence that asked for it is finished. */
    fun listenAgain() {
        viewModelScope.launch {
            listenJob?.join()
            if (!listening.value) toggleListening()
        }
    }

    /** The big «بەڵێ» / «نەخێر» buttons and the contact choices: same path as speaking them. */
    fun answer(text: String) = tapped { app.assistant.answer(text) }
    fun pick(command: CommandMatch) = tapped { app.assistant.pick(command) }
    fun pickPerson(person: Person) = tapped { app.assistant.pick(person) }

    /** A tap never runs during a recording. */
    private fun tapped(work: suspend () -> Unit) {
        if (!listening.value) viewModelScope.launch(Dispatchers.Default) { work() }
    }

    fun clear() {
        discard = true
        listenJob?.cancel()
        viewModelScope.launch { app.assistant.clear() }
    }

    fun setWake(on: Boolean) = app.setWakeEnabled(on)

    /** A tap on a family member's phone: asks «بەڵێ» first. */
    fun call(person: Person) = tapped { app.assistant.askToCall(person) }

    /** A tap on a reminder's bin: asks «بەڵێ» first. */
    fun remove(reminder: Reminder) = tapped { app.assistant.askToRemove(reminder) }

    /** Upcoming reminders with their spoken-style summary, soonest first. */
    fun reminders(): List<Pair<Reminder, String>> {
        val conversation = app.assistant.router.reminders
        val now = ZonedDateTime.now()
        return conversation.items().map { it to it.summary(conversation.dialect, now) }
    }

    companion object {
        val Factory: ViewModelProvider.Factory = viewModelFactory {
            initializer { MainViewModel((this[ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY] as EkvApplication).container) }
        }
    }
}
