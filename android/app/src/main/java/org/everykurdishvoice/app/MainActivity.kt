package org.everykurdishvoice.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlinx.coroutines.launch
import org.everykurdishvoice.app.ui.CommandCamera
import org.everykurdishvoice.app.ui.CommandListScreen
import org.everykurdishvoice.app.ui.ConfirmSheet
import org.everykurdishvoice.app.ui.DialPadScreen
import org.everykurdishvoice.app.ui.EkvTheme
import org.everykurdishvoice.app.ui.FamilyPhotosScreen
import org.everykurdishvoice.app.ui.FamilySetupScreen
import org.everykurdishvoice.app.ui.FindPhoneAlert
import org.everykurdishvoice.app.ui.HistoryScreen
import org.everykurdishvoice.app.ui.MainScreen
import org.everykurdishvoice.app.ui.MainViewModel
import org.everykurdishvoice.app.ui.RemindersScreen
import org.everykurdishvoice.app.ui.SettingsScreen
import org.everykurdishvoice.app.wake.WakeService
import org.everykurdishvoice.core.KurdishVariety
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import java.lang.ref.WeakReference

private enum class Screen { MAIN, REMINDERS, HISTORY, SETTINGS, FAMILY_SETUP, COMMANDS, PHOTOS, DIAL_PAD, SELFIE, MAGNIFIER }

/** The only activity. Design A: daily use never leaves the main page; every other page is one tap away. */
class MainActivity : ComponentActivity() {
    private val viewModel: MainViewModel by viewModels { MainViewModel.Factory }

