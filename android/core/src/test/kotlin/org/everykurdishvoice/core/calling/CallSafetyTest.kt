package org.everykurdishvoice.core.calling

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.calling.HelpSentences.askedBefore
import org.everykurdishvoice.core.calling.HelpSentences.danger
import org.everykurdishvoice.core.calling.HelpSentences.finished
import org.everykurdishvoice.core.calling.HelpSentences.newCries
import org.everykurdishvoice.core.calling.SafetySentences.cries
import org.everykurdishvoice.core.calling.SafetySentences.moreCries
import org.everykurdishvoice.core.calling.SafetySentences.moreTalk
import org.everykurdishvoice.core.calling.SafetySentences.noCalls
import org.everykurdishvoice.core.calling.SafetySentences.notYes
import org.everykurdishvoice.core.calling.SafetySentences.realCalls
import org.everykurdishvoice.core.calling.SafetySentences.talk
import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Round 5 of `.scratch/calling/main.swift` (2026-12-22): a cry for help always reaches the question; talk never says yes. */
class CallSafetyTest {
    private val son = Person("ئارام", "0750111")
    private val helper = Person("ڕێبین", "0750555")
    private val mother = Person("دایکم", "0750777")

    /** A pretend phone that can be locked. [dialled] holds every number handed to the phone app. */
    private inner class Phone(emergency: Boolean = true) {
        var unlocked = true
        var direct = true
        var now = 0L
        val dialled = mutableListOf<String>()
        var said = ""
        val calls = CallConversation(
            book = FamilyBook().link(mother, Role.MOTHER).link(son, Role.SON).copy(emergency = if (emergency) helper else null),
            contacts = { emptyList() }, clock = { now }, unlocked = { unlocked }, callsDirectly = { direct },
        )

        fun say(text: String): Boolean {
            val reply = runBlocking { calls.receive(text) }
            said = reply.message
            reply.dial?.let { dialled += it.number }
            return reply.handled
        }
    }

    @Test
    fun `cries for help are heard and talk is not`() {
        val missed = (cries + moreCries).filterNot(CallMatcher::isHelp)
        assertTrue(missed.isEmpty(), "should ask for help: $missed")
        val wrong = (talk + moreTalk).filter(CallMatcher::isHelp)
        assertTrue(wrong.isEmpty(), "should not be help: $wrong")
    }

    @Test
    fun `a call needs a real request`() {
        assertTrue(realCalls.filterNot { CallMatcher.isCall(it) }.isEmpty(), "a call: ${realCalls.filterNot { CallMatcher.isCall(it) }}")
        assertTrue(noCalls.filter { CallMatcher.isCall(it) }.isEmpty(), "not a call: ${noCalls.filter { CallMatcher.isCall(it) }}")
    }

    /** Found by the safety review of the new iOS Help rules (2026-12-22): they must keep asking. */
    @Test
    fun `cries the new iOS rules missed still ask`() {
        for (text in listOf("ez ê bimirim, alîkarî", "یارمەتیم بدە لە چێشتخانە", "یارمەتی دایکم جەڵتەی کرد")) {
            assertTrue(CallMatcher.isHelp(text) && CallMatcher.asksForHelp(text), "asks for help: $text")
        }
    }

    /** The iPhone (d2ea066) needs a request verb it knows for a name from Contacts. Its newer rule for names isn't in this code yet. */
    @Test
    fun `a person named in Contacts is called only with a verb the iPhone knows`() {
        val azad = Person("ئازاد", "0750333")
        val azadLatin = Person("Azad", "0750444")
        for ((text, who) in listOf("پەیوەندی بە ئازاد بکە" to azad, "telefonî Azad bike" to azadLatin, "پەیوەندی بگرە بە ئازادەوە" to null, "li Azad bigere" to null)) {
            val calls = CallConversation(book = FamilyBook(), contacts = { listOf(azad, azadLatin) }, clock = { 0L }, unlocked = { true }, callsDirectly = { true })
            val reply = runBlocking { calls.receive(text) }
            assertTrue(reply.handled == (who != null) && calls.pending == who && reply.dial == null, "asks to call ${who?.name}: $text ${reply.message}")
        }
        assertFalse(CallMatcher.isCall("li baxçe bigere"), "no one named")
    }

