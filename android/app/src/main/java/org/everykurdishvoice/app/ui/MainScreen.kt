package org.everykurdishvoice.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R

/** Daily use: one big button. Every action is at most two taps; nothing happens without «بەڵێ». */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainScreen(
    state: UiState,
    onSpeak: () -> Unit,
    onAnswer: (String) -> Unit,
    onClear: () -> Unit,
    onWake: (Boolean) -> Unit,
    onHistory: () -> Unit,
    onFamily: () -> Unit,
) {
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.app_name), style = MaterialTheme.typography.titleLarge) },
                actions = {
                    IconButton(onClick = onHistory, modifier = Modifier.size(64.dp)) {
                        Icon(Icons.Filled.History, stringResource(R.string.history), Modifier.size(36.dp))
                    }
                    IconButton(onClick = onFamily, modifier = Modifier.size(64.dp)) {
                        Icon(Icons.Filled.Groups, stringResource(R.string.family), Modifier.size(36.dp))
                    }
                },
            )
        },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).padding(horizontal = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                if (state.modelMissing) Notice(stringResource(R.string.model_missing))
                if (state.heard.isNotBlank()) {
                    Text(state.heard, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.fillMaxWidth())
                }
                if (state.reply.isNotBlank()) Reply(state.reply, onClear)
                if (state.confirming && !state.listening) YesNo(onAnswer)
                if (state.choices.isNotEmpty() && !state.listening) {
                    state.choices.forEach { person ->
                        FilledTonalButton(onClick = { onAnswer(person.name) }, modifier = Modifier.fillMaxWidth().heightIn(min = 72.dp)) {
                            Text(person.name, style = MaterialTheme.typography.titleLarge)
                        }
                    }
                }
            }
            Row(
                Modifier.fillMaxWidth().padding(vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(stringResource(R.string.wake_on), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f))
                Switch(checked = state.wakeOn, onCheckedChange = onWake)
            }
            SpeakButton(state.listening, onSpeak)
            Spacer(Modifier.height(24.dp))
        }
    }
}

@Composable
private fun SpeakButton(listening: Boolean, onClick: () -> Unit) {
    val label = stringResource(if (listening) R.string.stop else R.string.speak)
    Button(
        onClick = onClick,
        shape = CircleShape,
        colors = if (listening) ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error) else ButtonDefaults.buttonColors(),
        modifier = Modifier.size(180.dp).semantics { contentDescription = label; role = Role.Button },
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(if (listening) Icons.Filled.Stop else Icons.Filled.Mic, null, Modifier.size(72.dp))
            Text(label, style = MaterialTheme.typography.titleLarge)
        }
    }
}

@Composable
private fun Reply(text: String, onClear: () -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.secondaryContainer), modifier = Modifier.fillMaxWidth()) {
        Box {
            Text(text, style = MaterialTheme.typography.headlineMedium, modifier = Modifier.padding(start = 20.dp, end = 56.dp, top = 20.dp, bottom = 20.dp))
            IconButton(onClick = onClear, modifier = Modifier.align(Alignment.TopEnd).size(56.dp)) {
                Icon(Icons.Filled.Close, stringResource(R.string.no))
            }
        }
    }
}

/** The spoken «بەڵێ» also works; these are for when speaking is hard. */
@Composable
private fun YesNo(onAnswer: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(stringResource(R.string.say_yes_or_no), style = MaterialTheme.typography.bodyLarge)
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Button(onClick = { onAnswer("بەڵێ") }, modifier = Modifier.weight(1f).height(96.dp)) {
                Text(stringResource(R.string.yes), style = MaterialTheme.typography.headlineLarge)
            }
            Button(
                onClick = { onAnswer("نەخێر") },
                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error),
                modifier = Modifier.weight(1f).height(96.dp),
            ) {
                Text(stringResource(R.string.no), style = MaterialTheme.typography.headlineLarge)
            }
        }
    }
}

@Composable
private fun Notice(text: String) {
    Card(colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.errorContainer), modifier = Modifier.fillMaxWidth()) {
        Text(text, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(20.dp))
    }
}
