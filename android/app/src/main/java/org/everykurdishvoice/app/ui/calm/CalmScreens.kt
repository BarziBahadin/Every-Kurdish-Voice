package org.everykurdishvoice.app.ui.calm

import android.graphics.Bitmap
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.ui.UiState
import org.everykurdishvoice.core.CorrectionTexts
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.screen.settled
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.text.style.TextAlign
import org.everykurdishvoice.app.ui.LocalButtonScale
import org.everykurdishvoice.app.ui.label
import org.everykurdishvoice.app.ui.part
import org.everykurdishvoice.app.ui.side

// The pages of .scratch/ui-v3/round-2.html, all inside the one CalmFrame of MainActivity. They hold no app state.

/** 1. Home. Private things ([nextReminder], [family]) are null over the lock screen. */
@Composable
fun HomeScreen(
    /** One line, such as «دەرمانەکەم بخۆم، سەعات ٥ی ئێوارە»; null when nothing is coming. */
    nextReminder: String?,
    /** Everyone linked, in family order; the first two are shown. */
    family: List<Person>?,
    photo: suspend (Person) -> Bitmap?,
    /** Something a family member must fix, such as the missing speech model. */
    notice: String?,
    onSpeak: () -> Unit,
    onCall: (Person) -> Unit,
    onFamily: () -> Unit,
    onFamilySetup: () -> Unit,
    onReminders: () -> Unit,
    onHistory: () -> Unit,
    onWhatCanISay: () -> Unit,
) = CalmPage(
    // Whatever moves the photos: a tap meant for one person must not reach another.
    shown = listOf(nextReminder == null, family, notice),
    main = { SpeakButton(onSpeak) },
    second = { WhatCanISay(onWhatCanISay) },
) { room ->
    val scale = LocalDensity.current.fontScale.coerceIn(1f, 2.5f)
    val buttons = LocalButtonScale.current
    Column(Modifier.padding(top = 10.dp), Arrangement.spacedBy(12.dp)) {
        if (notice != null) FitText(notice, 20, calm.text, Modifier.fillMaxWidth().background(calm.card, RoundedCornerShape(22.dp)).padding(16.dp), lines = Int.MAX_VALUE)
        if (nextReminder != null) CardRow(nextReminder, Icons.Filled.Notifications, 20, onReminders)
        when {
            family == null -> Unit
            family.isEmpty() -> CardRow(stringResource(R.string.family_setup), Icons.Filled.Groups, 27, onFamilySetup)
            else -> {
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).tap(onFamily).heightIn(min = side(60)),
                    Arrangement.SpaceBetween, Alignment.CenterVertically,
                ) {
                    FitText(stringResource(R.string.family), label(27), calm.text, Modifier.weight(1f))
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, Modifier.size(part(36)), calm.link)
                }
                // The photos give way first, so that History and the reminders stay in view on a small phone.
                val others = 34.dp + (60.dp + 60.dp * scale + 84.dp) * buttons + if (nextReminder == null) 0.dp else 64.dp * scale * buttons + 12.dp
                FamilyTiles(family.take(2), (room - others).coerceIn(96.dp, 212.dp), photo, onCall)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            HomeLink(stringResource(R.string.reminders), Icons.Filled.Notifications, Modifier.weight(1f), onReminders)
            HomeLink(stringResource(R.string.history), Icons.Filled.History, Modifier.weight(1f), onHistory)
        }
    }
}

@Composable
private fun HomeLink(text: String, icon: ImageVector, modifier: Modifier, onClick: () -> Unit) = Column(
    modifier.clip(RoundedCornerShape(22.dp)).background(calm.card).tap(onClick).heightIn(min = side(84)).padding(horizontal = 6.dp, vertical = part(6)),
    Arrangement.Center, Alignment.CenterHorizontally,
) {
    Icon(icon, null, Modifier.size(part(28)), calm.link)
    FitText(text, label(20), calm.text, lines = 2, align = TextAlign.Center)
}

