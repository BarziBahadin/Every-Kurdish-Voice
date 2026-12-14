package org.everykurdishvoice.core

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals

/** One letter normaliser for every matcher (iOS `KurdishText`). */
class KurdishTextTest {
    @Test
    fun `Arabic-keyboard look-alikes become Kurdish letters`() {
        assertEquals("دایکەم کوردی", KurdishText.letters("دايكه‌م كوردي")) // ه plus a zero-width non-joiner is ە
        assertEquals("هەولێر", KurdishText.letters("ھەولێر")) // ھ is h
    }
}
