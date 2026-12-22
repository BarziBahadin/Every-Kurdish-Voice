package org.everykurdishvoice.app.ui

import android.content.res.Configuration
import android.content.res.Resources
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.DeleteForever
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import kotlin.math.roundToInt
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.ui.calm.LocalLow
import org.everykurdishvoice.app.ui.calm.MainButton
import org.everykurdishvoice.core.KurdishVariety
import org.everykurdishvoice.core.commands.HealthRecord
import org.everykurdishvoice.core.screen.ButtonSize
import org.everykurdishvoice.core.screen.TextSize

/** The first start: the person's own Kurdish before anything else, so replies and the speech model fit. */
@Composable
fun FirstStartScreen(onVariety: (KurdishVariety) -> Unit) {
    Column(
        Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding().navigationBarsPadding().verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text(stringResource(R.string.language), style = MaterialTheme.typography.displaySmall, modifier = Modifier.padding(horizontal = 8.dp))
        Varieties(null, onVariety)
    }
}

@Composable
private fun Varieties(variety: KurdishVariety?, onVariety: (KurdishVariety) -> Unit) {
    Section {
        KurdishVariety.entries.forEachIndexed { i, v ->
            Row(
                Modifier.fillMaxWidth().heightIn(min = side(72)).selectable(v == variety, role = Role.RadioButton) { onVariety(v) }.padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                RadioButton(selected = v == variety, onClick = null)
                Spacer(Modifier.width(12.dp))
                Text(v.title, style = MaterialTheme.typography.titleLarge.onButton())
            }
            if (i < KurdishVariety.entries.lastIndex) HorizontalDivider(Modifier.padding(start = 72.dp))
        }
    }
}

/** For the family member who sets the phone up: language, the «برادەر» wake word, family links and WhatsApp. */
@Composable
fun SettingsScreen(
    variety: KurdishVariety,
    wakeOn: Boolean,
    onVariety: (KurdishVariety) -> Unit,
    onWake: (Boolean) -> Unit,
    /** See [TextSize]. A change builds the activity again. */
    textStep: Int,
    onTextStep: (Int) -> Unit,
    /** See [ButtonSize]. */
    buttonStep: Int,
    onButtonStep: (Int) -> Unit,
    onFamilySetup: () -> Unit,
    whatsApp: Boolean,
    onWhatsApp: (Boolean) -> Unit,
    /** null: no home is saved. It returns what to tell the person. */
    onForgetHome: (() -> String)?,
    /** A damaged family file was kept aside. */
    familyDamaged: Boolean,
    onHealthNotes: () -> Unit,
    /** null until "Delete all my data" ran; then whether everything is gone. */
    deletedAll: Boolean?,
    onDeleteAll: () -> Unit,
    onBack: () -> Unit,
) {
    SubPage(stringResource(R.string.settings), onBack) {
        // Larger text moves everything down: after the rebuild the text slider is put back where the finger was.
        val scroll = rememberScrollState()
        var sliderAt by rememberSaveable { mutableStateOf<Float?>(null) }
        var before by remember { mutableStateOf(sliderAt) }
        var now by remember { mutableFloatStateOf(0f) }
        LaunchedEffect(now) {
            before?.let { if (now > 0f) { before = null; sliderAt = null; scroll.scrollBy(now - it) } }
        }
        Column(Modifier.verticalScroll(scroll), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(stringResource(R.string.language), style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(horizontal = 8.dp))
            Varieties(variety, onVariety)
            Section {
                TextSizeSlider(textStep, Modifier.onGloballyPositioned { now = it.positionInWindow().y }) { sliderAt = now; onTextStep(it) }
            }
            Section { ButtonSizeSlider(buttonStep, onButtonStep) }
            Section { SwitchRow(stringResource(R.string.wake_on), wakeOn, onWake) }
            if (familyDamaged) Note(stringResource(R.string.family_damaged))
            Section { MenuRow(Icons.Filled.Groups, MaterialTheme.colorScheme.primary, stringResource(R.string.family_setup), divider = false, onClick = onFamilySetup) }
            Section { SwitchRow(stringResource(R.string.whatsapp_calls), whatsApp, onWhatsApp) }
            Text(stringResource(R.string.whatsapp_help), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(horizontal = 8.dp))
            // Saved by «بمبە بۆ ماڵەوە»; for when it was saved in the wrong place, or the person moved.
            var homeNote by remember { mutableStateOf("") }
            if (homeNote.isNotEmpty()) Text(homeNote, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(horizontal = 8.dp))
            if (onForgetHome != null) {
                Section { MenuRow(Icons.Filled.Home, MaterialTheme.colorScheme.primary, stringResource(R.string.forget_home), divider = false) { homeNote = onForgetHome() } }
            }
            Text(stringResource(R.string.your_data), style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(horizontal = 8.dp))
            var confirm by remember { mutableStateOf(false) }
            Section {
                MenuRow(Icons.Filled.Favorite, MaterialTheme.colorScheme.primary, stringResource(R.string.health_notes), divider = true, onClick = onHealthNotes)
                MenuRow(Icons.Filled.DeleteForever, MaterialTheme.colorScheme.error, stringResource(R.string.delete_my_data), divider = false) { confirm = true }
            }
            Text(stringResource(R.string.privacy), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(horizontal = 8.dp))
            deletedAll?.let { Note(stringResource(if (it) R.string.deleted_everything else R.string.not_everything_deleted)) }
            if (confirm) AlertDialog(
                onDismissRequest = { confirm = false },
                title = { Text(stringResource(R.string.delete_my_data_question), style = MaterialTheme.typography.titleLarge) },
                text = { Text(stringResource(R.string.delete_my_data_message), style = MaterialTheme.typography.bodyLarge) },
                confirmButton = {
                    DialogButton(stringResource(R.string.delete_all), danger = true) { confirm = false; onDeleteAll() }
                },
                dismissButton = { DialogButton(stringResource(R.string.no)) { confirm = false } },
            )
        }
    }
}

