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

private val Green = Color(0xFF0B6E4F)
private val Sun = Color(0xFFF2A900)

private val Light = lightColorScheme(
    primary = Green, onPrimary = Color.White, secondary = Sun, onSecondary = Color.Black,
    background = Color(0xFFFFFBF5), surface = Color(0xFFFFFBF5),
)
private val Dark = darkColorScheme(primary = Color(0xFF6FD3A8), onPrimary = Color.Black, secondary = Sun)

/** Large text everywhere: older users read without glasses. Sizes still follow the phone's font scale. */
private val Large = Typography().run {
    copy(
        displayMedium = displayMedium.copy(fontSize = 44.sp, lineHeight = 54.sp),
        headlineLarge = headlineLarge.copy(fontSize = 36.sp, lineHeight = 46.sp, fontWeight = FontWeight.SemiBold),
        headlineMedium = headlineMedium.copy(fontSize = 30.sp, lineHeight = 40.sp),
        titleLarge = titleLarge.copy(fontSize = 28.sp, lineHeight = 36.sp, fontWeight = FontWeight.SemiBold),
        bodyLarge = TextStyle(fontSize = 24.sp, lineHeight = 34.sp),
        bodyMedium = TextStyle(fontSize = 20.sp, lineHeight = 28.sp),
        labelLarge = labelLarge.copy(fontSize = 24.sp, fontWeight = FontWeight.SemiBold),
    )
}

@Composable
fun EkvTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = if (isSystemInDarkTheme()) Dark else Light, typography = Large, content = content)
}
