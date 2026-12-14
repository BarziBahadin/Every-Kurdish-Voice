package org.everykurdishvoice.app.ui

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.sp

/**
 * v5 "deep teal" with one warm gold accent on the orb, as on iOS (`Palette` in ios/EveryKurdishVoice/Theme.swift):
 * the owner chose it on 2026-12-14, then a "de-AI" pass cut gold back to the orb alone. Values are the iOS ones,
 * measured there for WCAG AA. Teal tints, greys and red follow light/dark through [MaterialTheme.colorScheme].
 */
object Ekv {
    /** Filled buttons, photo circles and the orb: one fill in both modes, so white on it stays AA (7.6:1). */
    val BrandFill = Color(0xFF0F5E59)
    /** The orb's gold mic and glow: the app's one accent. Nowhere else. */
    val OrbGold = Color(0xFFE3B661)
    val CallGreen = Color(0xFF1E7B3A)
    val HelpFill = Color(0xFFC4281C)
}

private val Light = lightColorScheme(
    primary = Color(0xFF0F5E59), onPrimary = Color.White,
    error = Color(0xFFC4281C), onError = Color.White,
    background = Color(0xFFF2F6F5), surface = Color(0xFFF2F6F5),
    onBackground = Color(0xFF111114), onSurface = Color(0xFF111114), onSurfaceVariant = Color(0xFF52615F),
    surfaceContainer = Color.White, surfaceContainerLow = Color.White, surfaceContainerHigh = Color.White,
    surfaceContainerHighest = Color(0xFFE4ECEA), outlineVariant = Color(0xFFD5DFDD),
)
private val Dark = darkColorScheme(
    // Light enough to read on the dark card; filled buttons use Ekv.BrandFill.
    primary = Color(0xFF31A196), onPrimary = Color.White,
    error = Color(0xFFFF6961), onError = Color.Black,
    background = Color(0xFF061A19), surface = Color(0xFF061A19),
    onBackground = Color.White, onSurface = Color.White, onSurfaceVariant = Color(0xFFAFC8C5),
    surfaceContainer = Color(0xFF0C2826), surfaceContainerLow = Color(0xFF0C2826), surfaceContainerHigh = Color(0xFF0C2826),
    surfaceContainerHighest = Color(0xFF163633), outlineVariant = Color(0xFF1F403D),
)

/**
 * The iOS text styles (largeTitle 34 … footnote 13), scaled by the phone's font size. Arabic-script Kurdish
 * (ە ێ ۆ ڵ ڕ) gets 0.35× extra line spacing so marks never touch or clip; Latin Kurmanji 0.18×, as on iOS.
 */
private fun kurdishType(arabic: Boolean): Typography {
    fun style(size: Int, weight: FontWeight = FontWeight.Normal) =
        TextStyle(fontSize = size.sp, lineHeight = (size * (1.2f + if (arabic) 0.35f else 0.18f)).sp, fontWeight = weight)
    return Typography(
        displaySmall = style(34, FontWeight.Bold),          // largeTitle
        headlineLarge = style(28, FontWeight.SemiBold),     // title
        headlineMedium = style(22),                         // title2
        titleLarge = style(20),                             // title3
        titleMedium = style(17, FontWeight.SemiBold),       // headline
        bodyLarge = style(17),                              // body
        bodyMedium = style(15),                             // subheadline
        bodySmall = style(13),                              // footnote
        labelLarge = style(17, FontWeight.SemiBold),        // buttons
    )
}

@Composable
fun EkvTheme(content: @Composable () -> Unit) {
    // Right to left means Arabic script (Sorani, Southern, Hawrami); Kurmanji is Latin, left to right.
    val arabic = LocalLayoutDirection.current == LayoutDirection.Rtl
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) Dark else Light, typography = kurdishType(arabic), content = content)
}
