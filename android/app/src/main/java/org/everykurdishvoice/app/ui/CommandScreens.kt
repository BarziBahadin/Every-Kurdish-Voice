package org.everykurdishvoice.app.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Backspace
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandSpec
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics

/** "What can I say?": the most useful commands first, then every command in groups that open with a tap, in the language of the interface. */
@Composable
fun CommandListScreen(kurmanji: Boolean, onBack: () -> Unit) {
    var opened by rememberSaveable { mutableStateOf<Int?>(null) }
    SubPage(stringResource(R.string.what_can_i_say), onBack) {
        Section {
            LazyColumn {
                items(CommandCatalog.useful) { CommandRow(it, kurmanji) }
                CommandCatalog.groups.forEachIndexed { i, group ->
                    item {
                        Row(
                            Modifier.fillMaxWidth().clickable(role = Role.Button) { opened = if (opened == i) null else i }.heightIn(min = side(72)).padding(horizontal = 20.dp, vertical = part(12)),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(group.title(kurmanji), style = MaterialTheme.typography.titleLarge.onButton(), fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                            Icon(if (opened == i) Icons.Filled.KeyboardArrowUp else Icons.Filled.KeyboardArrowDown, null, Modifier.size(part(36)), MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        HorizontalDivider()
                    }
                    if (opened == i) items(group.specs) { CommandRow(it, kurmanji) }
                }
            }
        }
    }
}

@Composable
private fun CommandRow(command: CommandSpec, kurmanji: Boolean) {
    Text(command.title(kurmanji), style = MaterialTheme.typography.titleLarge, modifier = Modifier.fillMaxWidth().padding(20.dp))
    HorizontalDivider()
}

/** «ژمارەکان پیشان بدە»: very large digits, left to right in every language. The green button still asks «بەڵێ». */
@Composable
fun DialPadScreen(onCall: (String) -> Unit, onBack: () -> Unit) {
    var number by rememberSaveable { mutableStateOf("") }
    SubPage(stringResource(R.string.call), onBack) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(Modifier.heightIn(min = 72.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        number, style = MaterialTheme.typography.displaySmall,
                        modifier = Modifier.weight(1f).padding(horizontal = 12.dp).semantics { liveRegion = LiveRegionMode.Polite },
                    )
                    IconButton(onClick = { number = number.dropLast(1) }, modifier = Modifier.size(side(72))) {
                        Icon(Icons.AutoMirrored.Filled.Backspace, stringResource(R.string.delete), Modifier.size(part(36)))
                    }
                }
                listOf("123", "456", "789", "*0#").forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        row.forEach { key ->
                            Button(
                                { number += key }, Modifier.weight(1f).heightIn(min = side(88)), shape = RoundedCornerShape(16.dp),
                                colors = ButtonDefaults.buttonColors(MaterialTheme.colorScheme.surfaceContainerHighest, MaterialTheme.colorScheme.onSurface),
                            ) { Text("$key", style = MaterialTheme.typography.displaySmall.onButton()) }
                        }
                    }
                }
                Button(
                    { onCall(number) }, Modifier.fillMaxWidth().heightIn(min = side(80)), enabled = number.any(Char::isDigit), shape = RoundedCornerShape(16.dp),
                    colors = ButtonDefaults.buttonColors(Ekv.CallGreen, Color.White, MaterialTheme.colorScheme.surfaceContainerHighest, MaterialTheme.colorScheme.onSurfaceVariant),
                ) { Icon(Icons.Filled.Phone, stringResource(R.string.call), Modifier.size(part(40))) }
            }
        }
    }
}

/** Over everything while the phone beeps. */
@Composable
fun FindPhoneAlert(onStop: () -> Unit) {
    AlertDialog(
        onDismissRequest = onStop,
        title = { Text(stringResource(R.string.phone_here), style = MaterialTheme.typography.headlineLarge, fontWeight = FontWeight.Bold) },
        confirmButton = {
            Button(onStop, Modifier.fillMaxWidth().heightIn(min = side(80)), shape = RoundedCornerShape(16.dp)) {
                Text(stringResource(R.string.stop_alarm), style = MaterialTheme.typography.titleLarge.onButton())
            }
        },
    )
}
