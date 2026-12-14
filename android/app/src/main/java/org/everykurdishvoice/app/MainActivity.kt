package org.everykurdishvoice.app

import android.Manifest
import android.content.Context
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlinx.coroutines.launch
import org.everykurdishvoice.app.ui.EkvTheme
import org.everykurdishvoice.app.ui.FamilyScreen
import org.everykurdishvoice.app.ui.FamilySetupScreen
import org.everykurdishvoice.app.ui.HistoryScreen
import org.everykurdishvoice.app.ui.MainScreen
import org.everykurdishvoice.app.ui.MainViewModel
import org.everykurdishvoice.app.ui.RemindersScreen
import org.everykurdishvoice.app.ui.SettingsScreen
import org.everykurdishvoice.app.wake.WakeService
import org.everykurdishvoice.core.KurdishVariety
import org.everykurdishvoice.core.calling.Person
import java.lang.ref.WeakReference

private enum class Screen { MAIN, FAMILY, REMINDERS, HISTORY, SETTINGS, FAMILY_SETUP }

/** The only activity. Design A: daily use never leaves the main page; every other page is one tap away. */
class MainActivity : ComponentActivity() {
    private val viewModel: MainViewModel by viewModels { MainViewModel.Factory }

    override fun attachBaseContext(base: Context) = super.attachBaseContext(Locales.wrap(base))

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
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
                // The wake service may only start while the app is on screen.
                LaunchedEffect(state.wakeOn) {
                    if (state.wakeOn && granted(Manifest.permission.RECORD_AUDIO)) WakeService.start(this@MainActivity)
                    else WakeService.stop(this@MainActivity)
                }
                BackHandler(enabled = screen != Screen.MAIN) { screen = if (screen == Screen.FAMILY_SETUP) Screen.SETTINGS else Screen.MAIN }
                val home = { screen = Screen.MAIN }
                when (screen) {
                    Screen.MAIN -> MainScreen(
                        state = state,
                        onSpeak = {
                            if (granted(Manifest.permission.RECORD_AUDIO)) viewModel.toggleListening()
                            else { pendingSpeak = true; permissions.launch(firstRunPermissions()) }
                        },
                        onAnswer = viewModel::answer,
                        onClear = viewModel::clear,
                        onFamily = { screen = Screen.FAMILY },
                        onReminders = { screen = Screen.REMINDERS },
                        onHistory = { screen = Screen.HISTORY },
                        onSettings = { screen = Screen.SETTINGS },
                    )
                    Screen.FAMILY -> {
                        val book by container.family.book.collectAsStateWithLifecycle()
                        FamilyScreen(
                            people = book.callList(),
                            state = state,
                            onCall = viewModel::call,
                            onAnswer = viewModel::answer,
                            onDismiss = viewModel::clear,
                            onSetup = { screen = Screen.FAMILY_SETUP },
                            onBack = home,
                        )
                    }
                    Screen.REMINDERS -> RemindersScreen(
                        // Read again after every exchange, so a removal shows at once.
                        items = remember(state.reply, state.confirming) { viewModel.reminders() },
                        state = state,
                        onRemove = viewModel::remove,
                        onAnswer = viewModel::answer,
                        onDismiss = viewModel::clear,
                        onBack = home,
                    )
                    Screen.SETTINGS -> SettingsScreen(
                        variety = Locales.saved(this@MainActivity) ?: KurdishVariety.SORANI,
                        wakeOn = state.wakeOn,
                        onVariety = { v -> Locales.save(this@MainActivity, v); recreate() },
                        onWake = { on ->
                            if (on && !granted(Manifest.permission.RECORD_AUDIO)) permissions.launch(firstRunPermissions())
                            viewModel.setWake(on)
                        },
                        onFamilySetup = { screen = Screen.FAMILY_SETUP },
                        onBack = { screen = Screen.MAIN },
                    )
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
                            onBack = { screen = Screen.SETTINGS },
                        )
                    }
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        container.device.activity = WeakReference(this)
    }

    override fun onPause() {
        container.device.activity = null
        super.onPause()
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
