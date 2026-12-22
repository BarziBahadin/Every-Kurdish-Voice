package org.everykurdishvoice.core.screen

import org.junit.jupiter.api.Test
import java.io.File
import kotlin.math.pow
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Checks the new design's colours and texts (android/app) from here, where plain JUnit already runs. */
class CalmDesignTest {
    private val res = File("../app/src/main/res")
    private val theme = File("../app/src/main/java/org/everykurdishvoice/app/ui/calm/CalmTheme.kt").readText()

    private fun palette(name: String): Map<String, Long> =
        Regex("""(\w+) = Color\(0xFF([0-9A-F]{6})\)""").findAll(theme.substringAfter("val $name = ").substringBefore("\n)"))
            .associate { it.groupValues[1] to it.groupValues[2].toLong(16) }

    private fun luminance(rgb: Long): Double {
        val (r, g, b) = listOf(16, 8, 0).map { shift ->
            val c = (rgb shr shift and 0xFF) / 255.0
            if (c <= 0.04045) c / 12.92 else ((c + 0.055) / 1.055).pow(2.4)
        }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    private fun contrast(a: Long, b: Long): Double {
        val (dark, light) = listOf(luminance(a), luminance(b)).sorted()
        return (light + 0.05) / (dark + 0.05)
    }

    @Test
    fun `every text colour reads at 4,5 to 1 in light and dark`() {
        assertEquals(21.0, contrast(0x000000, 0xFFFFFF), 0.001)
        val pairs = listOf(
            "text" to "page", "text" to "card", "grey" to "page", "grey" to "card", "link" to "page", "link" to "card",
            "link" to "tone1", "link" to "tone2", "onMain" to "main", "onStop" to "stop", "onYes" to "yes", "onHelp" to "help",
           
        )
        for (name in listOf("CalmLight", "CalmDark")) {
            val colours = palette(name)
            for ((front, back) in pairs) {
                val ratio = contrast(colours.getValue(front), colours.getValue(back))
                assertTrue(ratio >= 4.5, "$name: $front on $back is $ratio")
            }
            assertTrue(contrast(colours.getValue("bars"), colours.getValue("page")) >= 3.0, "$name: the listening bars")
        }
    }

    private fun strings(folder: String): Map<String, String> =
        Regex("""<string name="([^"]+)">(.*?)</string>""").findAll(File(res, "$folder/strings_calm.xml").readText())
            .associate { it.groupValues[1] to it.groupValues[2] }

    @Test
    fun `every language has every new text, in the owner's words`() {
        val keys = strings("values").keys
        assertTrue(keys.isNotEmpty())
        for (folder in listOf("values-b+ckb", "values-b+kmr", "values-b+sdh", "values-b+hac")) {
            val texts = strings(folder)
            assertEquals(keys, texts.keys, folder)
            for ((key, text) in texts) for (avoid in listOf("ئایفۆن", "کاتژمێر", "قفڵ")) assertTrue(avoid !in text, "$folder/$key has «$avoid»")
        }
    }
}
