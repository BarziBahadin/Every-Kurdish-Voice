package org.everykurdishvoice.app.ui

import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.reminders.Reminder

/** Upcoming reminders, soonest first. New ones are spoken («بیرم بخەرەوە…»); the bin asks «بەڵێ» first. */
@Composable
fun RemindersScreen(
    items: List<Pair<Reminder, String>>,
    state: UiState,
    onRemove: (Reminder) -> Unit,
    onAnswer: (String) -> Unit,
    onDismiss: () -> Unit,
    onBack: () -> Unit,
) {
    SubPage(stringResource(R.string.reminders), onBack) {
        Section {
            if (items.isEmpty()) {
                Text(stringResource(R.string.reminders_empty), style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(20.dp))
            } else {
                LazyColumn {
                    itemsIndexed(items) { i, (reminder, summary) ->
                        Row(Modifier.fillMaxWidth().heightIn(min = 96.dp).padding(start = 20.dp, end = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Filled.Notifications, null, tint = MaterialTheme.colorScheme.primary, modifier = Modifier.size(32.dp))
                            Spacer(Modifier.width(16.dp))
                            Text(summary, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.weight(1f).padding(vertical = 12.dp))
                            IconButton(onClick = { onRemove(reminder) }, modifier = Modifier.size(72.dp)) {
                                Icon(Icons.Filled.Delete, stringResource(R.string.delete), tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(32.dp))
                            }
                        }
                        if (i < items.lastIndex) HorizontalDivider(Modifier.padding(start = 68.dp))
                    }
                }
            }
        }
    }
    if (state.confirming && !state.listening) ConfirmSheet(state, onAnswer, onDismiss)
}
