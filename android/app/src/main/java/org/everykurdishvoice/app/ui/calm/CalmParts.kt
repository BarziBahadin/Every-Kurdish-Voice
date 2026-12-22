package org.everykurdishvoice.app.ui.calm

import android.graphics.Bitmap
import android.os.SystemClock
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.automirrored.filled.VolumeUp
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.traversalIndex
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.CorrectionTexts
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.screen.TapGuard
import org.everykurdishvoice.core.screen.initial
import androidx.compose.ui.text.style.TextDirection
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.times
import org.everykurdishvoice.app.ui.LocalButtonScale
import org.everykurdishvoice.app.ui.label
import org.everykurdishvoice.app.ui.part
import org.everykurdishvoice.app.ui.side
import org.everykurdishvoice.core.screen.ButtonSize
import kotlin.math.roundToInt

/** See [ButtonSize.low]. */
internal val LocalLow = compositionLocalOf { false }
private val LocalNote = compositionLocalOf { "" }
private val LocalTapGuard = compositionLocalOf { TapGuard(0) }

/**
 * Around every page of the new design: Help top right, always, and Settings (on Home, when [onHome] is null) or Home
 * on the other side. [note]: a small line above the large button. Keep one frame and change the page inside it, so a press on Help survives a change of page.
 */
@Composable
fun CalmFrame(onHelp: () -> Unit, onSettings: () -> Unit, onHome: (() -> Unit)?, note: String = "", page: @Composable () -> Unit) {
    // pointerInput: a tap must not reach a page this covers.
    BoxWithConstraints(Modifier.fillMaxSize().pointerInput(Unit) {}.background(calm.page).safeDrawingPadding()) {
        CompositionLocalProvider(
            LocalLow provides ButtonSize.low(maxHeight.value), LocalNote provides note,
            LocalButtonScale provides ButtonSize.fitting(LocalButtonScale.current, maxHeight.value),
        ) {
            Column {
                Row(Modifier.fillMaxWidth().padding(horizontal = 20.dp, vertical = 4.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                    // On the right in both writing directions, so it never moves; TalkBack still reads it first.
                    val rightToLeft = LocalLayoutDirection.current == LayoutDirection.Rtl
                    if (rightToLeft) HelpButton(onHelp, Modifier.weight(1f, fill = false))
                    Corner(onSettings, onHome)
                    if (!rightToLeft) HelpButton(onHelp, Modifier.weight(1f, fill = false))
                }
                Box(Modifier.weight(1f)) { page() }
            }
        }
    }
}

/** Never behind the [TapGuard]. */
@Composable
internal fun HelpButton(onClick: () -> Unit, modifier: Modifier = Modifier) {
    val help = stringResource(R.string.help)
    val scale = ButtonSize.notSmaller(LocalButtonScale.current)
    Row(
        modifier.semantics { traversalIndex = -1f }.clip(RoundedCornerShape(22.dp)).background(calm.help)
            .clickable(role = Role.Button, onClick = onClick).heightIn(min = 64 * scale.dp).padding(horizontal = 16 * scale.dp),
        Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
    ) {
        // A sign, not a text: it keeps its size and TalkBack skips it.
        Text(
            "SOS", color = calm.onHelp, fontSize = with(LocalDensity.current) { (20 * scale.dp).toSp() }, fontWeight = FontWeight.ExtraBold, maxLines = 1, softWrap = false,
            modifier = Modifier.clearAndSetSemantics {}.border(2.5.dp, calm.onHelp, CircleShape).padding(horizontal = 7.dp, vertical = 3.dp),
        )
        FitText(help, (24 * scale).roundToInt(), calm.onHelp, Modifier.weight(1f, fill = false))
    }
}

@Composable
private fun Corner(onSettings: () -> Unit, onHome: (() -> Unit)?) {
    Guarded(onHome == null) {
        if (onHome == null) {
            Box(Modifier.size(side(64)).clip(CircleShape).tap(onSettings), Alignment.Center) {
                Icon(Icons.Filled.Settings, stringResource(R.string.settings), Modifier.size(part(32)), calm.link)
            }
        } else {
            // Wider only where Help still keeps its own width beside it.
            val widest = (140 * LocalButtonScale.current).coerceAtMost(LocalConfiguration.current.screenWidthDp - 260f).coerceAtLeast(140f)
            Row(
                Modifier.widthIn(min = 64.dp, max = widest.dp).heightIn(min = side(64)).clip(RoundedCornerShape(22.dp)).tap(onHome).padding(horizontal = 6.dp),
                Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
            ) {
                Icon(Icons.Filled.Home, null, Modifier.size(part(30)), calm.link)
                FitText(stringResource(R.string.home), label(22), calm.link, Modifier.weight(1f, fill = false))
            }
        }
    }
}

/** [shown] is what the person sees: when it changes, taps wait half a second and a press already begun is dropped. */
@Composable
internal fun Guarded(shown: Any?, content: @Composable () -> Unit) = key(shown) {
    val guard = remember { TapGuard(SystemClock.uptimeMillis()) }
    CompositionLocalProvider(LocalTapGuard provides guard, content)
}

@Composable
internal fun Modifier.tap(onClick: () -> Unit): Modifier {
    val guard = LocalTapGuard.current
    return clickable(role = Role.Button) { if (guard.accepts(SystemClock.uptimeMillis())) onClick() }
}

/**
 * The body of every page: [middle] scrolls, [main] and the smaller [second] under it have a fixed place.
 * [middle] gets the height it can fill without scrolling. [shown]: see [Guarded].
 */
@Composable
internal fun CalmPage(
    shown: Any?,
    main: @Composable () -> Unit,
    second: @Composable () -> Unit,
    /** Keep the end in view while the text grows. */
    followEnd: Boolean = false,
    middle: @Composable ColumnScope.(Dp) -> Unit,
) = Guarded(shown) {
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
            val room = maxHeight
            val scroll = rememberScrollState()
            if (followEnd) LaunchedEffect(scroll.maxValue) { scroll.scrollTo(scroll.maxValue) }
            Column(Modifier.verticalScroll(scroll).fillMaxWidth().heightIn(min = room)) { middle(room) }
        }
        if (LocalNote.current.isEmpty()) Spacer(Modifier.height(8.dp))
        else FitText(LocalNote.current, 20, calm.grey, Modifier.fillMaxWidth().padding(vertical = 8.dp), lines = 3, weight = FontWeight.Medium)
        main()
        Box(Modifier.padding(top = 12.dp, bottom = if (LocalLow.current) 4.dp else 16.dp).fillMaxWidth().height(side(64)), Alignment.Center) { second() }
    }
}