/** Blood pressure, sugar, medicine, water and the birth year: each can be deleted on its own, after a yes. */
@Composable
fun HealthNotesScreen(
    records: List<HealthRecord>, describe: (HealthRecord) -> String, notSaved: String?, onDelete: (HealthRecord) -> Unit, onBack: () -> Unit,
) {
    var deleting by remember { mutableStateOf<HealthRecord?>(null) }
    SubPage(stringResource(R.string.health_notes), onBack) {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            notSaved?.let { Note(it) }
            if (records.isEmpty()) Text(stringResource(R.string.no_health_notes), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(8.dp))
            else Section {
                records.forEachIndexed { i, record ->
                    Row(Modifier.fillMaxWidth().heightIn(min = 72.dp).padding(start = 20.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(describe(record), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
                        IconButton(onClick = { deleting = record }, modifier = Modifier.size(side(64))) {
                            Icon(Icons.Filled.Delete, stringResource(R.string.delete), tint = MaterialTheme.colorScheme.error)
                        }
                    }
                    if (i < records.lastIndex) HorizontalDivider()
                }
            }
        }
    }
    deleting?.let { record ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text(stringResource(R.string.delete_this), style = MaterialTheme.typography.titleLarge) },
            text = { Text(describe(record), style = MaterialTheme.typography.bodyLarge) },
            confirmButton = { DialogButton(stringResource(R.string.delete), danger = true) { deleting = null; onDelete(record) } },
            dismissButton = { DialogButton(stringResource(R.string.no)) { deleting = null } },
        )
    }
}

/** A warning in words: a damaged file, a full phone, what "Delete all my data" did. */
@Composable
fun Note(text: String) = Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
    Icon(Icons.Filled.Warning, null, tint = MaterialTheme.colorScheme.error, modifier = Modifier.size(28.dp))
    Spacer(Modifier.width(12.dp))
    Text(text, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
}

