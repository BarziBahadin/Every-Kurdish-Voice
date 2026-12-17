package org.everykurdishvoice.core

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.CommandStore
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.reminders.Reminder
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.everykurdishvoice.core.reminders.ReminderStore
import org.junit.jupiter.api.AfterEach
import org.junit.jupiter.api.Test
import java.io.File
import java.nio.file.Files
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Routing order as on iOS: calling, then reminders, then fixed answers. */
class RouterTest {
    private var now = ZonedDateTime.of(2026, 12, 14, 20, 5, 0, 0, ZoneId.of("Asia/Baghdad"))
    private val saved = mutableListOf<Reminder>()
    private val folder = Files.createTempDirectory("router").toFile()
    @AfterEach fun cleanUp() { folder.deleteRecursively() }

    private val phone = object : VoiceCommands.Device {
        val opened = mutableListOf<VoiceCommands.Opening>()
        override fun unlocked() = true
        override fun wouldAsk(permission: VoiceCommands.Permission) = false
        override suspend fun allowCamera() = true
        override suspend fun locate() = VoiceCommands.Located.Failed
        override suspend fun schedule(alarm: CommandStore.Alarm) = VoiceCommands.Scheduled.DONE
        override fun cancelAlarm(id: String) = Unit
        override fun isRinging(id: String) = false
        override suspend fun contacts() = emptyList<Person>()
        override fun battery() = null
        override fun offline() = false
        override fun freeSpace() = null
        override suspend fun open(what: VoiceCommands.Opening) = opened.add(what)
    }

    private val router = Router(
        calls = CallConversation(book = FamilyBook().link(Person("ئارام", "0750111"), Role.SON), contacts = { emptyList() }),
        reminders = ReminderConversation(object : ReminderStore {
            override fun all() = saved.toList()
            override fun save(reminder: Reminder) { saved += reminder }
            override fun remove(ids: Collection<String>) { saved.removeAll { it.id in ids } }
        }, clock = { now }),
        answers = QuickAnswer(),
        commands = VoiceCommands(CommandMatcher(CommandCatalog.all)::match, File(folder, "commands.json"), phone, { now }),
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
        assertEquals("ئێستا سەعات ٨:٠٥ی شەوە.", say("کاتژمێر چەندە؟").reply)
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
        assertEquals("ئێستا سەعات ٨:٠٥ی شەوە.", time.reply)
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

    @Test
    fun `a message asks first, then opens filled in`() {
        val ask = say("بە کوڕەکەم بڵێ من باشم")
        assertTrue(router.confirming && phone.opened.isEmpty(), ask.reply)
        assertEquals(HistoryAction.ANSWER, ask.history)
        say("بەڵێ")
        assertEquals(listOf<VoiceCommands.Opening>(VoiceCommands.Opening.Sms("0750111", "من باشم")), phone.opened)
    }

    @Test
    fun `a call request during a command question is a new request`() {
        say("بە کوڕەکەم بڵێ من باشم")
        val call = say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(HistoryAction.CALL, call.history)
        assertTrue(!router.commands.waiting && router.calls.confirming)
        assertEquals("0750111", say("بەڵێ").dial?.number)
        assertTrue(phone.opened.isEmpty())
    }

    @Test
    fun `a clear command drops a waiting call, ordinary speech drops a command question and says so`() {
        say("پەیوەندی بە کوڕەکەم بکە")
        say("واتساپ بکەرەوە")
        assertTrue(!router.waiting && phone.opened.size == 1)
        say("بە کوڕەکەم بڵێ من باشم")
        val plain = say("ئەمڕۆ هەوا خۆشە")
        assertEquals("تێنەگەیشتم، هیچم نەکرد.", plain.reply)
        assertEquals(HistoryAction.NONE, plain.history)
        assertEquals(1, phone.opened.size)
    }

    @Test
    fun `call again asks for the last number dialled`() {
        assertNull(say("دووبارە پەیوەندی بکەرەوە").dial)
        say("پەیوەندی بە کوڕەکەم بکە"); say("بەڵێ")
        val again = say("دووبارە پەیوەندی بکەرەوە")
        assertTrue(router.confirming && again.dial == null, again.reply)
        assertEquals("0750111", say("بەڵێ").dial?.number)
    }

    @Test
    fun `copy takes the last sentence that was only written down, as it was said`() {
        say("ئەمڕۆ هەوا خۆشە")
        say("کاتژمێر چەندە؟")
        assertEquals(VoiceCommands.AppAction.Copy("ئەمڕۆ هەوا خۆشە"), say("قسەکەم کۆپی بکە").app)
    }

    @Test
    fun `a misheard reminder from real speech is repaired first`() {
        assertEquals(HistoryAction.REMINDER, say("بیرم پخەرەوە دەدەقەیتر نان بخۆم").history)
        assertTrue(router.reminders.confirming)
    }

    @Test
    fun `a tap after 60 seconds does nothing`() {
        say("بە کوڕەکەم بڵێ من باشم")
        now = now.plusSeconds(61)
        val son = router.calls.book.callList()[0]
        assertNull(runBlocking { router.pick(son) })
        assertTrue(phone.opened.isEmpty())
    }
}
