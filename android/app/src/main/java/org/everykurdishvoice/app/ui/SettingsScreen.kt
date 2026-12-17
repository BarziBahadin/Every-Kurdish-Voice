package org.everykurdishvoice.app.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Home
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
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
import org.everykurdishvoice.core.KurdishVariety

/** For the family member who sets the phone up: language, the «برادەر» wake word, family links and WhatsApp. */
@Composable
fun SettingsScreen(
    variety: KurdishVariety,
    wakeOn: Boolean,
    onVariety: (KurdishVariety) -> Unit,
    onWake: (Boolean) -> Unit,
    onFamilySetup: () -> Unit,
    whatsApp: Boolean,
    onWhatsApp: (Boolean) -> Unit,
    /** null: no home is saved. It returns what to tell the person. */
    onForgetHome: (() -> String)?,
    onBack: () -> Unit,
) {
    SubPage(stringResource(R.string.settings), onBack) {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(stringResource(R.string.language), style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(horizontal = 8.dp))
            Section {
                KurdishVariety.entries.forEachIndexed { i, v ->
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 72.dp).clickable { onVariety(v) }.padding(horizontal = 16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RadioButton(selected = v == variety, onClick = { onVariety(v) })
                        Spacer(Modifier.width(12.dp))
                        Text(v.title, style = MaterialTheme.typography.titleLarge)
                    }
                    if (i < KurdishVariety.entries.lastIndex) HorizontalDivider(Modifier.padding(start = 72.dp))
                }
            }
            Section { SwitchRow(stringResource(R.string.wake_on), wakeOn, onWake) }
            Section { MenuRow(Icons.Filled.Groups, MaterialTheme.colorScheme.primary, stringResource(R.string.family_setup), divider = false, onClick = onFamilySetup) }
            Section { SwitchRow(stringResource(R.string.whatsapp_calls), whatsApp, onWhatsApp) }
            Text(stringResource(R.string.whatsapp_help), style = MaterialTheme.typography.bodyMedium, modifier = Modifier.padding(horizontal = 8.dp))
            // Saved by «بمبە بۆ ماڵەوە»; for when it was saved in the wrong place, or the person moved.
            var homeNote by remember { mutableStateOf("") }
            if (homeNote.isNotEmpty()) Text(homeNote, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.padding(horizontal = 8.dp))
            if (onForgetHome != null) {
                Section { MenuRow(Icons.Filled.Home, MaterialTheme.colorScheme.primary, stringResource(R.string.forget_home), divider = false) { homeNote = onForgetHome() } }
            }
        }
    }
}

@Composable
private fun SwitchRow(title: String, on: Boolean, onChange: (Boolean) -> Unit) = Row(
    Modifier.fillMaxWidth().heightIn(min = 88.dp).clickable { onChange(!on) }.padding(horizontal = 20.dp),
    verticalAlignment = Alignment.CenterVertically,
) {
    Text(title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
    Switch(checked = on, onCheckedChange = onChange)
}
