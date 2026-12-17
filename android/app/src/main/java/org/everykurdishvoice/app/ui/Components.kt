package org.everykurdishvoice.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandMatch

/** White rounded card on the grey page, as in Design A. */
@Composable
fun Section(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Card(
        shape = RoundedCornerShape(24.dp),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainer),
        modifier = modifier.fillMaxWidth(),
    ) { content() }
}

/** One big row: coloured icon tile, title, and a chevron that mirrors in right-to-left. One tap opens it. */
@Composable
fun MenuRow(icon: ImageVector, tint: Color, title: String, divider: Boolean, onClick: () -> Unit) {
    Column {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 88.dp).clickable(onClick = onClick).padding(horizontal = 20.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(56.dp).background(tint, RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) {
                Icon(icon, null, tint = Color.White, modifier = Modifier.size(32.dp))
            }
            Spacer(Modifier.width(20.dp))
            Text(title, style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(32.dp))
        }
        if (divider) HorizontalDivider(Modifier.padding(start = 96.dp))
    }
}

/** A round "photo" with a person outline; the colour tells family members apart at a glance. */
@Composable
fun Avatar(person: Person?, size: Dp) {
    val colour = Ekv.BrandFill
    Box(Modifier.size(size).background(colour, CircleShape), contentAlignment = Alignment.Center) {
        Icon(Icons.Filled.Person, null, tint = Color.White.copy(alpha = 0.92f), modifier = Modifier.size(size * 0.55f))
    }
}

/** A page under the main one: back link, big title, then its content. Back is also the system gesture. */
@Composable
fun SubPage(title: String, onBack: () -> Unit, content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding().navigationBarsPadding()
            .padding(horizontal = 16.dp),
    ) {
        TextButton(onClick = onBack, modifier = Modifier.heightIn(min = 56.dp)) {
            Icon(Icons.AutoMirrored.Filled.ArrowBack, null, Modifier.size(28.dp))
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.back), style = MaterialTheme.typography.titleMedium)
        }
        Text(title, style = MaterialTheme.typography.displaySmall, modifier = Modifier.padding(horizontal = 8.dp, vertical = 8.dp))
        content()
    }
}

/**
 * Every «بەڵێ» question, spoken or tapped: who or what, then one big yes and one big no.
 * Several matching contacts or commands are listed instead, one big button each. Saying the answer works too.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ConfirmSheet(
    state: UiState, onAnswer: (String) -> Unit, onCommand: (CommandMatch) -> Unit, onPerson: (Person) -> Unit, onDismiss: () -> Unit,
) {
    ModalBottomSheet(onDismissRequest = onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 24.dp).padding(bottom = 32.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            if (state.calling || state.choices.isNotEmpty()) Avatar(state.callee, 96.dp)
            Text(state.reply, style = MaterialTheme.typography.headlineMedium, textAlign = TextAlign.Center)
            if (state.choices.isNotEmpty()) {
                state.choices.forEach { person ->
                    BigButton(person.name, Icons.Filled.Phone, MaterialTheme.colorScheme.primary, Color.White) { onAnswer(person.name) }
                }
            }
            state.commands.forEach { command ->
                BigButton(command.spec.title, null, MaterialTheme.colorScheme.primary, Color.White) { onCommand(command) }
            }
            state.people.forEach { person ->
                BigButton(person.name, Icons.Filled.Person, MaterialTheme.colorScheme.primary, Color.White) { onPerson(person) }
            }
            if (state.confirming) {
                val yes = stringResource(if (state.calling) R.string.yes_call else R.string.yes)
                BigButton(yes, if (state.calling) Icons.Filled.Phone else Icons.Filled.Check, MaterialTheme.colorScheme.primary, Color.White) {
                    onAnswer(YES)
                }
            }
            BigButton(stringResource(R.string.no), null, MaterialTheme.colorScheme.surfaceContainerHighest, MaterialTheme.colorScheme.onSurface) {
                onAnswer(NO)
            }
        }
    }
}

@Composable
private fun BigButton(text: String, icon: ImageVector?, container: Color, content: Color, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        shape = RoundedCornerShape(16.dp),
        colors = ButtonDefaults.buttonColors(containerColor = container, contentColor = content),
        modifier = Modifier.fillMaxWidth().heightIn(min = 80.dp),
    ) {
        if (icon != null) {
            Icon(icon, null, Modifier.size(30.dp))
            Spacer(Modifier.width(12.dp))
        }
        Text(text, style = MaterialTheme.typography.labelLarge)
    }
}

/** What a tap on the yes/no buttons says to the assistant: the same words as speaking them. */
const val YES = "بەڵێ"
const val NO = "نەخێر"
