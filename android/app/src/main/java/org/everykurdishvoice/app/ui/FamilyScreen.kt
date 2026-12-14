package org.everykurdishvoice.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.FilledIconButton
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.calling.Person

/** Design A, family page: one row per person, a big green phone. The phone asks «بەڵێ» before dialling. */
@Composable
fun FamilyScreen(
    people: List<Person>,
    state: UiState,
    onCall: (Person) -> Unit,
    onAnswer: (String) -> Unit,
    onDismiss: () -> Unit,
    onSetup: () -> Unit,
    onBack: () -> Unit,
) {
    SubPage(stringResource(R.string.family), onBack) {
        if (people.isEmpty()) {
            Section {
                Column(Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    Text(stringResource(R.string.family_empty), style = MaterialTheme.typography.bodyLarge)
                    FilledTonalButton(onClick = onSetup, modifier = Modifier.fillMaxWidth().heightIn(min = 72.dp)) {
                        Icon(Icons.Filled.Settings, null, Modifier.size(28.dp))
                        Spacer(Modifier.width(12.dp))
                        Text(stringResource(R.string.family_setup), style = MaterialTheme.typography.titleMedium)
                    }
                }
            }
        } else {
            Section {
                LazyColumn {
                    itemsIndexed(people) { i, person ->
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = 104.dp).padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Avatar(person, 72.dp)
                            Spacer(Modifier.width(20.dp))
                            Text(person.name, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
                            FilledIconButton(
                                onClick = { onCall(person) },
                                shape = CircleShape,
                                colors = IconButtonDefaults.filledIconButtonColors(containerColor = Ekv.Green, contentColor = Color.White),
                                modifier = Modifier.size(72.dp),
                            ) {
                                Icon(Icons.Filled.Phone, stringResource(R.string.call) + " " + person.name, Modifier.size(32.dp))
                            }
                        }
                        if (i < people.lastIndex) HorizontalDivider(Modifier.padding(start = 108.dp))
                    }
                }
            }
        }
    }
    if ((state.confirming || state.choices.isNotEmpty()) && !state.listening) ConfirmSheet(state, onAnswer, onDismiss)
}
