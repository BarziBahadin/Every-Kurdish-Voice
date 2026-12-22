package org.everykurdishvoice.app

import android.app.NotificationManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Process
import android.os.SystemClock
import android.util.Log
import java.io.File
import kotlin.concurrent.thread
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import org.everykurdishvoice.app.audio.Microphone
import org.everykurdishvoice.app.calling.Contacts
import org.everykurdishvoice.app.calling.Dialer
import org.everykurdishvoice.app.calling.FamilyRepository
import org.everykurdishvoice.app.commands.Alarms
import org.everykurdishvoice.app.commands.FindPhoneSound
import org.everykurdishvoice.app.commands.PermissionAsker
import org.everykurdishvoice.app.commands.PhoneDevice
import org.everykurdishvoice.app.device.DeviceActions
import org.everykurdishvoice.app.reminders.AlarmReminderStore
import org.everykurdishvoice.app.speech.Speaker
import org.everykurdishvoice.app.speech.SpeechEngines
import org.everykurdishvoice.app.speech.StreamingRecognizer
import org.everykurdishvoice.app.wake.WakeService
import org.everykurdishvoice.core.KurdishVariety
import org.everykurdishvoice.core.LoadOnce
import org.everykurdishvoice.core.Router
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import org.everykurdishvoice.core.history.HistoryLog
import org.everykurdishvoice.core.reminders.Dialect
import org.everykurdishvoice.core.reminders.Phrase
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.screen.ButtonSize
import org.everykurdishvoice.core.screen.TextSize
import org.everykurdishvoice.core.wake.Deafness

/**
 * Everything the app shares. Models live in app storage (never bundled, never downloaded by the app):
 *   files/streaming/  encoder.onnx decoder.onnx joiner.onnx tokens.txt
 *   files/tts/sorani/ and files/tts/kurmanji/  model.onnx tokens.txt [espeak-ng-data/]
 */
class AppContainer(context: Context) {
    private val app = context.applicationContext
    private val settings = app.getSharedPreferences("settings", Context.MODE_PRIVATE)
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    val streamingDir = File(app.filesDir, "streaming")
    val voicesDir = File(app.filesDir, "tts")

    val microphone = Microphone()
    /** One microphone user at a time: the wake service pauses while the screen is listening. */
    val micBusy = MutableStateFlow(false)
    val wakeEnabled = MutableStateFlow(settings.getBoolean("wake", false))

    /** Speech for «برادەر» that was for an older question, or is the app's own voice. */
    val deafness = Deafness(SystemClock::elapsedRealtime)

    fun setWakeEnabled(on: Boolean) {
        settings.edit().putBoolean("wake", on).apply()
        wakeEnabled.value = on
    }

    /** The live Sorani model. [LoadOnce.hold] it for as long as it is used. */
    val recognizer = LoadOnce({
        val start = SystemClock.elapsedRealtime()
        SpeechEngines.recognizer(streamingDir)?.also {
            val now = SystemClock.elapsedRealtime()
            Log.i(TIMING, "speech model loaded in ${now - start} ms, ready ${now - Process.getStartElapsedRealtime()} ms after the app started")
        }
    }, StreamingRecognizer::close)

    /** The files are on the phone. Says nothing about whether they are loaded, so Speak can record meanwhile. */
    val hasSpeechModel get() = SpeechEngines.AVAILABLE && File(streamingDir, "encoder.onnx").isFile

    /**
     * Loads the speech model once Home is on screen, so the first tap on Speak doesn't wait for it. Only a little below normal
     * priority: the model's own threads inherit it for good, and would write down speech slowly in the background class.
     */
    fun prepareSpeech() {
        if (recognizer.ready || !hasSpeechModel) return
        thread(name = "speech-model") {
            Process.setThreadPriority(Process.THREAD_PRIORITY_DEFAULT + Process.THREAD_PRIORITY_LESS_FAVORABLE)
            recognizer.get()
        }
    }

    val speaker = Speaker(voicesDir, scope) { deafness.deafen() }
    val device = DeviceActions(app)
    val contacts = Contacts(app)
    val family = FamilyRepository(File(app.filesDir, "family.json"))
    val history = HistoryRepository(HistoryLog(File(app.filesDir, "history.json")))
    val reminderStore = AlarmReminderStore(app, File(app.filesDir, "reminders.json"))

    /** Off by default, as on iOS: WhatsApp goes online, so the family decides. */
    val whatsAppAllowed = MutableStateFlow(settings.getBoolean("whatsapp", false))

    fun allowWhatsApp(on: Boolean) {
        settings.edit().putBoolean("whatsapp", on).apply()
        whatsAppAllowed.value = on
    }

    /** The slider in Settings: see [ButtonSize]. Like the language, "Delete all my data" leaves it. */
    val buttonStep = MutableStateFlow(settings.getInt("buttonSizeStep", 0))