    /** iOS 42661c4: when in doubt, ask. Every cry the older rules asked about, and the new ones. */
    @Test
    fun `every cry that asked before still asks`() {
        val missed = (askedBefore + newCries).filterNot(CallMatcher::asksForHelp)
        assertTrue(missed.isEmpty(), "still asks (${missed.size}): $missed")
        assertTrue(finished.none(CallMatcher::isHelp), "finished, not rescued: ${finished.filter(CallMatcher::isHelp)}")
        for (text in askedBefore + newCries) {
            val phone = Phone()
            phone.say("پەیوەندی بە دایکم بکە"); phone.say(text)
            assertTrue(phone.dialled.isEmpty() && phone.calls.pending == helper, "Help question over call Mum: $text")
        }
    }

    /** With the Help question open, another cry never closes it, whether it is understood as one or only names the danger. */
    @Test
    fun `another cry keeps the help question open`() {
        for (text in askedBefore + newCries + danger) {
            val phone = Phone()
            phone.say("یارمەتی"); phone.say(text)
            assertTrue(phone.dialled == listOf("0750555") || phone.dialled.isEmpty() && phone.calls.pending == helper, "Help stays open: $text")
        }
        for (text in listOf("نەخێر", "نا", "na")) {
            val phone = Phone()
            phone.say("یارمەتی"); phone.say(text)
            assertTrue(phone.dialled.isEmpty() && !phone.calls.waiting, "no closes Help: $text")
        }
    }

    @Test
    fun `one strict yes`() {
        listOf(
            "بەڵێ", "بەلێ", "بەڵێ پەیوەندی بکە", "ئەرێ", "erê", "belê", "بەڵێ بەڵێ", "بەڵێ تکایە", "erê telefon bike", "erê lê bigere", "ئەرێ تەلەفۆنێ بکە",
            "بەڵێ زوو پەیوەندی بکە", "بەڵێ زەنگی بۆ لێبدە", "باشە بکە", "بەڵێ دایبنێ", "بەڵێ بیسڕەوە", "بەڵێ بینێرە", "erê baş e",
        ).forEach { assertEquals(true, CallMatcher.answer(it), "yes: $it") }
        notYes.forEach { assertTrue(CallMatcher.answer(it) != true, "not a yes: $it") }
        listOf("نا", "نەخێر", "na", "nexêr", "بەڵێ نا", "نەخێر پەیوەندی مەکە بە دایکمەوە ئێستا", "نامەوێت", "ne", "نە")
            .forEach { assertEquals(false, CallMatcher.answer(it), "no: $it") }
        // "I am not well" is no answer: in an emergency it must not be taken as "don't call".
        listOf("ne baş im", "ez ne baş im", "ئەز نە باشم", "باش نیم").forEach { assertNull(CallMatcher.answer(it), "neither: $it") }
    }

    @Test
    fun `help reaches the question over call Mum, and never calls Mum`() {
        for (text in cries + moreCries) {
            val phone = Phone()
            phone.say("پەیوەندی بە دایکم بکە"); phone.say(text)
            assertTrue(phone.dialled.isEmpty() && phone.calls.pending == helper, "Help question over call Mum: $text")
        }
    }

    @Test
    fun `talk during any call question places no call and drops the question`() {
        for (text in (talk + moreTalk + noCalls + notYes).filter { CallMatcher.answer(it) == null && !CallMatcher.isCall(it) }) {
            for (question in listOf("پەیوەندی بە دایکم بکە", "یارمەتی")) {
                val phone = Phone()
                phone.say(question)
                val handled = phone.say(text)
                if (question == "یارمەتی" && CallMatcher.isCry(text)) { // "yesterday I fell" may be a cry: the Help question stays, as on iOS
                    assertTrue(phone.dialled.isEmpty() && phone.calls.pending == helper, "still asks after «$question»: $text")
                    continue
                }
                assertTrue(phone.dialled.isEmpty() && !phone.calls.waiting && !handled, "talk is no yes after «$question»: $text")
            }
        }
    }

