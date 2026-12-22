package org.everykurdishvoice.app

import android.Manifest
import android.app.KeyguardManager
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import java.lang.ref.WeakReference
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.everykurdishvoice.app.reminders.ReminderReceiver
import org.everykurdishvoice.app.ui.CommandCamera
import org.everykurdishvoice.app.ui.CommandListScreen
import org.everykurdishvoice.app.ui.DialPadScreen
import org.everykurdishvoice.app.ui.Edit
import org.everykurdishvoice.app.ui.EkvTheme
import org.everykurdishvoice.app.ui.FamilySetupScreen
import org.everykurdishvoice.app.ui.FindPhoneAlert
import org.everykurdishvoice.app.ui.FirstStartScreen
import org.everykurdishvoice.app.ui.HealthNotesScreen
import org.everykurdishvoice.app.ui.HistoryScreen
import org.everykurdishvoice.app.ui.MainViewModel
import org.everykurdishvoice.app.ui.RemindersScreen
import org.everykurdishvoice.app.ui.SettingsScreen
import org.everykurdishvoice.app.ui.UiState
import org.everykurdishvoice.app.ui.calm.CalmFrame
import org.everykurdishvoice.app.ui.calm.CheckScreen
import org.everykurdishvoice.app.ui.calm.ConfirmSheet
import org.everykurdishvoice.app.ui.calm.DoneScreen
import org.everykurdishvoice.app.ui.calm.EditScreen
import org.everykurdishvoice.app.ui.calm.FamilyScreen
import org.everykurdishvoice.app.ui.calm.HomeScreen
import org.everykurdishvoice.app.ui.calm.ListeningScreen
import org.everykurdishvoice.app.ui.calm.NotUnderstoodScreen
import org.everykurdishvoice.app.ui.calm.QuestionScreen
import org.everykurdishvoice.app.ui.calm.ReminderScreen
import org.everykurdishvoice.app.ui.calm.WorkingScreen
import org.everykurdishvoice.app.wake.WakeService
import org.everykurdishvoice.core.KurdishVariety
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.VoiceCommands.AppAction
import org.everykurdishvoice.core.commands.googleSearch
import org.everykurdishvoice.core.screen.Newest
import org.everykurdishvoice.core.screen.Page
import androidx.compose.runtime.CompositionLocalProvider
import androidx.lifecycle.compose.LifecycleStartEffect
import org.everykurdishvoice.app.ui.LocalButtonScale
import org.everykurdishvoice.core.screen.ButtonSize

private enum class Screen { MAIN, REMINDERS, HISTORY, SETTINGS, FAMILY_SETUP, HEALTH, COMMANDS, PHOTOS, DIAL_PAD, SELFIE, MAGNIFIER }

/** Pages with names, numbers or what was said: never over the lock screen. */
private val PRIVATE = setOf(Screen.REMINDERS, Screen.HISTORY, Screen.SETTINGS, Screen.FAMILY_SETUP, Screen.HEALTH, Screen.PHOTOS)

/** The only activity. Daily use never leaves the main page; every other page is one tap away. */
class MainActivity : ComponentActivity() {
    private val viewModel: MainViewModel by viewModels { MainViewModel.Factory }

