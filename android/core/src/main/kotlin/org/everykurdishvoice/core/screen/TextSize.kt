package org.everykurdishvoice.core.screen

/** Steps from the phone's own text size, in this app only: by voice («نووسینەکە گەورەتر بکە») or with the slider in Settings (owner, 2026-12-22). */
object TextSize {
    val VOICE = -2..8
    val SLIDER = -2..6

    /** The pages were made for text up to this size. */
    private const val LARGEST = 2.5f

    /** 15 % a step, or less on a phone whose own text is already large, so that every step still shows. */
    fun fontScale(step: Int, phone: Float): Float {
        val growth = minOf(0.15f, (LARGEST / phone - 1) / VOICE.last)
        val valid = step.coerceIn(VOICE)
        return phone * (1 + valid * if (valid < 0) 0.1f else growth)
    }

    /** Where the slider stands: voice can go further than its end. */
    fun thumb(saved: Int) = saved.coerceIn(SLIDER)

    /** What to save when the slider is let go at [thumb]: a step beyond its end stays until it really moves. */
    fun moved(saved: Int, thumb: Int) = if (thumb == thumb(saved)) saved else thumb
}
