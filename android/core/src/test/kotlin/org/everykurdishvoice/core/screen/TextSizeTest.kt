package org.everykurdishvoice.core.screen

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** The owner's slider for the text size (2026-12-22). It moves the step the voice commands already change. */
class TextSizeTest {
    /** Android's own sizes: 0.85 to 1.3, up to 2 from Android 14. */
    private val phones = listOf(0.85f, 1f, 1.15f, 1.3f, 1.5f, 1.8f, 2f)

    @Test
    fun `0 is the phone's own size, and the slider goes to 1_9 times it`() {
        for (phone in phones) assertEquals(phone, TextSize.fontScale(0, phone))
        assertEquals(1.9f, TextSize.fontScale(6, 1f), 0.001f)
        assertEquals(0.9f to 0.8f, TextSize.fontScale(-1, 1f) to TextSize.fontScale(-2, 1f))
        assertEquals(TextSize.fontScale(-2, 1f), TextSize.fontScale(-4, 1f), "saved before 22 December, when voice went further down")
    }

    @Test
    fun `every step can be seen, whatever the phone's own size`() {
        for (phone in phones) TextSize.VOICE.zipWithNext { a, b ->
            assertTrue(TextSize.fontScale(b, phone) / TextSize.fontScale(a, phone) > 1.02f, "$a to $b on $phone")
        }
    }

    @Test
    fun `it never gets larger than the pages were made for`() {
        for (phone in phones) for (step in TextSize.VOICE) assertTrue(TextSize.fontScale(step, phone) <= 2.501f, "$step on $phone")
    }

    @Test
    fun `a step set by voice beyond the slider stays until the slider moves`() {
        assertEquals(-2..6, TextSize.SLIDER)
        assertEquals(6, TextSize.thumb(8))
        assertEquals(-2, TextSize.thumb(-4))
        assertEquals(8, TextSize.moved(saved = 8, thumb = 6), "touched, not moved")
        assertEquals(5, TextSize.moved(saved = 8, thumb = 5))
        assertEquals(0, TextSize.moved(saved = 0, thumb = 0))
    }
}
