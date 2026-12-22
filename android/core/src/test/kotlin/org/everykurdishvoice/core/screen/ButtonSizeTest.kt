package org.everykurdishvoice.core.screen

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** The owner's slider for the size of the buttons (2026-12-22). Sizes are dp. */
class ButtonSizeTest {
    private val scales = ButtonSize.STEPS.map(ButtonSize::scale)

    /** Saved as on the iPhone: 0 is the design's own size. */
    @Test
    fun `six steps, two of them smaller, and a damaged saved step counts as normal`() {
        assertEquals(listOf(0.7f, 0.85f, 1f, 1.15f, 1.3f, 1.5f), (-2..3).map(ButtonSize::scale))
        assertEquals(1f to 1f, ButtonSize.scale(-9) to ButtonSize.scale(99))
    }

    @Test
    fun `a button is never under 60, or 48 for who chose smaller ones, and its label never under 20`() {
        for (scale in scales) for (base in listOf(60, 64, 80, 136)) assertTrue(ButtonSize.side(base, scale) >= if (scale < 1) 48f else 60f, "$base at $scale")
        assertEquals(48f, ButtonSize.side(60, 0.7f))
        assertEquals(60f, ButtonSize.side(60, 1f))
        assertEquals(96f, ButtonSize.side(64, 1.5f))
        assertEquals(20f, ButtonSize.label(20, 0.7f))
        assertEquals(30f, ButtonSize.label(20, 1.5f))
    }

    @Test
    fun `the two smaller steps can be told apart on every button`() {
        for (base in listOf(60, 64, 80, 136)) {
            val (smallest, small, normal) = scales.take(3).map { ButtonSize.side(base, it) }
            assertTrue(smallest < small && small < normal, "$base: $smallest, $small, $normal")
        }
    }

    @Test
    fun `Help and the family names to call are never smaller than designed`() {
        assertEquals(listOf(1f, 1f, 1f, 1.15f, 1.3f, 1.5f), scales.map(ButtonSize::notSmaller))
    }

    /** Everything that doesn't scroll: Help, the large button or the two answers, the smaller button, and the space between them. */
    @Test
    fun `Help, Speak and the answers fit on every phone, with room in the middle`() {
        for (height in listOf(330, 400, 559, 560, 600, 692, 900)) for (scale in scales) {
            val fitted = ButtonSize.fitting(scale, height.toFloat())
            assertTrue(fitted <= scale)
            val low = height < 560
            val fixed = ButtonSize.side(64, ButtonSize.notSmaller(fitted)) + ButtonSize.side(if (low) 100 else 200, fitted) + ButtonSize.side(64, fitted) + if (low) 36 else 44
            assertTrue(height - fixed > if (low) 39.9 else 119.9, "$height at $scale leaves ${height - fixed}")
        }
        assertEquals(1.5f, ButtonSize.fitting(1.5f, 692f), "a 692 dp high phone shows the full size")
        assertEquals(1f, ButtonSize.fitting(1f, 250f), "never under today's size because of the room")
    }
}