@Composable
private fun SwitchRow(title: String, on: Boolean, onChange: (Boolean) -> Unit) = Row(
    Modifier.fillMaxWidth().heightIn(min = side(88)).toggleable(on, role = Role.Switch, onValueChange = onChange).padding(horizontal = 20.dp),
    verticalAlignment = Alignment.CenterVertically,
) {
    Text(title, style = MaterialTheme.typography.titleLarge.onButton(), modifier = Modifier.weight(1f))
    Switch(checked = on, onCheckedChange = null)
}

/** Six sizes. The button below changes while the finger moves; the page itself only once it lifts. */
@Composable
private fun ButtonSizeSlider(saved: Int, onStep: (Int) -> Unit) = Column(Modifier.padding(20.dp), Arrangement.spacedBy(8.dp)) {
    var step by remember(saved) { mutableIntStateOf(saved.takeIf { it in ButtonSize.STEPS } ?: 0) }
    val names = listOf(R.string.size_very_small, R.string.size_small, R.string.size_normal, R.string.size_large, R.string.size_very_large, R.string.size_largest)
    StepSlider(stringResource(R.string.button_size), stringResource(names[step - ButtonSize.STEPS.first]), step, ButtonSize.STEPS, { step = it }, { onStep(step) })
    CompositionLocalProvider(LocalButtonScale provides ButtonSize.scale(step), LocalLow provides true) {
        Box(Modifier.clearAndSetSemantics {}) { MainButton(stringResource(R.string.speak), Icons.Filled.Mic, onClick = null) }
    }
}

/** The sentence below changes while the finger moves; the app itself only once it lifts, as that builds every page again. */
@Composable
private fun TextSizeSlider(saved: Int, modifier: Modifier, onStep: (Int) -> Unit) = Column(Modifier.padding(20.dp), Arrangement.spacedBy(8.dp)) {
    var step by remember(saved) { mutableIntStateOf(TextSize.thumb(saved)) }
    val name = if (step == 0) stringResource(R.string.size_of_phone) else if (step > 0) "+$step" else "−${-step}"
    StepSlider(stringResource(R.string.text_size), name, step, TextSize.SLIDER, { step = it }, { TextSize.moved(saved, step).let { if (it != saved) onStep(it) } }, modifier)
    val context = LocalContext.current
    val sample = remember(step, saved) {
        val phone = Resources.getSystem().configuration.fontScale
        Density(context.createConfigurationContext(Configuration(context.resources.configuration).apply { fontScale = TextSize.fontScale(TextSize.moved(saved, step), phone) }))
    }
    CompositionLocalProvider(LocalDensity provides sample) {
        Text(stringResource(R.string.size_sample), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.clearAndSetSemantics {})
    }
}

/** A slider with whole [steps]; the mark under it is the normal size, 0. */
@Composable
private fun StepSlider(title: String, name: String, step: Int, steps: IntRange, onStep: (Int) -> Unit, onLetGo: () -> Unit, modifier: Modifier = Modifier) {
    // The slider says both.
    Text("$title: $name", style = MaterialTheme.typography.titleLarge, modifier = Modifier.clearAndSetSemantics {})
    Slider(
        step.toFloat(), { onStep(it.roundToInt()) }, onValueChangeFinished = onLetGo,
        valueRange = steps.first.toFloat()..steps.last.toFloat(), steps = steps.count() - 2,
        modifier = modifier.heightIn(min = 60.dp).semantics { contentDescription = title; stateDescription = name },
    )
    val color = MaterialTheme.colorScheme.onSurfaceVariant
    Canvas(Modifier.fillMaxWidth().height(12.dp)) {
        val inset = 2.dp.toPx() // half the thumb
        val along = -steps.first / (steps.count() - 1f)
        val x = inset + (size.width - 2 * inset) * if (layoutDirection == LayoutDirection.Rtl) 1 - along else along
        drawLine(color, Offset(x, 0f), Offset(x, size.height), 4.dp.toPx(), StrokeCap.Round)
    }
}