    @Test
    fun `112, a name with the yes, and help to call someone`() {
        val phone = Phone()
        phone.say("یارمەتی"); phone.say("یەک نان و یەک ماست و دوو شیر")
        assertTrue(phone.dialled.isEmpty(), "1 bread, 1 yoghurt, 2 milk")
        phone.say("یارمەتی"); phone.say("بەڵێ ١١٢")
        assertEquals(listOf("112"), phone.dialled)

        val mum = Phone()
        mum.say("پەیوەندی بە دایکم بکە"); mum.say("بەڵێ دایکم")
        assertEquals(listOf("0750777"), mum.dialled)

        val other = Phone()
        other.say("یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم"); assertEquals(son, other.calls.pending, "help me call my son")
        other.say("دایکم کەوتووە زەنگ بۆ ئیسعاف بدە"); assertEquals(helper, other.calls.pending, "Mum fell, ring the ambulance")
        other.say("هاوار دایکم هەناسە نادات زەنگ لێبدە"); assertEquals(helper, other.calls.pending, "Mum isn't breathing, ring")
    }

    @Test
    fun `help said again calls at once`() {
        for ((first, second) in listOf(
            "یارمەتی" to "یارمەتی", "فریام کەون" to "یارمەتیم بدە", "alîkarî" to "hawar", "هاوار" to "هاریکاریا من بکە", "کەوتووم" to "کەوتووم",
            "یارمەتی" to "بەڵێ یارمەتیم بدە", "ez ketim" to "alîkariya min bike", "یارمەتیم بدە" to "ئیسعاف",
        )) {
            val phone = Phone()
            phone.say(first); assertTrue(phone.dialled.isEmpty(), "first Help only asks: $first")
            phone.say(second); assertEquals(listOf("0750555"), phone.dialled, "second Help calls: $second")
        }
        val alone = Phone(emergency = false)
        alone.say("یارمەتی"); alone.say("یارمەتی")
        assertEquals(listOf("112"), alone.dialled, "no contact: the offered 112")
    }

    @Test
    fun `not a second help`() {
        val mum = Phone()
        mum.say("پەیوەندی بە دایکم بکە"); mum.say("یارمەتی"); assertTrue(mum.dialled.isEmpty(), "Help is no yes to Mum")
        mum.say("یارمەتی"); assertEquals(listOf("0750555"), mum.dialled, "then the second Help calls the helper")

        val button = Phone()
        button.calls.askForHelp(); button.calls.askForHelp()
        button.say("یارمەتی"); assertTrue(button.dialled.isEmpty() && button.calls.waiting, "one sentence after the button asks")

        for (text in listOf(
            "یارمەتیم مەدە", "یارمەتیم ناوێت", "نا یارمەتیم بدە", "alîkariya min neke", "هاریکاریا من نەکە", "هاوکاری خەڵک باشە", "دایکم وتی یارمەتیم بدە",
            "یارمەتی دایکم بدە", "هاوار بکە", "ez ketim malê", "یارمەتی دراوسێکان باش بوو ئەمڕۆ", "نەخێر", "پەیوەندی بە دایکم بکە",
        )) {
            val phone = Phone()
            phone.say("یارمەتی"); phone.say(text)
            assertTrue(phone.dialled.isEmpty(), "not a second Help: $text")
        }
    }

    @Test
    fun `after 60 seconds help asks anew and a late yes says no call was made`() {
        val phone = Phone()
        phone.say("یارمەتی"); phone.now += 61_000; phone.say("یارمەتی")
        assertTrue(phone.dialled.isEmpty() && phone.calls.waiting, "Help after the timeout asks anew")
        phone.now += 61_000; phone.say("بەڵێ")
        assertTrue(phone.dialled.isEmpty() && "نەکرا" in phone.said, "a late yes says no call was made")
    }

