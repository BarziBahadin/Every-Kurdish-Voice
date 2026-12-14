package org.everykurdishvoice.core

import org.junit.jupiter.api.Test
import java.io.File
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Checks the app's interface strings (android/app/src/main/res) from here, where plain JUnit already runs.
 * Owner's wording picks, 2026-12-14 (brain/decisions.md): «سەعات», «مۆبایل», «قوفڵ», «بوەستە», «نا».
 */
class AppStringsTest {
    private val res = File("../app/src/main/res")

    private fun strings(folder: String): Map<String, String> =
        Regex("""<string name="([^"]+)">(.*?)</string>""").findAll(File(res, "$folder/strings.xml").readText())
            .associate { it.groupValues[1] to it.groupValues[2] }

    private val arabicScript = listOf("values-b+ckb", "values-b+sdh", "values-b+hac")

    @Test
    fun `every interface language has every string`() {
        val keys = strings("values").keys
        for (folder in arabicScript + "values-b+kmr") assertEquals(keys, strings(folder).keys, folder)
    }

    @Test
    fun `every language folder is packed into the app`() {
        val gradle = File("../app/build.gradle.kts").readText()
        for (folder in arabicScript + "values-b+kmr") assertTrue("\"${folder.removePrefix("values-")}\"" in gradle, "$folder missing from resourceConfigurations")
    }

    @Test
    fun `Sorani, Southern and Hawrami use the owner's words`() {
        for (folder in arabicScript) {
            val s = strings(folder)
            assertEquals("نا", s["no"], folder)
            assertEquals("بوەستە", s["stop"], folder)
            for ((key, text) in s) {
                for (avoid in listOf("ئایفۆن", "کاتژمێر", "قفڵ")) assertTrue(avoid !in text, "$folder/$key has «$avoid»: $text")
            }
        }
    }
}
