package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.io.File
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** The spoken-yes flow from the iOS phone self-test, without notifications. */
class ReminderConversationTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private var now = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private val store = MemoryStore()
    private val talk = ReminderConversation(store, clock = { now })

    @Test
    fun `asks first, saves only after «بەڵێ»`() {
        assertTrue(talk.receive("بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم"))
        assertTrue(talk.confirming)
        assertEquals("بیرت دەخەمەوە: «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ١٠:٠١ی بەیانی. ڕاستە؟ بڵێ بەڵێ.", talk.message)
        assertTrue(store.all().isEmpty())
        assertTrue(talk.receive("بەڵێ"))
        assertEquals(1, store.all().size)
        assertTrue(talk.message.startsWith("باشە، لە بیرم دەبێت."))
        assertFalse(talk.waiting)
    }

    @Test
    fun `«نا» changes nothing`() {
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        talk.receive("نا")
        assertTrue(store.all().isEmpty())
        assertEquals("هیچ نەگۆڕا.", talk.message)
    }

    @Test
    fun `an answer that is not yes or no drops the question and is handled as a new request`() {
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        assertFalse(talk.receive("کاتژمێر چەندە؟"))
        assertFalse(talk.waiting)
        assertTrue(store.all().isEmpty())
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        assertTrue(talk.receive("بیرم بخەرەوە سەعات ٩ نان بخۆم"))
        assertTrue(talk.confirming && "نان بخۆم" in talk.message, talk.message)
    }

    @Test
    fun `a yes after 60 seconds changes nothing`() {
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        now = now.plusSeconds(61)
        talk.receive("بەڵێ")
        assertTrue(store.all().isEmpty())
    }

    @Test
    fun `lists, then cancels one by name after «بەڵێ»`() {
        store.save(Reminder(title = "دەرمانەکەم بخۆم", at = now.plusHours(2).toInstant().toEpochMilli(), frequency = Frequency.ONCE))
        store.save(Reminder(title = "بچم بۆ لای دکتۆر", at = now.plusHours(5).toInstant().toEpochMilli(), frequency = Frequency.ONCE))
        talk.receive("بیرخستنەوەکانم چین")
        assertTrue(talk.message.startsWith("ئەمانە بیرخستنەوەکانتن:\n١. «دەرمانەکەم بخۆم»"))
        talk.receive("بیرخستنەوەی دکتۆر بسڕەوە")
        assertTrue(talk.confirming)
        talk.receive("بەڵێ")
        assertEquals(listOf("دەرمانەکەم بخۆم"), store.all().map { it.title })
    }

    @Test
    fun `daily reminder moves to the next day`() {
        val r = Reminder(title = "x", at = now.withHour(8).toInstant().toEpochMilli(), frequency = Frequency.DAILY)
        assertEquals(now.plusDays(1).withHour(8), r.next(now))
        val once = Reminder(title = "x", at = now.minusHours(1).toInstant().toEpochMilli(), frequency = Frequency.ONCE)
        assertEquals(null, once.next(now))
    }

    @Test
    fun `the same reminder twice is not saved twice`() {
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        talk.receive("بەڵێ")
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        assertEquals("ئەم بیرخستنەوەیەت پێشتر هەیە، دووبارەم نەکردەوە.", talk.message)
        assertFalse(talk.waiting)
        assertEquals(1, store.all().size)
    }

    @Test
    fun `not a reminder is not handled`() {
        assertFalse(talk.receive("کاتژمێر چەندە"))
    }

    /** From .scratch/reminders/ConversationTests.swift: "Delete all my data". */
    @Test
    fun `delete all takes every reminder and the open question`() {
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم"); talk.receive("بەڵێ")
        talk.receive("بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی حەب بخۆم")
        assertTrue(talk.confirming, "a question is open")
        assertTrue(talk.deleteAll() && store.all().isEmpty(), "all reminders go")
        assertTrue(!talk.waiting && talk.message.isEmpty(), "and the question")
        talk.receive("بەڵێ")
        assertTrue(store.all().isEmpty(), "a late yes adds nothing")
    }

    @Test
    fun `a damaged reminders file is kept aside, and delete all takes it too`(@TempDir dir: File) {
        val file = File(dir, "reminders.json").apply { writeText("[{\"title\"") }
        val files = FileReminderStore(file)
        assertTrue(files.all().isEmpty())
        files.save(Reminder(title = "دەرمان", at = now.plusHours(1).toInstant().toEpochMilli(), frequency = Frequency.ONCE))
        assertEquals(1, FileReminderStore(file).all().size)
        assertEquals("[{\"title\"", dir.listFiles()!!.single { "damaged" in it.name }.readText())
        assertTrue(files.deleteAll() && dir.listFiles()!!.isEmpty())
    }

    private class MemoryStore : ReminderStore {
        private val items = mutableListOf<Reminder>()
        override fun all() = items.toList()
        override fun save(reminder: Reminder) { items.removeAll { it.id == reminder.id }; items += reminder }
        override fun remove(ids: Collection<String>) { items.removeAll { it.id in ids } }
    }
}
