package org.everykurdishvoice.core.reminders

import org.junit.jupiter.api.Test
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Port of iOS `.scratch/reminders/DeliveryTests.swift`: a reminder must reach the person, or the app says why not. */
class ReminderDeliveryTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private var now = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, zone)
    private val store = object : ReminderStore {
        val items = mutableListOf<Reminder>()
        override fun all() = items.toList()
        override fun save(reminder: Reminder) { items.removeAll { it.id == reminder.id }; items += reminder }
        override fun remove(ids: Collection<String>) { items.removeAll { it.id in ids } }
    }
    private var delivery = ReminderDelivery()
    private val talk = ReminderConversation(store, delivery = { delivery }, clock = { now })

    private val quiet = "ئاگاداربە: لەوانەیە بیرخستنەوەکان نەبینیت یان نەبیستیت. لە ڕێکخستنەکانی مۆبایلەکەت، پیشاندان و دەنگی ئاگادارکردنەوەکان بکەرەوە."

    @Test
    fun `notifications on but the reminder channel off or silent still warns`() {
        assertNull(ReminderDelivery.of(enabled = true, importance = 4).warning)
        assertNull(ReminderDelivery.of(enabled = true, importance = 3).warning)
        assertNull(ReminderDelivery.of(enabled = true, importance = null).warning)
        assertEquals(Phrase.QUIET, ReminderDelivery.of(enabled = true, importance = 2).warning) // LOW: no sound
        assertEquals(Phrase.QUIET, ReminderDelivery.of(enabled = true, importance = 1).warning) // MIN
        assertEquals(Phrase.QUIET, ReminderDelivery.of(enabled = true, importance = 0).warning) // NONE: channel off
        assertEquals(Phrase.ALLOW_NOTIFICATIONS, ReminderDelivery.of(enabled = false, importance = 4).warning)
    }

    @Test
    fun `iOS wording, all three dialects`() {
        assertEquals(quiet, Phrase.QUIET.text(Dialect.SORANI))
        assertEquals("Hişyar be: dibe ku tu bîranînan nebînî an nebihîzî. Di mîhengên telefonê de, nîşandan û dengê agahdariyan veke.", Phrase.QUIET.text(Dialect.KURMANJI))
        assertEquals("هشیار بە: دبیت تو بیرئینانان نەبینی یان گوهـ لێ نەبی. د ڕێکخستنێن مۆبایلێ دا، نیشادان و دەنگێ ئاگەهداریان ڤەکە.", Phrase.QUIET.text(Dialect.BADINI))
    }

    @Test
    fun `saved while silent, says so, with the settings button`() {
        delivery = ReminderDelivery(heard = false)
        talk.receive("بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم")
        talk.receive("بەڵێ")
        assertEquals(1, store.items.size)
        assertEquals("باشە، لە بیرم دەبێت. «دەرمانەکەم بخۆم»، ئەمڕۆ سەعات ١٠:٠١ی بەیانی $quiet", talk.message)
        assertTrue(talk.needsSettings(talk.message))
    }

    @Test
    fun `notifications off, nothing saved, and the settings button`() {
        delivery = ReminderDelivery(allowed = false)
        talk.receive("بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم")
        talk.receive("بەڵێ")
        assertTrue(store.items.isEmpty())
        assertEquals("هیچ نەگۆڕا. تکایە لە ڕێکخستنەکانی مۆبایلەکەت ڕێگە بە ئاگادارکردنەوە بدە.", talk.message)
        assertTrue(talk.needsSettings(talk.message))
        assertFalse(talk.needsSettings("کاتژمێر ١٠ە"))
    }

    @Test
    fun `locked with notifications off, kept as the question with unlock first, and a yes after unlocking saves it`() {
        var unlocked = false
        val locked = ReminderConversation(store, delivery = { delivery }, clock = { now }, unlocked = { unlocked })
        delivery = ReminderDelivery(allowed = false)
        locked.receive("بیرم بخەرەوە دوای یەک خولەک دەرمانەکەم بخۆم")
        locked.receive("بەڵێ")
        assertTrue(store.items.isEmpty())
        assertTrue(locked.confirming)
        assertTrue(locked.message.startsWith(Phrase.UNLOCK_FIRST.text(Dialect.SORANI) + " بیرت دەخەمەوە"), locked.message)
        unlocked = true
        delivery = ReminderDelivery()
        locked.receive("بەڵێ")
        assertEquals(1, store.items.size)
    }

    @Test
    fun `on opening, warns only when reminders are waiting`() {
        delivery = ReminderDelivery(heard = false)
        assertNull(talk.checkDelivery())
        store.save(Reminder(title = "دەرمان", at = now.plusHours(1).toInstant().toEpochMilli(), frequency = Frequency.DAILY))
        assertEquals(quiet, talk.checkDelivery())
        assertTrue(talk.needsSettings(quiet))
        delivery = ReminderDelivery()
        assertNull(talk.checkDelivery())
        assertFalse(talk.needsSettings(quiet))
    }

    @Test
    fun `a tapped reminder has its own place, and nothing erases it`() {
        val said = "بیرخستنەوە: «نان بکڕە»، ئەمڕۆ سەعات ١٠:٠١ی بەیانی"
        talk.receive("بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم")
        val question = talk.message
        talk.opened("نان بکڕە", now.plusMinutes(1))
        assertEquals(said, talk.tapped)
        assertTrue(talk.confirming)
        assertEquals(question, talk.message, "the open question stays as it was")
        talk.opened("نان بکڕە", now.plusMinutes(1))
        assertEquals(said, talk.tapped, "tapped twice shows once")
        talk.clear()
        talk.receive("بیرم بخەرەوە سەعات ٩ نان بخۆم")
        assertEquals(said, talk.tapped, "Home and a new sentence keep it")
        talk.opened("دەرمان بخۆ", now)
        assertEquals(2, talk.tapped!!.lines().size)
    }

    @Test
    fun `a tapped reminder goes once it was really seen, or with all the data`() {
        talk.opened("نان بکڕە", now)
        talk.leftTapped(shownFor = 300)
        assertTrue(talk.tapped != null, "0.3 s on screen isn't seen")
        talk.leftTapped(shownFor = 3_000)
        assertNull(talk.tapped)
        talk.opened("نان بکڕە", now)
        talk.deleteAll()
        assertNull(talk.tapped)
    }

    private fun reminder(title: String, minutes: Long, frequency: Frequency, end: Long? = null) =
        Reminder(title = title, at = now.plusMinutes(minutes).toInstant().toEpochMilli(), frequency = frequency, end = end?.let { now.plusMinutes(it).toInstant().toEpochMilli() })

    @Test
    fun `Home shows the reminder that is really next`() {
        assertNull(talk.nextOne())
        store.save(reminder("rang", -2, Frequency.DAILY))
        store.save(reminder("over", -14_390, Frequency.DAILY, end = -4_320))
        store.save(reminder("missed", -120, Frequency.ONCE))
        store.save(reminder("soon", 60, Frequency.DAILY))
        assertEquals("soon، سەعات ١١ی بەیانی", talk.nextOne())
        now = now.plusMinutes(61)
        assertEquals("rang، سبەی سەعات ٩:٥٨ی بەیانی", talk.nextOne())
        store.items.removeAll { it.title == "rang" || it.title == "soon" }
        assertNull(talk.nextOne())
    }

    @Test
    fun `a new time zone keeps the clock time`() {
        val eight = ZonedDateTime.of(2026, 12, 15, 8, 0, 0, 0, zone)
        val saved = Reminder(title = "دەرمان", at = eight.toInstant().toEpochMilli(), frequency = Frequency.DAILY, zone = zone.id)
        val berlin = ZoneId.of("Europe/Berlin")
        val moved = saved.kept(berlin)
        val next = moved.next(now.withZoneSameInstant(berlin))!!
        assertEquals(8, next.hour)
        assertEquals(berlin.id, moved.zone)
        assertEquals(saved, saved.kept(zone))
    }

    @Test
    fun `one saved before zones were kept is stamped, not moved`() {
        val old = Reminder(title = "دەرمان", at = now.plusHours(1).toInstant().toEpochMilli(), frequency = Frequency.ONCE)
        assertEquals(old.copy(zone = zone.id), old.kept(zone))
    }

    @Test
    fun `a one-off that came due while the phone was off is missed, not lost`() {
        val once = Reminder(title = "دەرمان", at = now.minusHours(1).toInstant().toEpochMilli(), frequency = Frequency.ONCE)
        assertTrue(once.missed(now))
        assertFalse(once.copy(at = now.plusHours(1).toInstant().toEpochMilli()).missed(now))
        assertFalse(once.copy(frequency = Frequency.DAILY).missed(now))
    }
}
