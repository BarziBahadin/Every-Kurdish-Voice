package org.everykurdishvoice.app

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.core.app.NotificationManagerCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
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
import org.everykurdishvoice.app.speech.SpeechEngines
import org.everykurdishvoice.app.speech.Speaker
import org.everykurdishvoice.app.speech.StreamingRecognizer
import org.everykurdishvoice.core.Router
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import org.everykurdishvoice.core.history.HistoryLog
import org.everykurdishvoice.core.reminders.ReminderConversation
import java.io.File

/**
 * Everything the app shares. Models live in app storage (never bundled, never downloaded by the app):
 *   files/streaming/  encoder.onnx decoder.onnx joiner.onnx tokens.txt
 *   files/tts/sorani/ and files/tts/kurmanji/  model.onnx tokens.txt [espeak-ng-data/]
 */
class AppContainer(context: Context) {
    private val app = context.applicationContext
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    val streamingDir = File(app.filesDir, "streaming")
    val voicesDir = File(app.filesDir, "tts")

    val microphone = Microphone()
    /** One microphone user at a time: the wake service pauses while the screen is listening. */
    val micBusy = MutableStateFlow(false)
    val wakeEnabled = MutableStateFlow(app.getSharedPreferences("settings", Context.MODE_PRIVATE).getBoolean("wake", false))

    fun setWakeEnabled(on: Boolean) {
        app.getSharedPreferences("settings", Context.MODE_PRIVATE).edit().putBoolean("wake", on).apply()
        wakeEnabled.value = on
    }

    private val recognizerLock = Mutex()
    private var recognizer: StreamingRecognizer? = null

    /** Loads the live Sorani model once (about a second). null when the files are not on the phone. */
    suspend fun recognizer(): StreamingRecognizer? = recognizerLock.withLock {
        recognizer ?: withContext(Dispatchers.IO) { SpeechEngines.recognizer(streamingDir) }.also { recognizer = it }
    }

    val speaker = Speaker(voicesDir, scope)
    val device = DeviceActions(app)
    val contacts = Contacts(app)
    val dialer = Dialer(app)
    val family = FamilyRepository(File(app.filesDir, "family.json"))
    val history = HistoryRepository(HistoryLog(File(app.filesDir, "history.json")))
    val reminderStore = AlarmReminderStore(app, File(app.filesDir, "reminders.json"))

    private val settings = app.getSharedPreferences("settings", Context.MODE_PRIVATE)
    /** Off by default, as on iOS: WhatsApp goes online, so the family decides. */
    val whatsAppAllowed = MutableStateFlow(settings.getBoolean("whatsapp", false))

    fun allowWhatsApp(on: Boolean) {
        settings.edit().putBoolean("whatsapp", on).apply()
        whatsAppAllowed.value = on
    }

    val permissions = PermissionAsker(app)
    val alarms = Alarms(app)
    val findPhone = FindPhoneSound(app, scope)
    /** Built at the first sentence, off the main thread. */
    private val matcher by lazy { CommandMatcher(CommandCatalog.all) }
    val commands = VoiceCommands({ matcher.match(it) }, File(app.filesDir, "commands.json"), PhoneDevice(app, device, contacts, permissions, alarms))

    /** Text size and colours, changed by voice. The activity starts again when it changes. */
    val display = MutableStateFlow(Display.load(app))
    /** A page or panel a command asked for; the activity shows it and sets this back to null. */
    val screenAction = MutableStateFlow<AppAction?>(null)

    private fun perform(action: AppAction) {
        fun show(change: Display.() -> Display) = display.update { old -> old.change().also { it.save(app) } }
        when (action) {
            AppAction.BiggerText -> show { copy(textStep = (textStep + 1).coerceIn(Display.STEPS)) }
            AppAction.SmallerText -> show { copy(textStep = (textStep - 1).coerceIn(Display.STEPS)) }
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
            calls = CallConversation(book = family.book.value, contacts = { contacts.load() }, allowWhatsApp = whatsAppAllowed::value),
            reminders = ReminderConversation(reminderStore, canNotify = { NotificationManagerCompat.from(app).areNotificationsEnabled() }),
            answers = QuickAnswer(battery = device::battery),
            commands = commands,
            whatsAppAllowed = whatsAppAllowed::value,
        ),
        history = history,
        speaker = speaker,
        dialer = dialer,
        device = device,
        perform = ::perform,
    ).also { assistant -> family.onChange = { assistant.router.calls.book = it } }
}
