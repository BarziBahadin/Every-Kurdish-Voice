package org.everykurdishvoice.app.ui

import android.graphics.Bitmap
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.Backspace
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
import androidx.compose.runtime.produceState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandCatalog

/** «هەموو فەرمانەکان پیشان بدە»: every fixed command, in the words that work. The sentences are Sorani, so right to left. */
@Composable
fun CommandListScreen(onBack: () -> Unit) {
    SubPage(stringResource(R.string.all_commands), onBack) {
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
            Section {
                LazyColumn {
                    items(CommandCatalog.all) { command ->
                        Text(command.title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.fillMaxWidth().padding(20.dp))
                        HorizontalDivider()
                    }
                }
            }
        }
    }
}

/** «وێنەی خێزانەکەم پیشان بدە»: big faces with names. [photo] reads the picture from the phone's contacts. */
@Composable
fun FamilyPhotosScreen(family: List<Person>, photo: suspend (Person) -> Bitmap?, onBack: () -> Unit) {
    SubPage(stringResource(R.string.family), onBack) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            if (family.isEmpty()) Text(stringResource(R.string.no_family_photos), style = MaterialTheme.typography.titleLarge)
            family.forEach { person ->
                val picture by produceState<Bitmap?>(null, person) { value = photo(person) }
                picture?.let { Image(it.asImageBitmap(), null, Modifier.size(240.dp).clip(CircleShape), contentScale = ContentScale.Crop) }
                    ?: Avatar(person, 240.dp)
                Text(person.name, style = MaterialTheme.typography.headlineLarge, modifier = Modifier.padding(bottom = 16.dp))
            }
        }
    }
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
                        modifier = Modifier.weight(1f).padding(horizontal = 12.dp),
                    )
                    IconButton(onClick = { number = number.dropLast(1) }, modifier = Modifier.size(72.dp)) {
                        Icon(Icons.AutoMirrored.Filled.Backspace, stringResource(R.string.delete), Modifier.size(36.dp))
                    }
                }
                listOf("123", "456", "789", "*0#").forEach { row ->
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        row.forEach { key ->
                            Button(
                                { number += key }, Modifier.weight(1f).heightIn(min = 88.dp), shape = RoundedCornerShape(16.dp),
                                colors = ButtonDefaults.buttonColors(MaterialTheme.colorScheme.surfaceContainerHighest, MaterialTheme.colorScheme.onSurface),
                            ) { Text("$key", style = MaterialTheme.typography.displaySmall) }
                        }
                    }
                }
                Button(
                    { onCall(number) }, Modifier.fillMaxWidth().heightIn(min = 80.dp), enabled = number.any(Char::isDigit), shape = RoundedCornerShape(16.dp),
                    colors = ButtonDefaults.buttonColors(Ekv.CallGreen, Color.White),
                ) { Icon(Icons.Filled.Phone, stringResource(R.string.call), Modifier.size(40.dp)) }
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
            Button(onStop, Modifier.fillMaxWidth().heightIn(min = 80.dp), shape = RoundedCornerShape(16.dp)) {
                Text(stringResource(R.string.stop_alarm), style = MaterialTheme.typography.titleLarge)
            }
        },
    )
}
