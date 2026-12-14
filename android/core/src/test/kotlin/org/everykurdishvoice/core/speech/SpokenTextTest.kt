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
        assertEquals(listOf("باشە.", "پەیوەندی بکەم؟"), SpokenText.sentences("باشە. پەیوەندی بکەم؟ ..."))
    }
}