/** Behind «خێزان» on Home, and for «وێنەی خێزانەکەم پیشان بدە»: everyone, two in a row. A tap calls, after «بەڵێ». */
@Composable
fun FamilyScreen(family: List<Person>, photo: suspend (Person) -> Bitmap?, onCall: (Person) -> Unit, onFamilySetup: () -> Unit, onSpeak: () -> Unit, onWhatCanISay: () -> Unit) = CalmPage(
    shown = family,
    main = { SpeakButton(onSpeak) },
    second = { WhatCanISay(onWhatCanISay) },
) {
    Column(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(14.dp)) {
        FitText(stringResource(R.string.family), 36, calm.text, Modifier.semantics { heading() })
        if (family.isEmpty()) FitText(stringResource(R.string.no_family_photos), 27, calm.text, Modifier.fillMaxWidth(), lines = Int.MAX_VALUE)
        family.chunked(2).forEach { FamilyTiles(it, 160.dp, photo, onCall) }
        CardRow(stringResource(R.string.family_setup), Icons.Filled.Groups, 25, onFamilySetup)
    }
}

/** 2. Listening. [words]: the live text so far; its last word can still change, so it is lighter, with dots. */
@Composable
fun ListeningScreen(words: String, onStop: () -> Unit) = CalmPage(
    shown = Unit,
    main = { MainButton(stringResource(R.string.stop), Icons.Filled.Stop, onStop, calm.stop, calm.onStop) },
    second = { Hint(stringResource(R.string.calm_stops_itself)) },
    followEnd = true,
) {
    Row(Modifier.padding(top = 22.dp, bottom = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            for (height in listOf(16, 36, 24, 42, 28, 14)) Box(Modifier.size(7.dp, height.dp).background(calm.bars, CircleShape))
        }
        FitText(stringResource(R.string.listening), 26, calm.grey, Modifier.weight(1f), weight = FontWeight.SemiBold)
    }
    val (sure, last) = settled(words)
    val grey = calm.grey
    FitText(
        buildAnnotatedString { append(sure); withStyle(SpanStyle(grey)) { append(last) } },
        45, calm.text, Modifier.fillMaxWidth(), lines = Int.MAX_VALUE, dotsFrom = sure.length,
    )
}

/** What was heard is being carried out: the words stay, and Speak starts anew. */
@Composable
fun WorkingScreen(words: String, onSpeak: () -> Unit) = CalmPage(shown = Unit, main = { SpeakButton(onSpeak) }, second = {}) {
    FitText(words, 45, calm.text, Modifier.padding(top = 74.dp).fillMaxWidth(), lines = Int.MAX_VALUE)
}

/**
 * 3. "Is this right?": text that was only written down. [onRight] («ئەمە ڕاستە») is null when it would do nothing; then the
 * large button is Speak. Copy and Share wait behind a quiet "More".
 */
@Composable
fun CheckScreen(
    text: String, kurmanji: Boolean, onRight: (() -> Unit)?, onEdit: () -> Unit, onSpeak: () -> Unit, onWhatCanISay: () -> Unit,
    onCopy: () -> Unit, onShare: () -> Unit, onHearAgain: (() -> Unit)?,
) {
    var more by rememberSaveable(text) { mutableStateOf(false) }
    var copied by remember(text) { mutableStateOf(false) }
    CalmPage(
        shown = text to (onRight == null),
        main = { if (onRight == null) SpeakButton(onSpeak) else MainButton(CorrectionTexts.thisIsCorrect(kurmanji), Icons.Filled.Check, onRight) },
        second = {
            if (onRight == null) WhatCanISay(onWhatCanISay)
            else SecondButton(stringResource(R.string.calm_speak_again), Icons.Filled.Mic, onSpeak)
        },
    ) {
        Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            FitText(stringResource(R.string.calm_you_said), 24, calm.grey, Modifier.weight(1f), weight = FontWeight.SemiBold)
            HearAgain(onHearAgain)
        }
        FitText(text, 45, calm.text, Modifier.fillMaxWidth(), lines = Int.MAX_VALUE)
        Spacer(Modifier.weight(1f).heightIn(min = 16.dp))
        if (onRight != null) FitText(stringResource(R.string.calm_is_it_right), 40, calm.link, Modifier.semantics { heading() })
        Column(Modifier.padding(top = 8.dp), Arrangement.spacedBy(10.dp)) {
            CardRow(CorrectionTexts.edit(kurmanji), Icons.Filled.Edit, 20, onEdit)
            if (more) {
                CardRow(stringResource(if (copied) R.string.calm_copied else R.string.calm_copy), Icons.Filled.ContentCopy, 20) { copied = true; onCopy() }
                CardRow(stringResource(R.string.calm_share), Icons.Filled.Share, 20, onShare)
            } else {
                SecondButton(stringResource(R.string.calm_more), Icons.Filled.MoreHoriz, { more = true }, outlined = false)
            }
        }
    }
}

