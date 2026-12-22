package org.everykurdishvoice.core.wake

import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestFactory
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Port of `.scratch/wake-word/main.swift`. */
class WakeWordTest {
    private data class Case(val text: String, val final: Boolean, val command: String?)

    @TestFactory
    fun `finds the command after «برادەر»`() = listOf(
        Case("برادەر پەیوەندی بە دایکم بکە", true, "پەیوەندی بە دایکم بکە"),
        Case("برادەر کاتژمێر چەندە", true, "کاتژمێر چەندە"),
        Case("برادەر بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم", true, "بیرم بە هەرەوە سەعات پێم دەمێنەکەم بخۆم"),
        Case("ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ", true, null),
        Case("برادەرەکەم دوێنێ هاتە ماڵمان", true, null),
        Case("برادەر", false, null),
        Case("برادەر", true, ""),
        Case("برادەر پەیوەندی", false, "پەیوەندی"),
        Case("برادەربیرم بخەرەوە", false, "بیرم بخەرەوە"),
        Case("برا دەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
        Case("برادر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
        Case("بەرادەر کاتژمێر چەندە", false, "کاتژمێر چەندە"),
        Case("برادەرە، کاتژمێر چەندە؟", false, "کاتژمێر چەندە"),
        Case("برادەری من هات", true, null),
        Case("براكەم هات", true, null),
        Case("برادەرانم هاتن", true, null),
        Case("برادەریم لەگەڵ کرد", true, null),
        Case("ئێمە برادەرین", true, null),
    ).map { c -> DynamicTest.dynamicTest("«${c.text}» final=${c.final}") { assertEquals(c.command, WakeWord.command(c.text, c.final)) } }

    @Test
    fun `no false wake in 20 FLEURS Sorani predictions`() {
        val lines = javaClass.getResource("/fleurs-sorani-predictions.txt")!!.readText().lines().filter { it.isNotBlank() }
        assertEquals(20, lines.size)
        lines.forEach { assertNull(WakeWord.command(it, final = true), it) }
    }

    @Test
    fun `gate stays shut in quiet, opens with pre-roll, closes after 3 s of quiet`() {
        val gate = WakeGate()
        val quiet = ShortArray(1600)
        val loud = ShortArray(1600) { 3000 }
        repeat(20) { assertTrue(gate.push(quiet).feed.isEmpty()) }
        val opened = gate.push(loud)
        assertTrue(gate.open)
        assertTrue(opened.feed.sumOf { it.size } >= WakeGate.PRE_ROLL_LIMIT)
        repeat(29) { assertNull(gate.push(quiet).end, "closes before 3 s of quiet") }
        assertNotNull(gate.push(quiet).end)
        assertFalse(gate.open)
    }
}
