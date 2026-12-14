package org.everykurdishvoice.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.calling.Person

/**
 * Design A, main page: what was last said, three big rows, and the red speak button at the bottom.
 * Daily use needs one tap (speak); every other place is one tap away. Nothing happens without «بەڵێ».
 */
@Composable
fun MainScreen(
    state: UiState,
    onSpeak: () -> Unit,
    onAnswer: (String) -> Unit,
    onClear: () -> Unit,
    family: List<Person>,
    onCall: (Person) -> Unit,
    onFamilySetup: () -> Unit,
    onReminders: () -> Unit,
    onHistory: () -> Unit,
    onSettings: () -> Unit,
) {
    Column(
        Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding().navigationBarsPadding()
            .padding(horizontal = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(Modifier.fillMaxWidth().padding(top = 16.dp, bottom = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.app_name), style = MaterialTheme.typography.displaySmall, modifier = Modifier.weight(1f).padding(horizontal = 8.dp))
            IconButton(onClick = onSettings, modifier = Modifier.size(64.dp)) {
                Icon(Icons.Filled.Settings, stringResource(R.string.settings), tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(36.dp))
            }
        }
        Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            if (state.modelMissing) Notice(stringResource(R.string.model_missing))
            LastSaid(state, onClear)
            // Calling is two taps, as on iOS: the person, then «بەڵێ».
            if (family.isEmpty()) {
                Section { MenuRow(Icons.Filled.Groups, MaterialTheme.colorScheme.primary, stringResource(R.string.family_setup), divider = false, onClick = onFamilySetup) }
            } else {
                Text(stringResource(R.string.family), style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(horizontal = 8.dp))
                Section { family.forEachIndexed { i, person -> FamilyRow(person, divider = i < family.lastIndex) { onCall(person) } } }
            }
            Section {
                MenuRow(Icons.Filled.Notifications, MaterialTheme.colorScheme.primary, stringResource(R.string.reminders), divider = true, onClick = onReminders)
                MenuRow(Icons.Filled.History, MaterialTheme.colorScheme.onSurfaceVariant, stringResource(R.string.history), divider = false, onClick = onHistory)
            }
        }
        SpeakButton(state.listening, onSpeak)
        Row(Modifier.padding(top = 4.dp, bottom = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Filled.Lock, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.privacy), style = MaterialTheme.typography.bodyMedium)
        }
    }
    if ((state.confirming || state.choices.isNotEmpty()) && !state.listening) ConfirmSheet(state, onAnswer, onDismiss = onClear)
}

/** One family member: the whole row (photo, name, green phone) asks «بەڵێ» before calling. */
@Composable
private fun FamilyRow(person: Person, divider: Boolean, onCall: () -> Unit) {
    val label = stringResource(R.string.call) + " " + person.name
    Column {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 96.dp).clickable(onClick = onCall)
                .semantics(mergeDescendants = true) { contentDescription = label; role = Role.Button }
                .padding(horizontal = 16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Avatar(person, 64.dp)
            Spacer(Modifier.width(16.dp))
            Text(person.name, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
            Box(Modifier.size(64.dp).background(Ekv.CallGreen, CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Filled.Phone, null, tint = Color.White, modifier = Modifier.size(30.dp))
            }
        }
        if (divider) HorizontalDivider(Modifier.padding(start = 96.dp))
    }
}

/** The last sentence heard (live while speaking) and the app's answer. */
@Composable
private fun LastSaid(state: UiState, onClear: () -> Unit) {
    Section {
        Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Filled.GraphicEq, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(24.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.last_said), style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary, modifier = Modifier.weight(1f))
                if (state.reply.isNotBlank() && !state.listening) {
                    IconButton(onClick = onClear, modifier = Modifier.size(56.dp)) { Icon(Icons.Filled.Close, stringResource(R.string.no)) }
                }
            }
            Text(state.heard.ifBlank { stringResource(R.string.speak_hint) }, style = MaterialTheme.typography.headlineMedium)
            if (state.reply.isNotBlank() && !state.confirming) {
                Text(state.reply, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.primary)
            }
        }
    }
}

/** The orb, as on iOS: flat deep teal, a gold mic (the app's one accent) and a soft gold glow, stronger while listening. */
@Composable
private fun SpeakButton(listening: Boolean, onClick: () -> Unit) {
    val label = stringResource(if (listening) R.string.stop else R.string.speak)
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Box(
            Modifier.size(168.dp).clip(CircleShape).clickable(onClick = onClick)
                .semantics { contentDescription = label; role = Role.Button }
                .border(14.dp, Ekv.OrbGold.copy(alpha = if (listening) 0.45f else 0.18f), CircleShape).padding(14.dp)
                .background(Ekv.BrandFill, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Icon(if (listening) Icons.Filled.Stop else Icons.Filled.Mic, null, tint = Ekv.OrbGold, modifier = Modifier.size(64.dp))
        }
        Spacer(Modifier.height(8.dp))
        Text(label, style = MaterialTheme.typography.headlineLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

@Composable
private fun Notice(text: String) {
    Section {
        Text(text, style = MaterialTheme.typography.bodyLarge, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(20.dp))
    }
}