/** Typing the text right. [messages]: what arrived meanwhile, such as a tapped reminder; the draft stays. */
@Composable
fun EditScreen(draft: String, kurmanji: Boolean, messages: List<String>, onType: (String) -> Unit, onDoIt: () -> Unit, onCancel: () -> Unit) = CalmPage(
    shown = Unit,
    main = { MainButton(CorrectionTexts.doIt(kurmanji), Icons.Filled.Check, onDoIt) },
    second = { SecondButton(stringResource(R.string.back), Icons.AutoMirrored.Filled.ArrowBack, onCancel) },
) {
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    val label = CorrectionTexts.edit(kurmanji)
    Column(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(12.dp)) {
        messages.forEach { FitText(it, 22, calm.text, Modifier.fillMaxWidth(), lines = Int.MAX_VALUE) }
        BasicTextField(
            draft, onType,
            Modifier.fillMaxWidth().focusRequester(focus).semantics { contentDescription = label }
                .background(calm.card, RoundedCornerShape(22.dp)).border(2.5.dp, calm.link, RoundedCornerShape(22.dp)).padding(16.dp),
            textStyle = TextStyle(color = calm.text, fontSize = 30.sp, lineHeight = 45.sp, fontWeight = FontWeight.Bold),
            cursorBrush = SolidColor(calm.link),
        )
    }
}

/** 4. A yes/no question. [yes] and [no]: the question's own words, as in `UiState.yesNo`. [person]: who it is about, if anyone. [calling] puts a phone on «بەڵێ». */
@Composable
fun QuestionScreen(
    question: String, yes: String, no: String, person: Person?, calling: Boolean, photo: suspend (Person) -> Bitmap?,
    heard: String, kurmanji: Boolean, stillThere: String,
    onYes: () -> Unit, onNo: () -> Unit, onHearAgain: (() -> Unit)?,
    /** The question may come from a misheard sentence: correcting it replaces the question. */
    onEdit: () -> Unit,
) = CalmPage(
    shown = question to person,
    main = {
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Answer(yes, if (calling) Icons.Filled.Phone else Icons.Filled.Check, calm.yes, calm.onYes, null, Modifier.weight(1f), onYes)
            Answer(no, Icons.Filled.Close, calm.card, calm.text, calm.text, Modifier.weight(1f), onNo)
        }
    },
    second = { Hint(stringResource(R.string.say_yes_or_no)) },
) { room ->
    if (person != null) {
        val size = (room * 0.55f).coerceIn(120.dp, 230.dp)
        Portrait(person, calm.tone1, photo, Modifier.padding(top = 12.dp).size(size).align(Alignment.CenterHorizontally).clip(RoundedCornerShape(36.dp)))
    }
    Spacer(Modifier.weight(1f))
    Said(question, 36, onHearAgain)
    if (stillThere.isNotBlank()) FitText(stillThere, 22, calm.grey, Modifier.padding(top = 12.dp).fillMaxWidth(), lines = Int.MAX_VALUE, weight = FontWeight.Medium)
    Spacer(Modifier.weight(1f))
    HeardCard(heard, kurmanji, onEdit)
}

