package org.everykurdishvoice.core.screen

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ScreenRulesTest {
    /** A second, shaky tap on «قسە بکە» must not press the «بوەستە» that took its place. */
    @Test
    fun `a tap within half a second of a screen change is ignored`() {
        val guard = TapGuard(shownAt = 10_000)
        assertFalse(guard.accepts(10_000))
        assertFalse(guard.accepts(10_499))
        assertTrue(guard.accepts(10_500))
        assertTrue(guard.accepts(60_000))
    }

    @Test
    fun `a person without a photo shows the first letter of the name`() {
        assertEquals("د", initial("دایکم"))
        assertEquals("Ş", initial(" şêrîn"))
        assertEquals("ب", initial("«باوکم»"))
    }

    @Test
    fun `a bare number has no letter to show`() {
        assertNull(initial("0750 123 4567"))
        assertNull(initial("  "))
    }

    /** The last word can still change while the person speaks, so it is drawn lighter. */
    @Test
    fun `the last live word is the unsettled one`() {
        assertEquals("بیرم بخەرەوە " to "بخۆم", settled("بیرم بخەرەوە بخۆم"))
        assertEquals("" to "بیرم", settled("بیرم"))
        assertEquals("" to "", settled(" "))
    }

    @Test
    fun `only the newest work counts, and a newer tap cancels it`() {
        val starting = Newest()
        val first = starting.next()
        assertTrue(first())
        val second = starting.next()
        assertFalse(first(), "an older load that ends later is dropped")
        assertTrue(second())
        starting.drop()
        assertFalse(second(), "Help, Home and answers cancel a recording about to start")
    }

    private fun page(
        listening: Boolean = false, working: Boolean = false, question: Boolean = false, choosing: Boolean = false, tapped: Boolean = false,
        editing: Boolean = false, heard: String = "", reply: String = "", hint: Boolean = false,
    ) = Page.of(listening, working, question, choosing, tapped, editing, heard, reply, hint)

    @Test
    fun `one page at a time`() {
        assertEquals(Page.HOME, page())
        assertEquals(Page.CHECK, page(heard = "سڵاو"), "only written down")
        assertEquals(Page.DONE, page(heard = "سەعات چەندە", reply = "سەعات ٥ە"))
        assertEquals(Page.NOT_UNDERSTOOD, page(heard = "نانم بۆ بکە", reply = "تێنەگەیشتم", hint = true))
        assertEquals(Page.WORKING, page(working = true, heard = "سڵاو"))
        assertEquals(Page.LISTENING, page(listening = true, question = true, tapped = true, heard = "سڵاو"))
    }

    @Test
    fun `a tapped reminder shows over any reply, never over an open question`() {
        assertEquals(Page.REMINDER, page(tapped = true))
        assertEquals(Page.REMINDER, page(tapped = true, heard = "سڵاو", reply = "سڵاو"))
        assertEquals(Page.QUESTION, page(tapped = true, question = true, reply = "؟"))
        assertEquals(Page.DONE, page(tapped = true, choosing = true, reply = "کامیان؟"), "under the choices it would count as seen")
    }

    @Test
    fun `the edit page stays through replies and reminders, but a new question is never hidden`() {
        assertEquals(Page.EDIT, page(editing = true, heard = "سەعات چەندە", reply = "سەعات ٥ە"))
        assertEquals(Page.EDIT, page(editing = true, tapped = true))
        assertEquals(Page.QUESTION, page(editing = true, question = true))
        assertEquals(Page.EDIT, page(editing = true, working = true))
    }
}