    override fun attachBaseContext(base: Context) = super.attachBaseContext(Locales.wrap(base))

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val shown = container.display.value // applied to this activity by Locales.wrap
        setContent {
            EkvTheme {
                var screen by rememberSaveable { mutableStateOf(Screen.MAIN) }
                val state by viewModel.state.collectAsStateWithLifecycle()
                val scope = rememberCoroutineScope()
                var pendingSpeak by remember { mutableStateOf(false) }
                var contacts by remember { mutableStateOf<List<Person>?>(null) }
                val loadContacts = { scope.launch { contacts = container.contacts.load()?.sortedBy { it.name } } }
                val permissions = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
                    if (pendingSpeak && granted(Manifest.permission.RECORD_AUDIO)) viewModel.toggleListening()
                    pendingSpeak = false
                    if (state.wakeOn && granted(Manifest.permission.RECORD_AUDIO)) WakeService.start(this@MainActivity)
                    if (screen == Screen.FAMILY_SETUP) loadContacts()
                }
                val display by container.display.collectAsStateWithLifecycle()
                LaunchedEffect(display) { if (display != shown) recreate() }
                val action by container.screenAction.collectAsStateWithLifecycle()
                LaunchedEffect(action) {
                    val wanted = action ?: return@LaunchedEffect
                    container.screenAction.value = null
                    when (wanted) {
                        AppAction.FamilyPhotos -> screen = Screen.PHOTOS
                        AppAction.History -> screen = Screen.HISTORY
                        AppAction.ChangeDialect -> screen = Screen.SETTINGS
                        AppAction.TodayReminders -> screen = Screen.REMINDERS
                        AppAction.DialPad -> screen = Screen.DIAL_PAD
                        AppAction.CommandList -> screen = Screen.COMMANDS
                        AppAction.Selfie -> screen = Screen.SELFIE
                        AppAction.Magnifier -> screen = Screen.MAGNIFIER
                        AppAction.ListenAgain -> if (granted(Manifest.permission.RECORD_AUDIO)) viewModel.listenAgain()
                        is AppAction.Share -> startActivity(
                            Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, wanted.text), null),
                        )
                        else -> Unit // the rest needs no screen: AppContainer does it
                    }
                }
                // The wake service may only start while the app is on screen.
                LaunchedEffect(state.wakeOn) {
                    if (state.wakeOn && granted(Manifest.permission.RECORD_AUDIO)) WakeService.start(this@MainActivity)
                    else WakeService.stop(this@MainActivity)
                }
                BackHandler(enabled = screen != Screen.MAIN) { screen = if (screen == Screen.FAMILY_SETUP) Screen.SETTINGS else Screen.MAIN }
                val home = { screen = Screen.MAIN }
                when (screen) {
                    Screen.MAIN -> {
                        val book by container.family.book.collectAsStateWithLifecycle()
                        MainScreen(
                            state = state,
                            onSpeak = {
                                if (granted(Manifest.permission.RECORD_AUDIO)) viewModel.toggleListening()
                                else { pendingSpeak = true; permissions.launch(firstRunPermissions()) }
                            },
                            onClear = viewModel::clear,
                            family = book.callList(),
                            onCall = viewModel::call,
                            onFamilySetup = { screen = Screen.FAMILY_SETUP },
                            onReminders = { screen = Screen.REMINDERS },
                            onHistory = { screen = Screen.HISTORY },
                            onSettings = { screen = Screen.SETTINGS },
                        )
                    }
                    Screen.REMINDERS -> RemindersScreen(
                        // Read again after every exchange, so a removal shows at once.
                        items = remember(state.reply, state.confirming) { viewModel.reminders() },
                        onRemove = viewModel::remove,
                        onBack = home,
                    )
                    Screen.SETTINGS -> {
                        val whatsApp by container.whatsAppAllowed.collectAsStateWithLifecycle()
                        var knowsHome by remember { mutableStateOf(container.commands.knowsHome) }
                        SettingsScreen(
                            variety = Locales.saved(this@MainActivity) ?: KurdishVariety.SORANI,
                            wakeOn = state.wakeOn,
                            onVariety = { v -> Locales.save(this@MainActivity, v); recreate() },
                            onWake = { on ->
                                if (on && !granted(Manifest.permission.RECORD_AUDIO)) permissions.launch(firstRunPermissions())
                                viewModel.setWake(on)
                            },
                            onFamilySetup = { screen = Screen.FAMILY_SETUP },
                            whatsApp = whatsApp,
                            onWhatsApp = container::allowWhatsApp,
                            onForgetHome = if (!knowsHome) null else { {
                                container.commands.forgetHome()
                                knowsHome = container.commands.knowsHome
                                container.commands.message
                            } },
                            onBack = { screen = Screen.MAIN },
                        )
                    }
                    Screen.COMMANDS -> CommandListScreen(home)
                    Screen.PHOTOS -> {
                        val book by container.family.book.collectAsStateWithLifecycle()
                        val allowed by produceState(granted(Manifest.permission.READ_CONTACTS)) { value = container.permissions.ask(Manifest.permission.READ_CONTACTS) }
                        key(allowed) { FamilyPhotosScreen(book.callList(), { container.contacts.photo(it.phone) }, home) }
                    }
                    Screen.DIAL_PAD -> DialPadScreen(
                        // Codes such as *123# go to the phone's own dial pad: the app dials numbers only.
                        onCall = { number ->
                            if (number.all(Char::isDigit)) viewModel.call(Person(number, number))
                            else container.dialer.openPad(number)
                        },
                        onBack = home,
                    )
                    Screen.SELFIE, Screen.MAGNIFIER -> CommandCamera(selfie = screen == Screen.SELFIE, onClose = home)
                    Screen.HISTORY -> {
                        val entries by container.history.entries.collectAsStateWithLifecycle()
                        HistoryScreen(entries, container.history::delete, container.history::deleteAll) { screen = Screen.MAIN }
                    }
                    Screen.FAMILY_SETUP -> {
                        val book by container.family.book.collectAsStateWithLifecycle()
                        FamilySetupScreen(
                            book = book,
                            contacts = contacts,
                            onLoadContacts = {
                                if (granted(Manifest.permission.READ_CONTACTS)) loadContacts()
                                else permissions.launch(arrayOf(Manifest.permission.READ_CONTACTS))
                            },
                            onLink = { person, role -> if (role == null) container.family.setEmergency(person) else container.family.link(person, role) },
                            onUnlink = { person, role -> if (role == null) container.family.setEmergency(null) else container.family.unlink(person, role) },
                            onProfile = { gender, name -> container.family.setProfile(gender, name) },
                            onBack = { screen = Screen.SETTINGS },
                        )
                    }
                }
                // Over every page: a question can also come after «برادەر».
                if (state.asking) ConfirmSheet(state, viewModel::answer, viewModel::pick, viewModel::pickPerson, onDismiss = viewModel::clear)
                val beeping by container.findPhone.playing.collectAsStateWithLifecycle()
                if (beeping) FindPhoneAlert(container.findPhone::stop)
            }
        }
    }

    private val askPermission = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { container.permissions.answered() }

    // From start to stop, not resume to pause: a permission question pauses the activity while a command waits for it.
    override fun onStart() {
        super.onStart()
        container.device.activity = WeakReference(this)
        container.permissions.launch = askPermission::launch
    }

    override fun onStop() {
        // When the activity starts again, the new one may be there already.
        if (container.device.activity?.get() === this) {
            container.device.activity = null
            container.permissions.launch = null
        }
        super.onStop()
    }

    private fun granted(permission: String) = checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    /** Asked once, together, the first time the user taps Speak. */
    private fun firstRunPermissions() = buildList {
        add(Manifest.permission.RECORD_AUDIO)
        add(Manifest.permission.READ_CONTACTS)
        add(Manifest.permission.CALL_PHONE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) add(Manifest.permission.POST_NOTIFICATIONS)
    }.toTypedArray()
}
