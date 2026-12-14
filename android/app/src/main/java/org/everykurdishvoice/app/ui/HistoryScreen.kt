package org.everykurdishvoice.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Alarm
import androidx.compose.material.icons.filled.ChatBubble
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.DeleteSweep
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.history.HistoryEntry
import java.text.DateFormat
import java.util.Date

/** What was said, newest first. Stays on this phone; deleting always asks first. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HistoryScreen(entries: List<HistoryEntry>, onDelete: (String) -> Unit, onDeleteAll: () -> Unit, onBack: () -> Unit) {
    var confirm by remember { mutableStateOf<(() -> Unit)?>(null) }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.history), style = MaterialTheme.typography.titleLarge) },
                navigationIcon = {
                    IconButton(onClick = onBack, modifier = Modifier.size(64.dp)) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back), Modifier.size(36.dp))
                    }
                },
                actions = {
                    if (entries.isNotEmpty()) IconButton(onClick = { confirm = onDeleteAll }, modifier = Modifier.size(64.dp)) {
                        Icon(Icons.Filled.DeleteSweep, stringResource(R.string.delete_all), Modifier.size(36.dp))
                    }
                },
            )
        },
    ) { padding ->
        if (entries.isEmpty()) {
            Text(stringResource(R.string.history_empty), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(padding).padding(24.dp))
        } else {
            LazyColumn(Modifier.fillMaxSize().padding(padding)) {
                items(entries, key = { it.id }) { entry ->
                    Row(Modifier.fillMaxWidth().padding(16.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Icon(icon(entry.action), null, Modifier.size(32.dp))
                        Column(Modifier.weight(1f)) {
                            Text(entry.text, style = MaterialTheme.typography.bodyLarge)
                            Text(DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(Date(entry.date)), style = MaterialTheme.typography.bodyMedium)
                        }
                        IconButton(onClick = { confirm = { onDelete(entry.id) } }, modifier = Modifier.size(56.dp)) {
                            Icon(Icons.Filled.Delete, stringResource(R.string.delete))
                        }
                    }
                    HorizontalDivider()
                }
            }
        }
    }
    confirm?.let { action ->
        AlertDialog(
            onDismissRequest = { confirm = null },
            title = { Text(stringResource(R.string.delete), style = MaterialTheme.typography.titleLarge) },
            confirmButton = { TextButton(onClick = { action(); confirm = null }) { Text(stringResource(R.string.yes)) } },
            dismissButton = { TextButton(onClick = { confirm = null }) { Text(stringResource(R.string.no)) } },
        )
    }
}

private fun icon(action: HistoryAction) = when (action) {
    HistoryAction.NONE -> Icons.Filled.FormatQuote
    HistoryAction.REMINDER -> Icons.Filled.Alarm
    HistoryAction.CALL -> Icons.Filled.Phone
    HistoryAction.ANSWER -> Icons.Filled.ChatBubble
}
