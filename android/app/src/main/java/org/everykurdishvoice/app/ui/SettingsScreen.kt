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
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.KurdishVariety

/** For the family member who sets the phone up: language, the «برادەر» wake word, and family links. */
@Composable
fun SettingsScreen(
    variety: KurdishVariety,
    wakeOn: Boolean,
    onVariety: (KurdishVariety) -> Unit,
    onWake: (Boolean) -> Unit,
    onFamilySetup: () -> Unit,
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
            Section {
                Row(
                    Modifier.fillMaxWidth().heightIn(min = 88.dp).clickable { onWake(!wakeOn) }.padding(horizontal = 20.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(stringResource(R.string.wake_on), style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
                    Switch(checked = wakeOn, onCheckedChange = onWake)
                }
            }
            Section { MenuRow(Icons.Filled.Groups, MaterialTheme.colorScheme.primary, stringResource(R.string.family_setup), divider = false, onClick = onFamilySetup) }
        }
    }
}