    fun setButtonStep(step: Int) {
        settings.edit().putInt("buttonSizeStep", step).apply()
        buttonStep.value = step
    }

    val permissions = PermissionAsker(app)
    val alarms = Alarms(app)
    val findPhone = FindPhoneSound(app, scope)
    /** Built at the first sentence, off the main thread. */
    private val matcher by lazy { CommandMatcher(CommandCatalog.all) }
    private val phone = PhoneDevice(app, device, contacts, permissions, alarms)
    val commands = VoiceCommands({ matcher.match(it) }, File(app.filesDir, "commands.json"), phone)
    val dialer = Dialer(app, phone::unlocked)

    /** Text size and colours, changed by voice. The activity starts again when it changes. */
    val display = MutableStateFlow(Display.load(app))
    /** «شاشەکە با نەکوژێتەوە»: until it is switched off again or the app closes. */
    val keepScreenOn = MutableStateFlow(false)
    /** A page or panel a command asked for; the activity shows it and sets this back to null. */
    val screenAction = MutableStateFlow<AppAction?>(null)

    private fun replyDialect() = when (Locales.saved(app)) {
        KurdishVariety.KURMANJI -> Dialect.KURMANJI
        KurdishVariety.BADINI -> Dialect.BADINI
        else -> Dialect.SORANI
    }

    /** Kurmanji or Badini chosen in Settings: the app's own words without a sentence to follow are Kurmanji. */
    fun interfaceKurmanji() = Locales.saved(app)?.code == "kmr"

    /** «نەمتوانی پاشەکەوتی بکەم»: shown where it happened, and said by [sayNotSaved]. */
    fun notSaved() = Phrase.NOT_SAVED.text(replyDialect())
    fun sayNotSaved() { speaker.speak(notSaved()) }

    /**
     * «هەموو زانیارییەکانم بسڕەوە» in Settings; the list is in docs/privacy.md. Speech models and settings such as the
     * language stay. False when something is still there.
     */
    suspend fun deleteAllData(): Boolean {
        val deleted = assistant.deleteAll(family.store)
        family.refresh()
        // Reminders and alarms already shown. The wake word's notice stays: it says the microphone is on.
        val notifications = app.getSystemService(NotificationManager::class.java)
        val (wake, others) = notifications.activeNotifications.partition { it.id == Notifications.WAKE_ID }
        others.forEach { notifications.cancel(it.tag, it.id) }
        // It may show the last request and reply: starting the running service again shows it without them.
        if (wake.isNotEmpty()) runCatching { WakeService.start(app) } // throws if the app already left the screen
        return deleted
    }

    private fun show(change: Display.() -> Display) = display.update { old -> old.change().also { it.save(app) } }
    fun setTextStep(step: Int) = show { copy(textStep = step) }

    private fun perform(action: AppAction) {
        when (action) {
            AppAction.BiggerText -> show { copy(textStep = (textStep + 1).coerceIn(TextSize.VOICE)) }
            AppAction.SmallerText -> show { copy(textStep = (textStep - 1).coerceIn(TextSize.VOICE)) }
            AppAction.NormalText -> show { copy(textStep = 0) }
            AppAction.KeepScreenOn -> keepScreenOn.value = true
            AppAction.LetScreenSleep -> keepScreenOn.value = false
            AppAction.DarkScreen -> show { copy(dark = true) }
            AppAction.LightScreen -> show { copy(dark = false) }
            is AppAction.Copy -> app.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(null, action.text))
            AppAction.FindPhone -> findPhone.play()
            // Only with the app on screen: it must not open the microphone or a page later, by surprise.
            else -> if (device.activity?.get() != null) screenAction.value = action
        }
    }

    val assistant = Assistant(
        router = Router(
            calls = CallConversation(
                book = family.book.value, contacts = { contacts.load() }, allowWhatsApp = whatsAppAllowed::value, unlocked = dialer::canCall, callsDirectly = { dialer.mayCall },
                interfaceKurmanji = ::interfaceKurmanji,
            ),
            reminders = ReminderConversation(
                reminderStore, delivery = { Notifications.reminderDelivery(app) }, unlocked = phone::unlocked,
                interfaceKurmanji = ::interfaceKurmanji,
            ),
            answers = QuickAnswer(battery = device::battery, unlocked = phone::unlocked),
            commands = commands,
            whatsAppAllowed = whatsAppAllowed::value,
            interfaceKurmanji = ::interfaceKurmanji,
        ),
        history = history,
        speaker = speaker,
        dialer = dialer,
        device = device,
        perform = ::perform,
        replyDialect = ::replyDialect,
    ).also { assistant -> family.onChange = { assistant.router.calls.book = it } }
}

/** Log tag for times only, never words. */
const val TIMING = "EkvTiming"