/**
 * Text that follows the phone's size but never breaks inside a word or runs off: it shrinks until it takes at most
 * [lines] lines, never under 20 dp (20 sp at the normal text size); then it wraps.
 */
@Composable
internal fun FitText(
    text: AnnotatedString, size: Int, color: Color, modifier: Modifier = Modifier,
    lines: Int = 1, weight: FontWeight = FontWeight.Bold, align: TextAlign = TextAlign.Start,
    /** Dots under the text from this letter on. */
    dotsFrom: Int = text.length,
) {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    // Arabic script needs more height for its marks, as in Theme.kt.
    val spacing = if (LocalLayoutDirection.current == LayoutDirection.Rtl) 1.5f else 1.3f
    BoxWithConstraints(modifier) {
        val room = constraints
        val style = remember(text, size, weight, align, room, density, spacing) {
            with(density) {
                fun style(height: Dp) = TextStyle(fontSize = height.toSp(), lineHeight = (height * spacing).toSp(), fontWeight = weight, textAlign = align, textDirection = TextDirection.Content)
                fun fits(height: Dp): Boolean {
                    val drawn = measurer.measure(text, style(height), constraints = Constraints(maxWidth = room.maxWidth))
                    return drawn.lineCount <= lines && drawn.multiParagraph.minIntrinsicWidth <= room.maxWidth && drawn.size.height <= room.maxHeight
                }
                var height = size.sp.toDp().coerceAtMost(72.dp)
                val smallest = minOf(height, 20.dp)
                while (height > smallest && !fits(height)) height = (height * 0.92f).coerceAtLeast(smallest)
                style(height)
            }
        }
        var drawn by remember { mutableStateOf<TextLayoutResult?>(null) }
        Text(
            text, color = color, style = style, onTextLayout = { drawn = it },
            modifier = Modifier.drawBehind {
                val end = drawn?.layoutInput?.text?.length ?: 0
                if (dotsFrom >= end) return@drawBehind
                val word = drawn!!.getPathForRange(dotsFrom, end).getBounds()
                val dot = 4.dp.toPx()
                drawLine(
                    color, Offset(word.left + dot, word.bottom - dot), Offset(word.right, word.bottom - dot), dot, StrokeCap.Round,
                    PathEffect.dashPathEffect(floatArrayOf(0.1f, dot * 2)),
                )
            },
        )
    }
}

@Composable
internal fun FitText(
    text: String, size: Int, color: Color, modifier: Modifier = Modifier,
    lines: Int = 1, weight: FontWeight = FontWeight.Bold, align: TextAlign = TextAlign.Start,
) = FitText(AnnotatedString(text), size, color, modifier, lines, weight, align)

/** The one large button, in the same place on every page. */
@Composable
internal fun MainButton(text: String, icon: ImageVector, /** null: only to look at, in Settings. */ onClick: (() -> Unit)?, fill: Color = calm.main, ink: Color = calm.onMain) = Row(
    Modifier.fillMaxWidth().height(side(if (LocalLow.current) 80 else 136)).clip(RoundedCornerShape(36.dp)).background(fill)
        .then(if (onClick == null) Modifier else Modifier.tap(onClick)).padding(horizontal = 16.dp),
    Arrangement.spacedBy(14.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(part(if (LocalLow.current) 40 else 60)), ink)
    FitText(text, label(44), ink, Modifier.weight(1f, fill = false))
}

@Composable
internal fun SpeakButton(onSpeak: () -> Unit) = MainButton(stringResource(R.string.speak), Icons.Filled.Mic, onSpeak)

