package org.everykurdishvoice.core

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.ReminderStore
import org.junit.jupiter.api.Test
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Routing order as on iOS: calling, then reminders, then fixed answers. */
class RouterTest {
    private val now = ZonedDateTime.of(2026, 12, 14, 20, 5, 0, 0, ZoneId.of("Asia/Baghdad"))
    private val saved = mutableListOf<Reminder>()
    private val router = Router(
        calls = CallConversation(book = FamilyBook().link(Person("ئارام", "0750111"), Role.SON), contacts = { emptyList() }),
        reminders = ReminderConversation(object : ReminderStore {
            override fun all() = saved.toList()
            override fun save(reminder: Reminder) { saved += reminder }
            override fun remove(ids: Collection<String>) { saved.removeAll { it.id in ids } }
        }, clock = { now }),
        answers = QuickAnswer(),
        clock = { now },
    )

    private fun say(text: String) = runBlocking { router.handle(text) }

    @Test
    fun `a call is confirmed before dialling`() {
        val ask = say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(HistoryAction.CALL, ask.history)
        assertNull(ask.dial)
        assertTrue(router.confirming)
        assertEquals("0750111", say("بەڵێ").dial?.number)
    }

    @Test
    fun `a dropped question is answered as a new request, or the drop is said`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals("ئێستا کاتژمێر ٨:٠٥ی شەوە.", say("کاتژمێر چەندە؟").reply)
        assertTrue(!router.waiting)
        say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals("تێنەگەیشتم، پەیوەندی نەکرا.", say("ئەمڕۆ هەوا خۆشە").reply)
        say("بیرم بخەرەوە سەعات ٩ دەرمانەکەم بخۆم")
        assertEquals("هیچ نەگۆڕا.", say("ئەمڕۆ هەوا خۆشە").reply)
        assertTrue(saved.isEmpty())
    }

    @Test
    fun `a reminder, then a fixed answer, then plain text`() {
        assertEquals(HistoryAction.REMINDER, say("بیرم بخەرەوە سەعات ٩ دەرمانەکەم بخۆم").history)
        say("بەڵێ")
        assertEquals(1, saved.size)
        val time = say("کاتژمێر چەندە؟")
        assertEquals(HistoryAction.ANSWER, time.history)
        assertEquals("ئێستا کاتژمێر ٨:٠٥ی شەوە.", time.reply)
        assertEquals(HistoryAction.NONE, say("ئەمڕۆ هەوا خۆشە").history)
    }

    @Test
    fun `stop returns the stop action and says nothing`() {
        val stop = say("بوەستە")
        assertEquals(Action.Stop, stop.action)
        assertEquals("", stop.reply)
    }

    @Test
    fun `repeat says the last reply of any feature`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        say("نا")
        assertEquals("باشە، پەیوەندی ناکەم.", say("دووبارەی بکەرەوە").reply)
    }
}
