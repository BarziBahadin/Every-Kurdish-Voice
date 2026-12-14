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
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.width
import androidx.compose.material3.OutlinedTextField
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.Role as A11yRole
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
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
import org.everykurdishvoice.core.calling.Gender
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
    onProfile: (Gender?, String?) -> Unit,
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
            item { AboutYou(book, onProfile) }
            item { Text(stringResource(R.string.family_help), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(16.dp)) }
            item {
                FamilyRow(stringResource(R.string.emergency), listOfNotNull(book.emergency), { picking = null to true; onLoadContacts() }) { onUnlink(it, null) }
            }
            items(Role.choices(book.gender)) { role ->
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

/** Asked of the user (port of iOS «دەربارەی خۆت»): a man's family list offers «ژن», a woman's «مێرد». */
@Composable
private fun AboutYou(book: FamilyBook, onProfile: (Gender?, String?) -> Unit) {
    var name by remember(book.name) { mutableStateOf(book.name.orEmpty()) }
    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text(stringResource(R.string.about_you), style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Row {
            GenderButton(stringResource(R.string.man), book.gender == Gender.MALE, Modifier.weight(1f)) { onProfile(Gender.MALE, name) }
            Spacer(Modifier.width(12.dp))
            GenderButton(stringResource(R.string.woman), book.gender == Gender.FEMALE, Modifier.weight(1f)) { onProfile(Gender.FEMALE, name) }
        }
        OutlinedTextField(
            value = name,
            onValueChange = { name = it; onProfile(book.gender, it) },
            label = { Text(stringResource(R.string.name_optional)) },
            textStyle = MaterialTheme.typography.titleLarge,
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        Text(stringResource(R.string.stays_on_phone), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
    HorizontalDivider()
}

@Composable
private fun GenderButton(label: String, selected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Text(
        label,
        style = MaterialTheme.typography.titleLarge,
        color = if (selected) Color.White else MaterialTheme.colorScheme.onSurface,
        textAlign = androidx.compose.ui.text.style.TextAlign.Center,
        modifier = modifier.heightIn(min = 64.dp)
            .background(if (selected) Ekv.BrandFill else MaterialTheme.colorScheme.surfaceContainerHighest, RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
            .semantics { role = A11yRole.Button; this.selected = selected }
            .padding(vertical = 18.dp),
    )
}