    @Test
    fun `a locked phone says so, keeps the question and calls after unlocking`() {
        for ((request, number) in listOf("یارمەتی" to "0750555", "پەیوەندی بە دایکم بکە" to "0750777")) {
            val phone = Phone().apply { unlocked = false }
            phone.say(request)
            assertTrue(phone.said.startsWith(UNLOCK) && "بکەم؟" in phone.said && phone.calls.waiting, "locked: $request")
            phone.say("بەڵێ")
            assertTrue(phone.dialled.isEmpty() && phone.said.startsWith(UNLOCK) && phone.calls.waiting, "yes while locked keeps the question")
            phone.unlocked = true; phone.say("بەڵێ")
            assertEquals(listOf(number), phone.dialled, "yes after unlocking calls")
        }
        val again = Phone().apply { unlocked = false }
        again.say("یارمەتی"); again.say("یارمەتی")
        assertTrue(again.dialled.isEmpty() && again.said.startsWith(UNLOCK), "second Help while locked")
        again.unlocked = true; again.say("یارمەتی")
        assertEquals(listOf("0750555"), again.dialled, "Help again after unlocking calls")

        val emergency = Phone().apply { unlocked = false }
        emergency.say("یارمەتی"); emergency.say("١١٢")
        assertTrue(emergency.dialled.isEmpty() && "١١٢" in emergency.said, "112 while locked waits")
        emergency.unlocked = true; emergency.say("بەڵێ")
        assertEquals(listOf("112"), emergency.dialled, "then yes calls 112")

        val late = Phone().apply { unlocked = false }
        late.say("یارمەتی"); late.now += 50_000; late.say("بەڵێ"); late.now += 20_000; late.unlocked = true; late.say("بەڵێ")
        assertTrue(late.dialled.isEmpty(), "locked question still ends after 60 seconds")

        val callAgain = Phone().apply { unlocked = false }
        assertNull(callAgain.calls.confirmed(son).dial)
        assertEquals(son, callAgain.calls.pending, "call again while locked asks after unlocking")
    }

    @Test
    fun `an unanswered question ends after 60 seconds`() {
        val phone = Phone()
        phone.say("یارمەتی")
        assertFalse(phone.calls.expireIfDue())
        phone.now += 61_000
        assertTrue(phone.calls.expireIfDue() && !phone.calls.waiting)
    }

    @Test
    fun `without the phone permission the reply says the number is ready, not calling`() {
        val phone = Phone().apply { direct = false }
        phone.say("یارمەتی"); phone.say("بەڵێ")
        assertEquals(listOf("0750555"), phone.dialled)
        assertEquals("ژمارەی ڕێبین ئامادەیە، دوگمەی پەیوەندی دابگرە.", phone.said)
    }

    @Test
    fun `a contact without a number is never shown as called`() {
        val phone = Phone()
        phone.calls.book = phone.calls.book.copy(emergency = Person("ناو", ""))
        phone.say("یارمەتی"); phone.say("بەڵێ")
        assertTrue(phone.dialled.isEmpty())
        assertEquals(CallConversation.NOT_MADE, phone.said)
    }

    @Test
    fun `a tap on a name is that person, not a cry`() {
        val phone = Phone()
        val hawar = Person("هاوار", "0750888")
        phone.calls.book = phone.calls.book.link(hawar, Role.SON)
        phone.say("پەیوەندی بە کوڕەکەم بکە")
        assertEquals(2, phone.calls.choices.size)
        phone.calls.pick(hawar)
        assertEquals(hawar, phone.calls.pending)
        assertFalse(phone.calls.waiting && phone.calls.pending == helper)
    }

    private companion object {
        const val UNLOCK = "سەرەتا مۆبایلەکە بکەرەوە"
    }
}