@Composable
private fun Answer(text: String, icon: ImageVector, fill: Color, ink: Color, edge: Color?, modifier: Modifier, onClick: () -> Unit) {
    val low = LocalLow.current
    val shape = RoundedCornerShape(36.dp)
    Column(
        modifier.height(side(if (low) 100 else 200)).clip(shape).background(fill).then(if (edge == null) Modifier else Modifier.border(3.dp, edge, shape))
            .tap(onClick).padding(horizontal = 12.dp),
        Arrangement.Center, Alignment.CenterHorizontally,
    ) {
        Icon(icon, null, Modifier.size(part(if (low) 36 else 72)), ink)
        FitText(text, label(44), ink)
    }
}

/** The reminder from before the text was corrected still rings: said, with a button that deletes it after «بەڵێ». */
@Composable
private fun StillThere(note: String, onDelete: () -> Unit) {
    if (note.isBlank()) return
    Column(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(8.dp)) {
        FitText(note, 22, calm.text, Modifier.fillMaxWidth(), lines = Int.MAX_VALUE)
        CardRow(stringResource(R.string.calm_delete_first), Icons.Filled.Delete, 25, onDelete)
    }
}

/** The smaller button under a reply. The first one that is not null; else "What can I say?". */
@Composable
private fun AfterReply(onNotificationSettings: (() -> Unit)?, onUndo: (() -> Unit)?, onWhatCanISay: () -> Unit) = when {
    // Before Undo: without it the reminder may not be seen or heard.
    onNotificationSettings != null -> SecondButton(stringResource(R.string.open_settings), Icons.Filled.Settings, onNotificationSettings)
    onUndo != null -> SecondButton(stringResource(R.string.calm_undo), Icons.AutoMirrored.Filled.Undo, onUndo)
    else -> WhatCanISay(onWhatCanISay)
}

/**
 * 5. The app's reply. [done]: a reminder was saved, changed or deleted, so it gets the check mark. [onUndo] and
 * [onNotificationSettings] are null when there is nothing to undo or fix. [stillThere]: see [StillThere].
 */
