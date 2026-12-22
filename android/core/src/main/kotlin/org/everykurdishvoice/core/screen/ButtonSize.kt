package org.everykurdishvoice.core.screen

/** The size of the app's own buttons, chosen in Settings (owner, 2026-12-22). Saved as a step, as on the iPhone; 0 is the design's own size. Sizes are dp. */
object ButtonSize {
    val STEPS = -2..3
    private val SCALES = listOf(0.7f, 0.85f, 1f, 1.15f, 1.3f, 1.5f)

    fun scale(step: Int) = SCALES[(if (step in STEPS) step else 0) - STEPS.first]

    /** A height or width that is tapped: never under 60, or 48 (Android's own least) for who chose smaller buttons. */
    fun side(design: Int, scale: Float) = maxOf(if (scale < 1) 48f else 60f, design * scale)

    /** The words on a button: never under 20. */
    fun label(design: Int, scale: Float) = maxOf(20f, design * scale)

    /** Help, and the names that call the family, grow with the others but are never smaller than designed. */
    fun notSmaller(scale: Float) = maxOf(1f, scale)

    /**
     * The largest size up to [scale] at which the parts that don't scroll fit a page [height] high and leave room in the middle:
     * Help (64), two answers (200; 100 on a [low] page), the smaller button (64) and the space around them.
     */
    fun fitting(scale: Float, height: Float): Float {
        val fits = if (low(height)) (height - 36 - 40) / 228 else (height - 44 - 120) / 328
        return minOf(scale, maxOf(1f, fits))
    }

    /** Too low for the full-size buttons: a phone on its side, or the keyboard is open. */
    fun low(height: Float) = height < 560
}