    override fun attachBaseContext(base: Context) = super.attachBaseContext(Locales.wrap(base))

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val shown = container.display.value // applied to this activity by Locales.wrap
        setContent {
            val buttonStep by container.buttonStep.collectAsStateWithLifecycle()
            EkvTheme { CompositionLocalProvider(LocalButtonScale provides ButtonSize.scale(buttonStep)) {
                var screen by rememberSaveable { mutableStateOf(Screen.MAIN) }
                // Over the lock screen only the main page and the command pages show; the rest asks to unlock first.
                val go: (Screen) -> Unit = { target ->
                    viewModel.cancelStart()
                    if (target in PRIVATE && keyguard.isKeyguardLocked) unlockThen { screen = target } else screen = target
                }
                LaunchedEffect(locked.value, screen) { if (locked.value && screen in PRIVATE) screen = Screen.MAIN }
                if (Locales.saved(this@MainActivity) == null) {
                    FirstStartScreen { v -> Locales.save(this@MainActivity, v); recreate() }
                    return@CompositionLocalProvider
                }
                // After the first picture; and again if the model was given back while the app was away.
                LifecycleStartEffect(Unit) {
                    window.decorView.post { container.prepareSpeech() }
                    onStopOrDispose {}
                }
                val state by viewModel.state.collectAsStateWithLifecycle()
                val scope = rememberCoroutineScope()
                var pendingSpeak by remember { mutableStateOf(false) }
                var contacts by remember { mutableStateOf<List<Person>?>(null) }
                /** null until "Delete all my data" ran; then whether everything is gone. */
                var deletedAll by remember { mutableStateOf<Boolean?>(null) }
                /** The last family change could not be saved: shown, and said once until a change works. */
                var familyNotSaved by remember { mutableStateOf(false) }
                val familySaved = { saved: Boolean ->
                    if (!saved && !familyNotSaved) container.sayNotSaved()
                    familyNotSaved = !saved
                }
                // Coming back from the permission question can load them twice: only the newest list counts.
                val loading = remember { Newest() }
                val loadContacts = {
                    val wanted = loading.next()
                    scope.launch { container.contacts.load()?.sortedBy { it.name }.let { if (wanted()) contacts = it } }
                }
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
                        AppAction.FamilyPhotos -> go(Screen.PHOTOS)
                        AppAction.History -> go(Screen.HISTORY)
                        AppAction.ChangeDialect, AppAction.Settings -> go(Screen.SETTINGS)
                        AppAction.TodayReminders -> go(Screen.REMINDERS)
                        AppAction.DialPad -> screen = Screen.DIAL_PAD
                        AppAction.CommandList -> screen = Screen.COMMANDS
                        AppAction.Selfie -> screen = Screen.SELFIE
                        AppAction.Magnifier -> screen = Screen.MAGNIFIER
                        AppAction.ListenAgain -> if (granted(Manifest.permission.RECORD_AUDIO)) { screen = Screen.MAIN; viewModel.listenAgain() }
                        is AppAction.Share -> share(wanted.text)
                        else -> Unit // the rest needs no screen: AppContainer does it
                    }
                }
                val keepScreenOn by container.keepScreenOn.collectAsStateWithLifecycle()
                LaunchedEffect(keepScreenOn) {
                    if (keepScreenOn) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                // The wake service may only start while the app is on screen.
                LaunchedEffect(state.wakeOn) {
                    if (state.wakeOn && granted(Manifest.permission.RECORD_AUDIO)) WakeService.start(this@MainActivity)
                    else WakeService.stop(this@MainActivity)
                }
                val book by container.family.book.collectAsStateWithLifecycle()
                val edit = viewModel.edit
                val page = state.page(edit)
                // A question can come over every page, also after «برادەر»; the page under it stays as it was.
                val over = page == Page.QUESTION || page == Page.EDIT
                val home = { screen = Screen.MAIN }
                // Leaving a question that came while the person was typing keeps the draft.
                val leaveQuestion = { if (edit != null) viewModel.cancelQuestions() else viewModel.clear() }
                LaunchedEffect(state.tapped) { if (state.tapped != null) screen = Screen.MAIN }
                BackHandler(enabled = over || screen != Screen.MAIN || page != Page.HOME) {
                    when {
                        page == Page.EDIT -> viewModel.closeEdit()
                        page == Page.QUESTION -> leaveQuestion()
                        screen == Screen.FAMILY_SETUP || screen == Screen.HEALTH -> screen = Screen.SETTINGS
                        screen != Screen.MAIN -> screen = Screen.MAIN
                        else -> viewModel.clear(seen = page == Page.REMINDER)
                    }
                }
                // Read again after every exchange, on every new page, and as time passes. Kept here and not on Home: read anew
                // there, the reminder came in after the page, moved the buttons, and taps had to wait a second time.
                val nextReminder by produceState<String?>(null, state.reply, locked.value, screen) {
                    while (true) { value = if (locked.value) null else viewModel.nextReminder(); delay(10_000) }
                }
                // Hidden from TalkBack while something covers it.
                Box(if (over) Modifier.clearAndSetSemantics {} else Modifier) { when (screen) {
                    Screen.MAIN, Screen.PHOTOS -> Unit // in the calm frame below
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
                            textStep = display.textStep,
                            onTextStep = container::setTextStep,
                            buttonStep = buttonStep,
                            onButtonStep = container::setButtonStep,
                            onFamilySetup = { go(Screen.FAMILY_SETUP) },
                            whatsApp = whatsApp,
                            onWhatsApp = container::allowWhatsApp,
                            onForgetHome = if (!knowsHome) null else { {
                                if (!container.commands.forgetHome()) container.sayNotSaved()
                                knowsHome = container.commands.knowsHome
                                container.commands.message
                            } },
                            familyDamaged = container.family.damaged.collectAsStateWithLifecycle().value,
                            onHealthNotes = { go(Screen.HEALTH) },
                            deletedAll = deletedAll,
                            onDeleteAll = {
                                scope.launch {
                                    deletedAll = withContext(Dispatchers.Default) { container.deleteAllData() }
                                    knowsHome = container.commands.knowsHome
                                }
                            },
                            onBack = { screen = Screen.MAIN },
                        )
                    }
                    Screen.COMMANDS -> CommandListScreen(container.interfaceKurmanji(), home)
                    Screen.DIAL_PAD -> DialPadScreen(
                        // Codes such as *123# go to the phone's own dial pad: the app dials numbers only.
                        onCall = { number ->
                            if (number.all(Char::isDigit)) viewModel.call(Person(number, number))
                            else container.dialer.openPad(number)
                        },
                        onBack = home,
                    )
                    Screen.SELFIE, Screen.MAGNIFIER -> CommandCamera(selfie = screen == Screen.SELFIE, onClose = home)
                    Screen.HEALTH -> {
                        var records by remember { mutableStateOf(container.commands.healthRecords) }
                        var notSaved by remember { mutableStateOf(false) }
                        HealthNotesScreen(records, container.commands::describe, if (notSaved) container.notSaved() else null, onDelete = { record ->
                            notSaved = !container.commands.delete(record)
                            if (notSaved) container.sayNotSaved()
                            records = container.commands.healthRecords
                        }) { screen = Screen.SETTINGS }
                    }
                    Screen.HISTORY -> {
                        val entries by container.history.entries.collectAsStateWithLifecycle()
                        val failed by container.history.saveFailed.collectAsStateWithLifecycle()
                        LaunchedEffect(Unit) { container.history.refresh() }
                        LaunchedEffect(failed) { if (failed && container.history.takeFailure()) container.sayNotSaved() }
                        HistoryScreen(
                            entries, if (failed) container.notSaved() else null, { container.history.delete(it) },
                            { if (!container.history.deleteAll()) container.sayNotSaved() },
                        ) { screen = Screen.MAIN }
                    }
                    Screen.FAMILY_SETUP -> {
                        FamilySetupScreen(
                            book = book,
                            contacts = contacts,
                            onLoadContacts = {
                                if (granted(Manifest.permission.READ_CONTACTS)) loadContacts()
                                else permissions.launch(arrayOf(Manifest.permission.READ_CONTACTS))
                            },
                            onLink = { person, role -> familySaved(if (role == null) container.family.setEmergency(person) else container.family.link(person, role)) },
                            onUnlink = { person, role -> familySaved(if (role == null) container.family.setEmergency(null) else container.family.unlink(person, role)) },
                            onProfile = { gender, name -> familySaved(container.family.setProfile(gender, name)) },
                            onRemoveFamily = { familySaved(container.family.removeFamily()) },
                            damaged = container.family.damaged.collectAsStateWithLifecycle().value,
                            onDeleteDamaged = { container.family.deleteDamagedBook() },
                            notSaved = if (familyNotSaved) container.notSaved() else null,
                            onBack = { go(Screen.SETTINGS) },
                        )
                    }
                } }
                if (over || screen == Screen.MAIN || screen == Screen.PHOTOS) CalmPages(
                    state, page, edit, nextReminder, family = if (locked.value) null else book.callList(), showFamily = screen == Screen.PHOTOS && !over,
                    onSpeak = {
                        screen = Screen.MAIN
                        if (granted(Manifest.permission.RECORD_AUDIO)) viewModel.toggleListening()
                        else { pendingSpeak = true; permissions.launch(firstRunPermissions()) }
                    },
                    // Under the family page the reminder wasn't seen.
                    onHome = { viewModel.clear(seen = page == Page.REMINDER && screen == Screen.MAIN); screen = Screen.MAIN },
                    go = go,
                )
                if (state.choosing && !state.hides(edit)) ConfirmSheet(
                    if (edit == null) state else state.copy(heard = ""), viewModel::answer, viewModel::pickCallee, viewModel::pick, viewModel::pickPerson, viewModel::help, leaveQuestion, viewModel::startEdit,
                )
                val beeping by container.findPhone.playing.collectAsStateWithLifecycle()
                if (beeping) FindPhoneAlert(container.findPhone::stop)
            } }
        }
    }

    /** The main page in the calm design: one page at a time in one frame, so Help never moves. */
    @Composable
    private fun CalmPages(
        state: UiState, page: Page, edit: Edit?, nextReminder: String?, family: List<Person>?, showFamily: Boolean, onSpeak: () -> Unit, onHome: () -> Unit, go: (Screen) -> Unit,
    ) = CalmFrame(viewModel::help, { go(Screen.SETTINGS) }, if (page == Page.HOME && !showFamily) null else onHome, state.limitNote) {
        val photo: suspend (Person) -> Bitmap? = { container.contacts.photo(it.phone) }
        val commands = { go(Screen.COMMANDS) }
        val hearAgain = { viewModel.hearAgain(listOf(state.stillThere, state.reply).filter { it.isNotBlank() }.joinToString("\n\n")) }
        val right = if (state.offersConfirm) ({ viewModel.correct(state.heard) }) else null
        if (showFamily) {
            val allowed by produceState(granted(Manifest.permission.READ_CONTACTS)) { value = container.permissions.ask(Manifest.permission.READ_CONTACTS) }
            key(allowed) { FamilyScreen(family.orEmpty(), photo, { go(Screen.MAIN); viewModel.call(it) }, { go(Screen.FAMILY_SETUP) }, onSpeak, commands) }
        } else when (page) {
            Page.HOME -> {
                HomeScreen(
                    nextReminder, family, photo, if (state.modelMissing) stringResource(R.string.model_missing) else null, onSpeak, viewModel::call,
                    onFamily = { go(Screen.PHOTOS) }, onFamilySetup = { go(Screen.FAMILY_SETUP) },
                    onReminders = { viewModel.cancelQuestions(); go(Screen.REMINDERS) }, onHistory = { go(Screen.HISTORY) }, onWhatCanISay = commands,
                )
            }
            Page.LISTENING -> ListeningScreen(state.heard, onSpeak)
            Page.WORKING -> WorkingScreen(state.heard, onSpeak)
            Page.QUESTION -> QuestionScreen(
                state.reply, state.yesNo[0], state.yesNo[1], if (state.calling) state.callee else null, state.calling,
                { if (locked.value) null else photo(it) },
                // While a text is being corrected, a second pencil would throw away the draft.
                if (edit == null) state.heard else "", state.kurmanji, state.stillThere,
                onYes = { viewModel.answer(state.yesNo[0]) }, onNo = { viewModel.answer(state.yesNo[1]) }, onHearAgain = hearAgain, onEdit = viewModel::startEdit,
            )
            Page.EDIT -> EditScreen(
                edit?.draft.orEmpty(), state.kurmanji, listOfNotNull(state.tapped, state.reply.takeIf { it.isNotBlank() && it != edit?.over }),
                viewModel::type, viewModel::submitEdit, viewModel::closeEdit,
            )
            Page.REMINDER -> {
                val since by rememberUpdatedState(remember(state.tapped) { SystemClock.elapsedRealtime() })
                DisposableEffect(Unit) { onDispose { if (!isChangingConfigurations) viewModel.leftTapped(SystemClock.elapsedRealtime() - since) } }
                val reminder = state.tapped.orEmpty()
                ReminderScreen(reminder, state.reply, onSpeak, commands) { viewModel.hearAgain(reminder) }
            }
            Page.NOT_UNDERSTOOD -> NotUnderstoodScreen(
                state.reply, state.heard, state.kurmanji, state.stillThere, viewModel::removeFirst, viewModel::startEdit, right,
                onCall = { go(if (family?.isEmpty() == true) Screen.DIAL_PAD else Screen.PHOTOS) },
                onNewReminder = { viewModel.tell(getString(R.string.calm_say_reminder)) }, onGoogle = { searchGoogle(state.heard) },
                onSpeakAgain = onSpeak, onWhatCanISay = commands, onHearAgain = hearAgain,
            )
            Page.DONE -> DoneScreen(
                state.reply, state.done, state.heard, state.kurmanji, state.stillThere, viewModel::removeFirst, viewModel::startEdit,
                onUndo = if (state.undo) viewModel::undo else null,
                onNotificationSettings = if (state.settings) ({ startActivity(Notifications.settingsIntent(this)) }) else null,
                onSpeak, commands, hearAgain,
            )
            Page.CHECK -> CheckScreen(
                state.heard, state.kurmanji, right, viewModel::startEdit, onSpeak, commands,
                onCopy = { getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText(null, state.heard)) },
                onShare = { share(state.heard) }, onHearAgain = { viewModel.hearAgain(state.heard) },
            )
        }
    }

    /**
     * Google's results in a tab over the app, only after a tap. The browser asks Google, so the app needs no internet permission.
     * The empty session is what turns a plain link into such a tab; a browser without tabs opens it as a page.
     */
    private fun searchGoogle(words: String) {
        val link = googleSearch(words) ?: return
        val open = {
            viewModel.leave()
            val session = Bundle().apply { putBinder("android.support.customtabs.extra.SESSION", null) }
            try {
                startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link)).putExtras(session))
            } catch (_: ActivityNotFoundException) {
                viewModel.tell(getString(R.string.calm_google_failed))
            }
        }
        if (keyguard.isKeyguardLocked) unlockThen(open) else open()
    }

    private fun share(text: String) =
        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null))

    private val askPermission = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { container.permissions.answered() }

    // From start to stop, not resume to pause: a permission question pauses the activity while a command waits for it.
    override fun onStart() {
        super.onStart()
        container.device.activity = WeakReference(this)
        container.permissions.launch = askPermission::launch
        ContextCompat.registerReceiver(this, unlocked, IntentFilter(Intent.ACTION_USER_PRESENT), ContextCompat.RECEIVER_NOT_EXPORTED)
    }

    /** The activity shows over the lock screen; this says whether it is locked now. */
    private val locked = mutableStateOf(false)
    private val keyguard by lazy { getSystemService(KeyguardManager::class.java) }

    /** Unlocking with the app on screen resumes nothing: Android says so with USER_PRESENT. */
    private val unlocked = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) { locked.value = keyguard.isKeyguardLocked }
    }

    override fun onResume() {
        super.onResume()
        locked.value = keyguard.isKeyguardLocked
        viewModel.checkReminders()
        openedReminder(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    /** A tapped reminder: shown once, not again on rotation or from Recents. */
    private fun openedReminder(intent: Intent) {
        val title = intent.getStringExtra(ReminderReceiver.EXTRA_TITLE) ?: return
        intent.removeExtra(ReminderReceiver.EXTRA_TITLE)
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        viewModel.opened(title, intent.getLongExtra(ReminderReceiver.EXTRA_AT, System.currentTimeMillis()))
    }

    /** Asks for the PIN or fingerprint, then runs [then]. */
    private fun unlockThen(then: () -> Unit) = keyguard.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
        override fun onDismissSucceeded() {
            locked.value = false
            then()
        }
    })

    override fun onStop() {
        unregisterReceiver(unlocked)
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
