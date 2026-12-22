package org.everykurdishvoice.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Alarm
import androidx.compose.material.icons.filled.ChatBubble
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.DeleteSweep
import androidx.compose.material.icons.filled.FormatQuote
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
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
@Composable
fun HistoryScreen(entries: List<HistoryEntry>, notSaved: String?, onDelete: (String) -> Unit, onDeleteAll: () -> Unit, onBack: () -> Unit) {
    var confirm by remember { mutableStateOf<Pair<Int, () -> Unit>?>(null) } // the title, then what to do
    SubPage(
        stringResource(R.string.history), onBack,
        action = {
            if (entries.isNotEmpty()) IconButton(onClick = { confirm = R.string.delete_all to onDeleteAll }, modifier = Modifier.size(side(64))) {
                Icon(Icons.Filled.DeleteSweep, stringResource(R.string.delete_all), Modifier.size(part(36)), MaterialTheme.colorScheme.primary)
            }
        },
    ) {
        notSaved?.let { Column(Modifier.padding(bottom = 8.dp)) { Note(it) } }
        Section {
            if (entries.isEmpty()) {
                Text(stringResource(R.string.history_empty), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(20.dp))
            } else LazyColumn {
                items(entries, key = { it.id }) { entry ->
                    Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 8.dp, top = 12.dp, bottom = 12.dp), Arrangement.spacedBy(16.dp), Alignment.CenterVertically) {
                        Icon(icon(entry.action), null, Modifier.size(32.dp), MaterialTheme.colorScheme.primary)
                        Column(Modifier.weight(1f)) {
                            Text(entry.text, style = MaterialTheme.typography.bodyLarge)
                            Text(DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT).format(Date(entry.date)), style = MaterialTheme.typography.bodyMedium)
                        }
                        IconButton(onClick = { confirm = R.string.delete_this to { onDelete(entry.id) } }, modifier = Modifier.size(side(72))) {
                            Icon(Icons.Filled.Delete, stringResource(R.string.delete), Modifier.size(part(32)), MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                    HorizontalDivider(Modifier.padding(start = 68.dp))
                }
            }
        }
    }
    confirm?.let { (title, action) ->
        AlertDialog(
            onDismissRequest = { confirm = null },
            title = { Text(stringResource(title), style = MaterialTheme.typography.titleLarge) },
            confirmButton = { DialogButton(stringResource(R.string.yes)) { action(); confirm = null } },
            dismissButton = { DialogButton(stringResource(R.string.no)) { confirm = null } },
        )
    }
}

private fun icon(action: HistoryAction) = when (action) {
    HistoryAction.NONE -> Icons.Filled.FormatQuote
    HistoryAction.REMINDER -> Icons.Filled.Alarm
    HistoryAction.CALL -> Icons.Filled.Phone
    HistoryAction.ANSWER -> Icons.Filled.ChatBubble
}