@Composable
fun DoneScreen(
    message: String, done: Boolean, heard: String, kurmanji: Boolean, stillThere: String,
    onDeleteFirst: () -> Unit, onEdit: () -> Unit, onUndo: (() -> Unit)?, onNotificationSettings: (() -> Unit)?,
    onSpeak: () -> Unit, onWhatCanISay: () -> Unit, onHearAgain: (() -> Unit)?,
) = CalmPage(
    shown = listOf(message, done, stillThere, onUndo == null, onNotificationSettings == null),
    main = { SpeakButton(onSpeak) },
    second = { AfterReply(onNotificationSettings, onUndo, onWhatCanISay) },
) {
    if (done) {
        Row(Modifier.fillMaxWidth().padding(top = 24.dp, bottom = 14.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            Box(Modifier.size(96.dp).background(calm.tone1, CircleShape), Alignment.Center) { Icon(Icons.Filled.Check, null, Modifier.size(62.dp), calm.link) }
            HearAgain(onHearAgain)
        }
        // «باشە، لە بیرم دەبێت.», then what and when on a card.
        val end = message.indexOf(". ").let { if (it < 0) message.length else it + 1 }
        FitText(message.take(end), 40, calm.text, Modifier.fillMaxWidth().semantics { heading() }, lines = Int.MAX_VALUE)
        // Above the card: two doses instead of one must not wait below the fold.
        StillThere(stillThere, onDeleteFirst)
        val detail = message.drop(end).trim()
        if (detail.isNotEmpty()) FitText(
            detail, 28, calm.text, lines = Int.MAX_VALUE,
            modifier = Modifier.padding(vertical = 16.dp).fillMaxWidth().background(calm.card, RoundedCornerShape(28.dp)).padding(horizontal = 20.dp, vertical = 16.dp),
        )
    } else {
        Spacer(Modifier.height(20.dp))
        Said(message, 32, onHearAgain)
        StillThere(stillThere, onDeleteFirst)
    }
    HeardCard(heard, kurmanji, onEdit)
}

/** A reminder whose notification was tapped. It has its own page until it was seen. [older]: a reply it covers. */
@Composable
fun ReminderScreen(reminder: String, older: String, onSpeak: () -> Unit, onWhatCanISay: () -> Unit, onHearAgain: (() -> Unit)?) = CalmPage(
    shown = reminder,
    main = { SpeakButton(onSpeak) },
    second = { WhatCanISay(onWhatCanISay) },
) {
    Icon(Icons.Filled.Notifications, null, Modifier.padding(top = 24.dp, bottom = 14.dp).size(72.dp), calm.link)
    Said(reminder, 36, onHearAgain)
    if (older.isNotBlank()) FitText(older, 22, calm.grey, Modifier.padding(top = 20.dp).fillMaxWidth(), lines = Int.MAX_VALUE, weight = FontWeight.Medium)
}

/** 6. Not understood: three things to tap, or speak again. [message] is what the app said aloud. */
@Composable
fun NotUnderstoodScreen(
    message: String, heard: String, kurmanji: Boolean, stillThere: String, onDeleteFirst: () -> Unit, onEdit: () -> Unit, onRight: (() -> Unit)?,
    /** Only after a tap: the words leave the phone here. */
    onGoogle: () -> Unit, onCall: () -> Unit, onNewReminder: () -> Unit,
    onSpeakAgain: () -> Unit, onWhatCanISay: () -> Unit, onHearAgain: (() -> Unit)?,
) = CalmPage(
    shown = message to stillThere,
    main = { MainButton(stringResource(R.string.calm_speak_again), Icons.Filled.Mic, onSpeakAgain) },
    second = { WhatCanISay(onWhatCanISay) },
) {
    Spacer(Modifier.height(16.dp))
    Said(message, 30, onHearAgain)
    StillThere(stillThere, onDeleteFirst)
    HeardCard(heard, kurmanji, onEdit)
    Column(Modifier.padding(vertical = 10.dp), Arrangement.spacedBy(12.dp)) {
        CardRow(stringResource(R.string.calm_google), Icons.Filled.Search, 27, onGoogle)
        if (onRight != null) CardRow(CorrectionTexts.thisIsCorrect(kurmanji), Icons.Filled.Check, 27, onRight)
        CardRow(stringResource(R.string.calm_call), Icons.Filled.Phone, 27, onCall)
        CardRow(stringResource(R.string.calm_new_reminder), Icons.Filled.Notifications, 27, onNewReminder)
    }
}

/**
 * «کامیان؟»: several people, commands or reminders, one button each; saying the answer works too. Over every page.
 * Help stays at its top, never behind the half second.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ConfirmSheet(
    state: UiState, onAnswer: (String) -> Unit, onCallee: (Person) -> Unit, onCommand: (CommandMatch) -> Unit, onPerson: (Person) -> Unit,
    onHelp: () -> Unit, onDismiss: () -> Unit, onEdit: () -> Unit,
) = ModalBottomSheet(onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = calm.page, dragHandle = null) {
    Column(Modifier.padding(horizontal = 20.dp).padding(top = 12.dp, bottom = 16.dp)) {
        HelpButton(onHelp, Modifier.align(AbsoluteAlignment.Right)) // the same side as on every page
        Guarded(state.reply) {
            Column(Modifier.verticalScroll(rememberScrollState()).padding(top = 12.dp), Arrangement.spacedBy(12.dp)) {
                FitText(state.reply, 30, calm.text, Modifier.fillMaxWidth().semantics { heading() }, lines = Int.MAX_VALUE)
                HeardCard(state.heard, state.kurmanji, onEdit)
                state.choices.forEachIndexed { i, person -> CardRow(state.choiceTitles.getOrElse(i) { person.name }, Icons.Filled.Phone, 27) { onCallee(person) } }
                state.commands.forEachIndexed { i, command -> CardRow(state.commandTitles.getOrElse(i) { command.spec.title }, Icons.Filled.Check, 27) { onCommand(command) } }
                state.reminderChoices.forEach { number -> CardRow(number, Icons.Filled.Notifications, 27) { onAnswer(number) } }
                state.people.forEach { person -> CardRow(person.name, Icons.Filled.Person, 27) { onPerson(person) } }
                val no = state.yesNo[1]
                SecondButton(no, Icons.Filled.Close, { onAnswer(no) })
            }
        }
    }
}
