package org.everykurdishvoice.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import org.everykurdishvoice.app.R
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.Arrangement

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
            Modifier.fillMaxWidth().heightIn(min = side(88)).clickable(onClick = onClick).padding(horizontal = 20.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.size(part(56)).background(tint, RoundedCornerShape(14.dp)), contentAlignment = Alignment.Center) {
                Icon(icon, null, tint = Color.White, modifier = Modifier.size(part(32)))
            }
            Spacer(Modifier.width(20.dp))
            Text(title, style = MaterialTheme.typography.titleLarge.onButton(), modifier = Modifier.weight(1f))
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(part(32)))
        }
        if (divider) HorizontalDivider(Modifier.padding(start = 96.dp))
    }
}

/** A page under the main one: back link, big title, then its content. Back is also the system gesture. */
@Composable
fun SubPage(title: String, onBack: () -> Unit, /** Beside Back, at the other side. */ action: @Composable () -> Unit = {}, content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background).statusBarsPadding().navigationBarsPadding()
            .padding(horizontal = 16.dp),
    ) {
        Row(Modifier.fillMaxWidth(), Arrangement.SpaceBetween, Alignment.CenterVertically) {
            TextButton(onClick = onBack, modifier = Modifier.heightIn(min = side(60))) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, null, Modifier.size(part(28)))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.back), style = MaterialTheme.typography.titleMedium.onButton())
            }
            action()
        }
        Text(title, style = MaterialTheme.typography.displaySmall, modifier = Modifier.padding(horizontal = 8.dp, vertical = 8.dp).semantics { heading() })
        content()
    }
}

/** Yes or no under a question in a dialog: Material's own are too low and too small for older people. */
@Composable
fun DialogButton(text: String, danger: Boolean = false, onClick: () -> Unit) = TextButton(onClick, Modifier.heightIn(min = side(60))) {
    Text(text, style = MaterialTheme.typography.titleLarge.onButton(), color = if (danger) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary)
}
