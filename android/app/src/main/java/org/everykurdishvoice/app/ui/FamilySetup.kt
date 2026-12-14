package org.everykurdishvoice.app.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.InputChip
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
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role

/** Set up once by a family member, from Settings: which contact is «کوڕەکەم», «دایکم» … and who to call for help. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FamilySetupScreen(
    book: FamilyBook,
    contacts: List<Person>?,
    onLoadContacts: () -> Unit,
    onLink: (Person, Role?) -> Unit,
    onUnlink: (Person, Role?) -> Unit,
    onBack: () -> Unit,
) {
    /** The row being edited: a role, or null for the emergency contact. */
    var picking by remember { mutableStateOf<Pair<Role?, Boolean>?>(null) }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(stringResource(R.string.family_setup), style = MaterialTheme.typography.titleLarge) },
                navigationIcon = {
                    IconButton(onClick = onBack, modifier = Modifier.size(64.dp)) {
                        Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back), Modifier.size(36.dp))
                    }
                },
            )
        },
    ) { padding ->
        LazyColumn(Modifier.fillMaxSize().padding(padding)) {
            item { Text(stringResource(R.string.family_help), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(16.dp)) }
            item {
                FamilyRow(stringResource(R.string.emergency), listOfNotNull(book.emergency), { picking = null to true; onLoadContacts() }) { onUnlink(it, null) }
            }
            items(Role.entries) { role ->
                FamilyRow(role.title, book.roles[role].orEmpty(), { picking = role to true; onLoadContacts() }) { onUnlink(it, role) }
            }
        }
    }
    picking?.let { (role, _) ->
        AlertDialog(
            onDismissRequest = { picking = null },
            title = { Text(stringResource(R.string.choose_contact), style = MaterialTheme.typography.titleLarge) },
            text = {
                LazyColumn(Modifier.heightIn(max = 420.dp)) {
                    items(contacts.orEmpty()) { person ->
                        Text(
                            "${person.name}  ${person.phone}",
                            style = MaterialTheme.typography.bodyLarge,
                            modifier = Modifier.fillMaxWidth().clickable { onLink(person, role); picking = null }.padding(12.dp),
                        )
                    }
                }
            },
            confirmButton = { TextButton(onClick = { picking = null }) { Text(stringResource(R.string.back)) } },
        )
    }
}

@Composable
private fun FamilyRow(title: String, people: List<Person>, onAdd: () -> Unit, onRemove: (Person) -> Unit) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp)) {
        androidx.compose.foundation.layout.Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
            IconButton(onClick = onAdd, modifier = Modifier.size(56.dp)) { Icon(Icons.Filled.Add, stringResource(R.string.choose_contact)) }
        }
        if (people.isEmpty()) Text(stringResource(R.string.not_linked), style = MaterialTheme.typography.bodyMedium)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            people.forEach { person ->
                InputChip(
                    selected = false,
                    onClick = { onRemove(person) },
                    label = { Text(person.name, style = MaterialTheme.typography.bodyLarge) },
                    trailingIcon = { Icon(Icons.Filled.Close, stringResource(R.string.delete)) },
                )
            }
        }
    }
    HorizontalDivider()
}
