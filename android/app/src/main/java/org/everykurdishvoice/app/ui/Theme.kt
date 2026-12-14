package org.everykurdishvoice.app.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp

/** Design A (calm), chosen by the owner on 14 Dec 2026: grey page, white cards, Kurdish green, red speak button. */
object Ekv {
    val Green = Color(0xFF1E7B3A)
    val Red = Color(0xFFD71920)
    val Gold = Color(0xFFE0A100)
    val Grey = Color(0xFF8E8E93)
    val Ring = Color(0xFFD1D1D6)
    /** Soft photo-like colours for family avatars, in turn. */
    val Avatars = listOf(Color(0xFFD9A07F), Color(0xFF8FA3BC), Color(0xFFB194C9), Color(0xFFDFA2B2), Color(0xFF8CBF9C), Color(0xFFC9B27F))
}

private val Light = lightColorScheme(
    primary = Ekv.Green, onPrimary = Color.White, secondary = Ekv.Gold, onSecondary = Color.Black,
    error = Ekv.Red, background = Color(0xFFF2F2F7), surface = Color(0xFFF2F2F7),
    surfaceContainer = Color.White, surfaceContainerLow = Color.White, surfaceContainerHighest = Color(0xFFE9E9EB),
)
private val Dark = darkColorScheme(
    primary = Color(0xFF5DC07A), onPrimary = Color.Black, secondary = Ekv.Gold, error = Color(0xFFFF5A5F),
    surfaceContainer = Color(0xFF1C1C1E), surfaceContainerLow = Color(0xFF1C1C1E),
)

/** Large text everywhere: older users read without glasses. Sizes still follow the phone's font scale. */
private val Large = Typography().run {
    copy(
        displaySmall = displaySmall.copy(fontSize = 40.sp, lineHeight = 52.sp, fontWeight = FontWeight.Bold),
        headlineLarge = headlineLarge.copy(fontSize = 36.sp, lineHeight = 46.sp, fontWeight = FontWeight.SemiBold),
        headlineMedium = headlineMedium.copy(fontSize = 30.sp, lineHeight = 44.sp),
        titleLarge = titleLarge.copy(fontSize = 28.sp, lineHeight = 36.sp, fontWeight = FontWeight.Medium),
        titleMedium = titleMedium.copy(fontSize = 20.sp, lineHeight = 28.sp, fontWeight = FontWeight.SemiBold),
        bodyLarge = TextStyle(fontSize = 24.sp, lineHeight = 34.sp),
        bodyMedium = TextStyle(fontSize = 18.sp, lineHeight = 26.sp),
        labelLarge = labelLarge.copy(fontSize = 26.sp, fontWeight = FontWeight.SemiBold),
    )
}

@Composable
fun EkvTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) Dark else Light, typography = Large, content = content)
}
