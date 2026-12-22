package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.Test
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Port of `.scratch/reminders/ConversationTests.swift`: the whole conversation with a pretend phone. What is asked, what is
 * really saved, and what stays after a failure. The iPhone's 64-notification checks are iOS only and not ported.
 */
class ReminderTalkTest {
    private val zone: ZoneId = ZoneId.of("Asia/Baghdad")
    private val now: ZonedDateTime = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)

    private inner class PretendPhone : ReminderStore {
        val saved = mutableListOf<Reminder>()
        var failAfter = Int.MAX_VALUE
        var unlocked = true
        val reminders = ReminderConversation(this, clock = { now }, unlocked = { unlocked })

        override fun all() = saved.toList()
        override fun save(reminder: Reminder) {
            if (failAfter == 0) throw IllegalStateException("pretend failure")
            failAfter--
            saved.removeAll { it.id == reminder.id }
            saved += reminder
        }
        override fun remove(ids: Collection<String>) { saved.removeAll { it.id in ids } }

        fun say(vararg texts: String) = texts.forEach { reminders.receive(it) }
        /** Title, repeat and clock time of everything saved. */
        val list get() = saved.map { item ->
            val clock = Instant.ofEpochMilli(item.at).atZone(zone)
            "${item.title} ${item.frequency.name.lowercase()} " + "%02d:%02d".format(clock.hour, clock.minute)
        }.sorted()
    }

    @Test
    fun `two times, one yes`() {
        val phone = PretendPhone()
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم")
        // 20:00 is «شەو» in the replies.
        val message = phone.reminders.message
        assertTrue(phone.saved.isEmpty() && "٨ی بەیانی" in message && "٨ی شەو" in message, "both times read back: $message")
        assertEquals(listOf("بەڵێ", "نەخێر"), phone.reminders.answers, "yes and no buttons")
        phone.say("بەڵێ")
        assertEquals(listOf("دەرمان بخۆم daily 08:00", "دەرمان بخۆم daily 20:00"), phone.list, "two reminders")
        assertTrue(phone.reminders.answers.isEmpty(), "no buttons after the answer")
    }

    @Test
    fun `half of them is worse than none`() {
        val phone = PretendPhone()
        phone.failAfter = 1
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی و ٨ی ئێوارە دەرمان بخۆم", "بەڵێ")
        assertTrue(phone.saved.isEmpty() && phone.reminders.message == Phrase.FAILED.text(Dialect.SORANI), "one of two failed: ${phone.list} ${phone.reminders.message}")
    }

    @Test
    fun `no, and not understood`() {
        val phone = PretendPhone()
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "نەخێر")
        assertTrue(phone.saved.isEmpty() && phone.reminders.message == Phrase.NOTHING_CHANGED.text(Dialect.SORANI), "no saves nothing")

        // Not understood: the editor opens with what is known, and says why
        phone.say("بیرم بخەرەوە ٣١ی نیسان سەعات نۆ بچم بۆ دکتۆر")
        assertTrue(phone.reminders.draft != null && !phone.reminders.waiting && phone.reminders.message == Phrase.TIME_UNCLEAR.text(Dialect.SORANI),
            "a day that doesn't exist opens the editor")
        phone.say("بیرم بخەرەوە سبەی بچم بۆ دکتۆر")
        assertEquals(now.toLocalDate().plusDays(1), phone.reminders.draft?.at?.let { Instant.ofEpochMilli(it).atZone(zone).toLocalDate() }, "the editor has the day said")
    }

    @Test
    fun `changing by voice`() {
        for ((text, want) in listOf(
            "بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦" to "دەرمان بخۆم daily 06:00",
            "بیرخستنەوەی دەرمان بۆ سەعات ٦ی ئێوارە بگۆڕە" to "دەرمان بخۆم daily 18:00",
            "کاتی بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات نۆ و نیو" to "دەرمان بخۆم daily 09:30",
        )) {
            val phone = PretendPhone()
            phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
            phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٩ی شەو نوێژ بکەم", "بەڵێ")
            phone.say(text)
            assertTrue(phone.reminders.confirming && "دەرمان بخۆم daily 08:00" in phone.list, "«$text» asks first: ${phone.reminders.message}")
            phone.say("بەڵێ")
            assertTrue(phone.list == listOf(want, "نوێژ بکەم daily 21:00").sorted() && phone.saved.size == 2, "«$text»: ${phone.list}")
        }
        val phone = PretendPhone()
        phone.say("Bîne bîra min her roj saet 8ê sibehê derman", "erê", "Bîranîna derman biguherîne bo saet 6")
        assertTrue(phone.reminders.confirming, "Kurmanji change asks: ${phone.reminders.message}")
        phone.say("erê")
        assertEquals(listOf("derman daily 06:00"), phone.list, "Kurmanji change")
        phone.say("Bîranîna derman biguherîne", "saet 7")
        assertTrue(phone.reminders.confirming, "change, then the time: ${phone.reminders.message}")
        phone.say("erê")
        assertEquals(listOf("derman daily 07:00"), phone.list, "change in two steps")
        phone.say("Bîranîna derman biguherîne bo saet 5 an 6")
        assertTrue(!phone.reminders.confirming && phone.list == listOf("derman daily 07:00"), "an unclear change is not done")
    }

    @Test
    fun `a failed change keeps the old reminder`() {
        val phone = PretendPhone()
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
        phone.failAfter = 0
        phone.say("بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦", "بەڵێ")
        assertTrue(phone.list == listOf("دەرمان بخۆم daily 08:00") && phone.reminders.message == Phrase.FAILED.text(Dialect.SORANI),
            "failed change: ${phone.list} ${phone.reminders.message}")
    }

    @Test
    fun `says how long it really runs`() {
        val phone = PretendPhone()
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی دوو مانگ حەب بخۆم")
        // iOS stops at 30 (its 64-notification limit) and says «تەنها»; Android rings until the end, so it says the real count.
        val count = Regex("، (\\p{Nd}+) جار، تا ").find(phone.reminders.message)?.groupValues?.get(1)?.map { Character.digit(it, 10) }?.joinToString("")?.toInt()
        assertTrue(count != null && count > 30 && "تەنها" !in phone.reminders.message, "two months: ${phone.reminders.message}")
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی بۆ ماوەی حەوت ڕۆژ حەب بخۆم")
        assertTrue("، ٧ جار، تا " in phone.reminders.message && "تەنها" !in phone.reminders.message, "seven days: ${phone.reminders.message}")
    }

    @Test
    fun `locked, nothing saved is read aloud, but a new reminder can be set`() {
        val phone = PretendPhone()
        phone.unlocked = false
        phone.say("بیرم بخەرەوە ڕۆژانە سەعات ٨ی بەیانی دەرمان بخۆم", "بەڵێ")
        assertEquals(1, phone.saved.size, "setting works when locked")
        for (text in listOf("بیرخستنەوەکانم چین", "بیرخستنەوەکانم بخوێنەوە", "ئۆڤانیا بیرخستنەوەی داهاتوو", "بیرخستنەوە لابە", "بیرخستنەوەی دەرمان لابە", "بیرخستنەوەی دەرمان بگۆڕە بۆ سەعات ٦")) {
            phone.say(text)
            assertTrue(phone.reminders.message in listOf(Phrase.UNLOCK_FIRST.text(Dialect.SORANI), Phrase.UNLOCK_FIRST.text(Dialect.BADINI)),
                "locked «$text»: ${phone.reminders.message}")
        }
        phone.unlocked = true
        phone.say("بیرخستنەوەکانم چین")
        assertTrue("دەرمان بخۆم" in phone.reminders.message, "unlocked list")
    }

    @Test
    fun `next reminder, then the one after`() {
        val phone = PretendPhone()
        phone.say("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم", "بەڵێ", "بیرم بخەرەوە سەعات ٩ی ئێوارە نان بکڕم", "بەڵێ")
        phone.say("ئۆڤانیا بیرخستنەوەی داهاتوو")
        assertTrue("دەرمانەکەم بخۆم" in phone.reminders.message, phone.reminders.message)
        phone.say("دواتر")
        assertTrue("نان بکڕم" in phone.reminders.message, phone.reminders.message)
        phone.say("دواتر")
        // «ئۆڤانیا» has «ڤ», so the reply may be Badini, as on iOS.
        assertTrue(phone.reminders.message in listOf(Phrase.NO_MORE.text(Dialect.SORANI), Phrase.NO_MORE.text(Dialect.BADINI)), phone.reminders.message)
        phone.say("ovanya next reminder")
        assertTrue("دەرمانەکەم بخۆم" in phone.reminders.message, phone.reminders.message)
    }

    /** No time, locked: nobody can "set it here", so it asks for the whole sentence with an example that works. */
    @Test
    fun `locked without a time, an example that works`() {
        for ((text, example) in listOf(
            "بیرم بخەرەوە نان بکڕم" to "بیرم بخەرەوە سەعات نۆ نان بکڕم", "Bîne bîra min nan bikirim" to "bîne bîra min saet neh nan bikirim",
            "بینە بیرا من نانی بکڕم ئەڤرۆ" to "بینە بیرا من سەعەت نەه نانی بکڕم",
        )) {
            val phone = PretendPhone()
            phone.unlocked = false
            phone.say(text)
            assertTrue(example in phone.reminders.message, "locked, no time: ${phone.reminders.message}")
            assertTrue(ReminderParser.parse(example, now)?.date != null, "the example has a time: $example")
            phone.say(example)
            assertTrue(phone.reminders.confirming, "then it asks to confirm: ${phone.reminders.message}")
        }
    }

    /** The buttons speak the person's dialect, and each of them works. */
    @Test
    fun `yes and no buttons in the dialect`() {
        for ((text, yes, no) in listOf(Triple("Bîne bîra min saet neh nan bikirim", "Erê", "Na"), Triple("بینە بیرا من سەعەت نەه نانی بکڕم", "ئەرێ", "نەخێر"))) {
            val phone = PretendPhone()
            phone.say(text)
            assertEquals(listOf(yes, no), phone.reminders.answers)
            phone.say(no)
            assertTrue(phone.saved.isEmpty() && !phone.reminders.waiting, "«$no» saves nothing")
            phone.say(text, yes)
            assertEquals(1, phone.saved.size, "«$yes» saves")
        }
    }

    @Test
    fun `before any sentence, the interface language`() {
        val kurmanji = ReminderConversation(PretendPhone(), clock = { now }, interfaceKurmanji = { true })
        assertEquals(Dialect.KURMANJI, kurmanji.dialect)
        assertEquals(Dialect.SORANI, PretendPhone().reminders.dialect)
    }
}