/** The smaller choice under the large button. */
@Composable
internal fun SecondButton(text: String, icon: ImageVector, onClick: () -> Unit, outlined: Boolean = true) {
    val shape = RoundedCornerShape(22.dp)
    Row(
        Modifier.fillMaxWidth().height(side(64)).clip(shape).then(if (outlined) Modifier.border(2.5.dp, calm.link, shape) else Modifier)
            .tap(onClick).padding(horizontal = 14.dp),
        Arrangement.spacedBy(12.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
    ) {
        Icon(icon, null, Modifier.size(part(30)), calm.link)
        FitText(text, label(25), calm.link, Modifier.weight(1f, fill = false))
    }
}

@Composable
internal fun WhatCanISay(onClick: () -> Unit) =
    SecondButton(stringResource(R.string.what_can_i_say), Icons.AutoMirrored.Filled.HelpOutline, onClick, outlined = false)

@Composable
internal fun Hint(text: String) = FitText(text, 21, calm.grey, weight = FontWeight.Medium, align = TextAlign.Center)

/** A white row that can be tapped. */
@Composable
internal fun CardRow(text: String, icon: ImageVector, size: Int, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(calm.card).tap(onClick)
        .heightIn(min = side(if (size > 20) 80 else 64)).padding(horizontal = part(16), vertical = part(6)),
    Arrangement.spacedBy(14.dp), Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(part(if (size > 20) 36 else 26)), calm.link)
    FitText(text, label(size), calm.text, Modifier.weight(1f), lines = 2)
}

/** What was heard; a tap opens it for correcting. */
@Composable
internal fun HeardCard(heard: String, kurmanji: Boolean, onEdit: () -> Unit) {
    if (heard.isBlank()) return
    val label = CorrectionTexts.edit(kurmanji)
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).tap(onEdit).heightIn(min = side(64)).padding(horizontal = 4.dp, vertical = 6.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        FitText(heard, 20, calm.grey, Modifier.weight(1f), lines = Int.MAX_VALUE, weight = FontWeight.Medium)
        Icon(Icons.Filled.Edit, label, Modifier.size(part(28)), calm.link)
    }
}

/** What the app says, with the button that says it again. */
@Composable
internal fun Said(text: String, size: Int, onHearAgain: (() -> Unit)?) = Row(
    Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
) {
    FitText(text, size, calm.text, Modifier.weight(1f).semantics { heading() }, lines = Int.MAX_VALUE)
    HearAgain(onHearAgain)
}

@Composable
internal fun HearAgain(onClick: (() -> Unit)?) {
    if (onClick == null) return
    Box(Modifier.size(side(64)).clip(CircleShape).background(calm.card).tap(onClick), Alignment.Center) {
        Icon(Icons.AutoMirrored.Filled.VolumeUp, stringResource(R.string.calm_hear_again), Modifier.size(part(34)), calm.link)
    }
}

/** The person's photo from the phone's contacts, else the first letter of the name, else a person sign. */
@Composable
internal fun Portrait(person: Person, tone: Color, photo: suspend (Person) -> Bitmap?, modifier: Modifier) {
    // key: another person must never show with the last one's photo while theirs loads.
    val picture by key(person) { produceState<Bitmap?>(null) { value = photo(person) } }
    Box(modifier.background(tone), Alignment.Center) {
        val shown = picture
        val letter = initial(person.name)
        when {
            shown != null -> Image(shown.asImageBitmap(), null, Modifier.matchParentSize(), contentScale = ContentScale.Crop)
            letter != null -> Text(
                letter, color = calm.link, fontSize = with(LocalDensity.current) { 80.dp.toSp() }, fontWeight = FontWeight.Bold,
                modifier = Modifier.clearAndSetSemantics {},
            )
            else -> Icon(Icons.Filled.Person, null, Modifier.size(80.dp), calm.link)
        }
    }
}

/** One or two family members side by side. A tap asks «بەڵێ» first, as everywhere. */
@Composable
internal fun FamilyTiles(two: List<Person>, height: Dp, photo: suspend (Person) -> Bitmap?, onCall: (Person) -> Unit) =
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(14.dp)) {
        two.forEachIndexed { i, person ->
            val label = stringResource(R.string.call) + " " + person.name
            Column(
                Modifier.weight(1f).clip(RoundedCornerShape(28.dp)).background(calm.card).tap { onCall(person) }
                    .semantics(mergeDescendants = true) { contentDescription = label },
            ) {
                Portrait(person, if (i == 0) calm.tone1 else calm.tone2, photo, Modifier.fillMaxWidth().height(height))
                // Calling the family never gets smaller, like Help.
                CompositionLocalProvider(LocalButtonScale provides ButtonSize.notSmaller(LocalButtonScale.current)) {
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = side(60)).padding(horizontal = 8.dp),
                        Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Filled.Phone, null, Modifier.size(part(24)), calm.link)
                        FitText(person.name, label(26), calm.text, Modifier.weight(1f, fill = false).clearAndSetSemantics {}, lines = 2)
                    }
                }
            }
        }
        if (two.size == 1) Spacer(Modifier.weight(1f))
    }
