package org.everykurdishvoice.app.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.times
import org.everykurdishvoice.core.screen.ButtonSize
import kotlin.math.roundToInt

/** How large the buttons are, from the slider in Settings. Every button of the app takes its sizes from the functions below. */
val LocalButtonScale = compositionLocalOf { 1f }

/** A height or width that is tapped. */
@Composable
fun side(design: Int): Dp = ButtonSize.side(design, LocalButtonScale.current).dp

/** An icon in a button, or the space around it. */
@Composable
fun part(design: Int): Dp = design * LocalButtonScale.current.dp

/** The words on a button, for `FitText`. */
@Composable
fun label(design: Int): Int = ButtonSize.label(design, LocalButtonScale.current).roundToInt()

/** The words on a button, for Material's `Text`. */
@Composable
fun TextStyle.onButton(): TextStyle {
    val larger = ButtonSize.label(fontSize.value.roundToInt(), LocalButtonScale.current) / fontSize.value
    return copy(fontSize = larger * fontSize, lineHeight = larger * lineHeight)
}
