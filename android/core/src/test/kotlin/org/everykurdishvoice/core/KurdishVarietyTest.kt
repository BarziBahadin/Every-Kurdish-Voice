package org.everykurdishvoice.core

import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import org.junit.jupiter.api.Test

/** Interface language: same codes as iOS `KurdishVariety`; Arabic-script interfaces run right to left. */
class KurdishVarietyTest {
    @Test
    fun `interface codes match iOS`() {
        assertEquals(listOf("ckb", "kmr", "kmr", "sdh", "hac"), KurdishVariety.entries.map { it.code })
    }

    @Test
    fun `Sorani, Southern and Hawrami are right to left, Kurmanji left to right`() {
        assertTrue(KurdishVariety.SORANI.rtl)
        assertTrue(KurdishVariety.SOUTHERN.rtl)
        assertTrue(KurdishVariety.HAWRAMI.rtl)
        assertFalse(KurdishVariety.KURMANJI.rtl)
    }

    @Test
    fun `a saved code is read back, and anything else is Sorani`() {
        assertEquals(KurdishVariety.HAWRAMI, KurdishVariety.of("hawrami"))
        assertEquals(KurdishVariety.SORANI, KurdishVariety.of(null))
        assertEquals(KurdishVariety.SORANI, KurdishVariety.of("english"))
    }
}
