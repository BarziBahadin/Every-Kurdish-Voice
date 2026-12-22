package org.everykurdishvoice.core.commands

import org.junit.jupiter.api.Test
import java.net.URI
import java.net.URLDecoder
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** The Google page, opened by a tap when the app didn't understand. From .scratch/ui-polish/main.swift. */
class GoogleSearchTest {
    /** What Google reads: exactly one parameter, q. */
    private fun words(text: String): String? = googleSearch(text)?.let { link ->
        val url = URI(link)
        assertEquals("https://www.google.com/search", "${url.scheme}://${url.host}${url.path}")
        assertNull(url.rawFragment)
        URLDecoder.decode(url.rawQuery.split("&").single().removePrefix("q="), "UTF-8")
    }

    @Test
    fun `Kurdish words and signs arrive whole`() {
        for (said in listOf("پایتەختی فەرەنسا کوێیە؟", "Kurd & Kurdistan + 50% #1 = ?")) assertEquals(said, words(" $said\n"))
    }

    @Test
    fun `nothing said, nothing to search`() = assertNull(googleSearch(" \n "))
}
