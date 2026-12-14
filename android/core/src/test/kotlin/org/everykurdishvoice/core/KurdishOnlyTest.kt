package org.everykurdishvoice.core

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** Russian-output bug (iOS 40e38ad, 2026-12-14): a multilingual model wrote «срачепа» for unclear Kurdish speech. */
class KurdishOnlyTest {
    @Test
    fun `pieces Kurdish can be written with are allowed`() {
        for (piece in listOf("سڵاو", "ڕێ", "ۆ", "ە", "ڤ", "٤٥", "؟", "،", "ê", "Ş", "çû", "R", "12", " ", ".", "", "‌")) {
            assertTrue(KurdishText.canWrite(piece), "should allow «$piece»")
        }
    }

    @Test
    fun `other scripts are blocked`() {
        for (piece in listOf("п", "срачепа", "窝", "搓", " ⁇ ", "ы", "α", "ש", "ก", "é", "ñ")) {
            assertFalse(KurdishText.canWrite(piece), "should block «$piece»")
        }
    }

    @Test
    fun `token mask keeps the blank and blocks Cyrillic`() {
        assertEquals(listOf(true, true, false, true, false), KurdishText.allowedTokens(listOf("п", "ڵ", "с", "ê", "窝")))
    }

    @Test
    fun `every transcript keeps only Kurdish`() {
        assertEquals("", KurdishText.transcript("срачепа"))
        assertEquals("", KurdishText.transcript(" ⁇ 窝 "))
        assertEquals("سڵاو چۆنی", KurdishText.transcript("سڵاو срачепа چۆنی"))
        assertEquals("Silav, tu çawa yî?", KurdishText.transcript("Silav, tu çawa yî?"))
        assertEquals("سەعات ٨:٠٥", KurdishText.transcript("سەعات ٨:٠٥"))
        // Arabic-keyboard look-alikes become Kurdish letters; the non-joiner stays (it shapes Sorani words).
        assertEquals("کوڕەکەم بی", KurdishText.transcript("كوڕەکەم بي"))
        assertEquals("ه‌یە", KurdishText.transcript("ه‌یە"))
    }
}
