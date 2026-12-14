package org.everykurdishvoice.core.speech

import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.TestFactory
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** Port of `.scratch/tts/tests/main.swift`: what the voice says for numbers, times, dates and phone numbers. */
class SpokenNumbersTest {
    private val mobile = "سفر حەوت پێنج سفر، یەک دوو سێ، چوار پێنج شەش حەوت"
    private val date = "چواردە، مانگی دوازدە، دوو هەزار و بیست و شەش"

    @TestFactory
    fun spoken() = listOf(
        Triple("3", Voice.SORANI, "سێ"),
        Triple("٣", Voice.SORANI, "سێ"),
        Triple("3", Voice.KURMANJI, "sê"),
        Triple("0", Voice.SORANI, "سفر"),
        Triple("12", Voice.KURMANJI, "diwanzdeh"),
        Triple("25", Voice.SORANI, "بیست و پێنج"),
        Triple("25", Voice.KURMANJI, "bîst û pênc"),
        Triple("90", Voice.SORANI, "نەوەد"),
        Triple("100", Voice.SORANI, "سەد"),
        Triple("250", Voice.SORANI, "دوو سەد و پەنجا"),
        Triple("250", Voice.KURMANJI, "du sed û pêncî"),
        Triple("1000", Voice.KURMANJI, "hezar"),
        Triple("2026", Voice.SORANI, "دوو هەزار و بیست و شەش"),
        Triple("2026", Voice.KURMANJI, "du hezar û bîst û şeş"),
        Triple("1500000", Voice.SORANI, "یەک ملیۆن و پێنج سەد هەزار"),
        Triple("ئەمە 2 دەرمانە", Voice.SORANI, "ئەمە دوو دەرمانە"),
        Triple("٩:٣٠", Voice.SORANI, "نۆ و نیو"),
        Triple("9:30", Voice.KURMANJI, "neh û nîv"),
        Triple("9:00", Voice.SORANI, "نۆ"),
        Triple("9:15", Voice.SORANI, "نۆ و پازدە خولەک"),
        Triple("17:45", Voice.SORANI, "پێنج و چل و پێنج خولەک، ئێوارە"),
        Triple("17:45", Voice.KURMANJI, "pênc û çil û pênc deqîqe, êvarê"),
        Triple("21:00", Voice.SORANI, "نۆ، شەو"),
        Triple("کاتژمێر 9:30 وەرە", Voice.SORANI, "کاتژمێر نۆ و نیو وەرە"),
        Triple("07501234567", Voice.SORANI, mobile),
        Triple("٠٧٥٠١٢٣٤٥٦٧", Voice.SORANI, mobile),
        Triple("0750 123 4567", Voice.SORANI, mobile),
        Triple("0750-123-4567", Voice.SORANI, mobile),
        Triple("07501234567", Voice.KURMANJI, "sifir heft pênc sifir, yek du sê, çar pênc şeş heft"),
        Triple("+964 750 123 4567", Voice.SORANI, "نۆ شەش چوار، حەوت پێنج سفر، یەک دوو سێ، چوار پێنج شەش حەوت"),
        Triple("ژمارەکەم 07501234567 ە", Voice.SORANI, "ژمارەکەم $mobile ە"),
        Triple("14/12/2026", Voice.SORANI, date),
        Triple("١٤/١٢/٢٠٢٦", Voice.SORANI, date),
        Triple("2026-12-14", Voice.SORANI, date),
        Triple("14/12/2026", Voice.KURMANJI, "çardeh, meha diwanzdeh, du hezar û bîst û şeş"),
        Triple("14/12", Voice.SORANI, "چواردە، مانگی دوازدە"),
        Triple("45/2/2026", Voice.SORANI, "چل و پێنج/دوو/دوو هەزار و بیست و شەش"),
    ).map { (written, voice, want) -> DynamicTest.dynamicTest("$written [$voice]") { assertEquals(want, SpokenText.spoken(written, voice)) } }

    @Test
    fun `the voice gets words, not digits`() {
        assertFalse(SpokenText.normalised("کاتژمێر 9:30", Voice.SORANI).any { it.isDigit() })
    }

    @Test
    fun `reply phrases`() {
        assertEquals("باشە، کاتژمێر نۆ و نیو، بەیانی، بیرت دەخەمەوە.", SpokenText.time(9, 30, Voice.SORANI).let { "باشە، کاتژمێر $it، بیرت دەخەمەوە." })
        assertEquals("yek, piştî nîvro", SpokenText.time(13, 0, Voice.KURMANJI))
        assertEquals("دوازدە و پێنج خولەک، شەو", SpokenText.time(0, 5, Voice.SORANI))
    }
}
