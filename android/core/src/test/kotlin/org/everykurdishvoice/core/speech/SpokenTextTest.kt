package org.everykurdishvoice.core.speech

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals

class SpokenTextTest {
    @Test
    fun `picks the voice by script`() {
        assertEquals(Voice.SORANI, SpokenText.voiceFor("پەیوەندی بە دایکم بکەم؟"))
        assertEquals(Voice.KURMANJI, SpokenText.voiceFor("Baş e."))
    }

    @Test
    fun `maps look-alike letters and Latin marks for the Sorani voice`() {
        assertEquals(java.text.Normalizer.normalize("کەی؟، وو", java.text.Normalizer.Form.NFD), SpokenText.normalised("كەي?, ۊ", Voice.SORANI))
    }

    @Test
    fun `splits after sentence ends and drops empty pieces`() {
        assertEquals(listOf("باشە، گوتت: دەرمان.", "ڕاستە؟"), SpokenText.sentences("باشە، گوتت: دەرمان. ڕاستە؟"))
        assertEquals(listOf("Erê!", "Baş e"), SpokenText.sentences("Erê!\nBaş e"))
        assertEquals(emptyList(), SpokenText.sentences("... ؟"))
    }
}
