package org.everykurdishvoice.core.calling

import kotlinx.coroutines.runBlocking
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.TestFactory
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Port of the iOS self-check `.scratch/calling/main.swift`: same sentences, same answers. */
class CallMatcherTest {
    private val book = listOf(
        Person("دایکم", "1"), Person("Baba", "2"), Person("کوڕەکەم ئارام", "3"),
        Person("کچەکەم", "4"), Person("خوشکم", "5"), Person("Bira Rêbîn", "6"),
        Person("ئازاد ئەحمەد", "7"), Person("ئازاد کەریم", "8"), Person("دراوسێ", "9"),
        Person("نەوەکەم", "10"), Person("کاکە شێرزاد", "11"), Person("دادە نەسرین", "12"),
        Person("Bapîr", "13"), Person("نەنە", "14"), Person("مامە ڕەشید", "15"),
        Person("خاڵۆ", "16"), Person("ژنەکەم", "17"),
    )

    @TestFactory
    fun `finds who the sentence asks for`() = listOf(
        "پەیوەندی بە دایکم بکە" to listOf("1"),
        "پەیوەندی بە دایکمەوە بکە" to listOf("1"),
        "برادەر تەلەفۆن بۆ دایکم بکە" to listOf("1"),
        "telefonî dayika min bike" to listOf("1"),
        "gazî diya min bike" to listOf("1"),
        "تەلەفۆن بۆ باوکم بکە" to listOf("2"),
        "zengî bavê min lêxe" to listOf("2"),
        "تەلەفۆنێ بۆ بابێ من بکە" to listOf("2"),
        "پەیوەندی بە کوڕەکەمەوە بکە" to listOf("3"),
        "telefonî kurê min bike" to listOf("3"),
        "پەیوەندی بە کچەکەم بکە" to listOf("4"),
        "telefonî keça min bike" to listOf("4"),
        "پەیوەندی بە خوشکەکەم بکە" to listOf("5"),
        "telefonî xwişka min bike" to listOf("5", "12"),
        "پەیوەندی بە براکەم بکە" to listOf("6", "11"),
        "telefonî birayê min bike" to listOf("6"),
        "پەیوەندی بە ئازاد ئەحمەد بکە" to listOf("7"),
        "پەیوەندی بە ئازاد بکە" to listOf("7", "8"),
        "پەیوەندی بە دراوسێکەم بکە" to listOf("9"),
        "پەیوەندی بە دراوسێ بکە" to listOf("9"),
        "پەیوەندی بە نەوەکەم بکە" to listOf("10"),
        "برادەر کاتژمێر چەندە" to emptyList(),
        "پەیوەندی بە برادەرەکەم بکە" to emptyList(),
        "پەیوەندی بە پوورم بکە" to emptyList(),
        "زەنگ لە کوڕەکەم بدە" to listOf("3"),
        "زەنگێک بۆ کچەکەم لێبدە" to listOf("4"),
        "بانگی دایکم بکە" to listOf("1"),
        "lêxe bavê min" to listOf("2"),
        "لە واتساپ پەیوەندی بە دایکمەوە بکە" to listOf("1"),
        "واتسئاپ بۆ کوڕەکەم بکە" to listOf("3"),
        "bi whatsappê telefonî keça min bike" to listOf("4"),
        "پەیوەندی بە کاکەم بکە" to listOf("11"),
        "پەیوەندی بە کاکە شێرزاد بکە" to listOf("11"),
        "پەیوەندی بە دادەم بکە" to listOf("12"),
        "پەیوەندی بە ئەحمەد بکە" to listOf("7"),
        "پەیوەندی بە شێرزاد بکە" to listOf("11"),
        "تەلەفۆن بۆ باپیرم بکە" to listOf("13"),
        "telefonî bapîrê min bike" to listOf("13"),
        "پەیوەندی بە نەنەم بکە" to listOf("14"),
        "پەیوەندی بە مامەم بکە" to listOf("15"),
        "telefonî apo bike" to listOf("15"),
        "پەیوەندی بە خاڵۆم بکە" to listOf("16"),
        "پەیوەندی بە ژنەکەم بکە" to listOf("17"),
        "telefonî jina min bike" to listOf("17"),
        "ڕەشید چۆنە" to emptyList(),
    ).map { (text, want) ->
        DynamicTest.dynamicTest(text) {
            val got = if (CallMatcher.isCall(text)) CallMatcher.find(text, book).map { it.phone } else emptyList()
            assertEquals(want, got)
        }
    }

    @TestFactory
    fun `reads phone numbers`() = listOf(
        "پەیوەندی بە ٠٧٥٠١٢٣٤٥٦٧ بکە" to "07501234567",
        "پەیوەندی بە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ بکە" to "07501234567",
        "پەیوەندی بە ۰۷۷۰۱۲۳۴۵۶۷ بکە" to "07701234567",
        "تەلەفۆن بۆ 0750 123 4567 بکە" to "07501234567",
        "پەیوەندی بە سفر حەوت پێنج سفر یەک دوو سێ چوار پێنج شەش حەوت بکە" to "07501234567",
        "telefonî sifir heft pênc sifir yek du sê çar pênc şeş heft bike" to "07501234567",
        "تەلەفۆنێ بۆ سفر حەفت پێنج سفر یەک دو سێ چار پێنج شەش حەفت بکە" to "07501234567",
        "پەیوەندی بە دایکم بکە" to null,
        "پەیوەندی بە سێ کەس بکە" to null,
    ).map { (text, want) -> DynamicTest.dynamicTest(text) { assertEquals(want, CallMatcher.number(text)) } }

    @Test
    fun `spots WhatsApp`() {
        assertTrue(CallMatcher.isWhatsApp("لە واتساپ پەیوەندی بە دایکمەوە بکە"))
        assertTrue(CallMatcher.isWhatsApp("bi whatsappê telefonî keça min bike"))
        assertFalse(CallMatcher.isWhatsApp("پەیوەندی بە دایکم بکە"))
    }

    @TestFactory
    fun `hears yes and no`() = listOf(
        "بەڵێ" to true, "بەڵی" to true, "ئا" to true, "ئەرێ" to true, "ها" to true, "باشە" to true, "ئا بەڵێ بیکە" to true,
        "erê" to true, "belê" to true, "ê" to true, "temam" to true, "بەڵێ، پەیوەندی بکە" to true,
        "نا" to false, "نەخێر" to false, "نە" to false, "مەکە" to false, "بەسە" to false, "na" to false, "nexêr" to false,
        "neke" to false, "betal" to false, "بیوەستێنە" to false, "بەڵێ نا" to false, "نا نا مەکە" to false,
        "" to null, "   " to null, "ئەم" to null, "کێ" to null, "ناو" to null,
    ).map { (text, want) -> DynamicTest.dynamicTest("«$text»") { assertEquals(want, CallMatcher.answer(text)) } }

    // Round 3: family roles linked at setup, and help.
    private val son = Person("ئارام", "0750111")
    private val daughter1 = Person("Lana", "0750222")
    private val daughter2 = Person("ژیلا", "0750333")
    private val neighbour = Person("کاک عومەر", "0750444")
    private val helper = Person("ڕێبین", "0750555")
    private val family = FamilyBook()
        .link(son, Role.SON).link(son, Role.SON)
        .link(daughter1, Role.DAUGHTER).link(daughter2, Role.DAUGHTER)
        .link(neighbour, Role.NEIGHBOUR)
        .copy(emergency = helper)

    @TestFactory
    fun `uses people linked at setup`() = listOf(
        "پەیوەندی بە کوڕەکەم بکە" to listOf(son),
        "telefonî kurê min bike" to listOf(son),
        "تەلەفۆنێ بۆ کورێ من بکە" to listOf(son),
        "پەیوەندی بە کچەکەم بکە" to listOf(daughter1, daughter2),
        "telefonî keça min bike" to listOf(daughter1, daughter2),
        "پەیوەندی بە دراوسێکەم بکە" to listOf(neighbour),
        "telefonî cîranê min bike" to listOf(neighbour),
        "تەلەفۆنێ بۆ جیرانێ من بکە" to listOf(neighbour),
    ).map { (text, want) -> DynamicTest.dynamicTest(text) { assertEquals(want, CallMatcher.find(text, book, family)) } }

    @Test
    fun `unlinking falls back to contact names`() {
        val copy = family.unlink(son, Role.SON)
        assertNull(copy.roles[Role.SON])
        assertEquals(listOf("3"), CallMatcher.find("پەیوەندی بە کوڕەکەم بکە", book, copy).map { it.phone })
    }

    @Test
    fun `family book survives save and load`() {
        assertEquals(family, FamilyBook.fromJson(family.toJson()))
    }

    @Test
    fun `hears a call for help`() {
        listOf("یارمەتی", "فریام کەون", "فریام بکەون", "برادەر یارمەتیم بدە", "alîkarî", "hawar, alîkariya min bikin",
            "hewar", "هاوار", "هاریکاریا من بکەن", "ئالیکاری").forEach { assertTrue(CallMatcher.isHelp(it), it) }
        listOf("پەیوەندی بە دایکم بکە", "telefonî dayika min bike", "کاتژمێر چەندە").forEach { assertFalse(CallMatcher.isHelp(it), it) }
        listOf("١١٢", "112", "یەک یەک دوو", "سەد و دوازدە", "sed û diwanzdeh", "yek yek du").forEach { assertTrue(CallMatcher.says112(it), it) }
    }

    private data class Flow(val emergency: Boolean, val turns: List<String>, val dialled: String?)

    @TestFactory
    fun `whole conversations dial the right number or nothing`() = listOf(
        Flow(true, listOf("فریام کەون", "بەڵێ"), "0750555"),
        Flow(true, listOf("alîkarî", "erê"), "0750555"),
        Flow(true, listOf("هاوار", "ئەرێ"), "0750555"),
        Flow(true, listOf("یارمەتی", "١١٢"), "112"),
        Flow(true, listOf("hawar", "112"), "112"),
        Flow(true, listOf("فریام کەون", "سەد و دوازدە"), "112"),
        Flow(false, listOf("یارمەتی", "بەڵێ"), "112"),
        Flow(false, listOf("hewar", "belê"), "112"),
        Flow(true, listOf("یارمەتی", "نا"), null),
        Flow(true, listOf("فریام کەون", ""), null),
        Flow(true, listOf("یارمەتی", "ئەم"), null),
        Flow(true, listOf("پەیوەندی بە ١١٢ بکە", "بەڵێ"), "112"),
        Flow(true, listOf("پەیوەندی بە کوڕەکەم بکە", "ئا"), "0750111"),
        Flow(true, listOf("یارمەتیم بدە پەیوەندی بە کوڕەکەم بکەم", "بەڵێ"), "0750111"),
        Flow(true, listOf("تەلەفۆنێ بۆ جیرانێ من بکە", "ئەرێ"), "0750444"),
        Flow(true, listOf("پەیوەندی بە ٠٧٥٠١١٢١٢٣٤ بکە", "بەڵێ"), "07501121234"), // 112 inside a number is not 112
        // Round 4 (iOS review fixes): "no" always wins over 112, and 112 must be the whole number.
        Flow(true, listOf("یارمەتی", "نەخێر، ١١٢ مەکە"), null),
        Flow(true, listOf("فریام کەون", "na, 112 neke"), null),
        Flow(true, listOf("یارمەتی", "سفر حەوت پێنج سفر یەک یەک دوو سێ چوار پێنج شەش"), null),
        Flow(true, listOf("یارمەتی", "١١٢"), "112"),
    ).map { flow ->
        DynamicTest.dynamicTest(flow.turns.joinToString(" → ")) {
            val calls = CallConversation(
                book = if (flow.emergency) family else family.copy(emergency = null),
                contacts = { book },
            )
            var dialled: Dial? = null
            runBlocking { flow.turns.forEach { turn -> calls.receive(turn).dial?.let { dialled = it } } }
            assertEquals(flow.dialled, dialled?.number)
        }
    }

    @Test
    fun `112 inside a longer number is not 112`() {
        assertFalse(CallMatcher.says112("07501121234"))
    }

    @Test
    fun `prayer time and reminders are not calls or emergencies`() {
        listOf(
            "بانگی ئێوارە", "کەی بانگ دەدەن", "بیرم بخەرەوە یارمەتی دایکم بدەم",
            "بیرم بخەرەوە سبەی تەلەفۆن بۆ دایکم بکەم", "bîne bîra min ku telefonî diya xwe bikim",
        ).forEach { text -> assertFalse(runBlocking { CallConversation(contacts = { book }).receive(text) }.handled, text) }
        listOf("بانگی دایکم بکە", "فریای دایکم کەون", "یارمەتی").forEach { text ->
            assertTrue(runBlocking { CallConversation(book = family, contacts = { book }).receive(text) }.handled, text)
        }
    }

    @Test
    fun `WhatsApp that will not open places no phone call`() {
        val calls = CallConversation(book = family, contacts = { book }, allowWhatsApp = { true })
        val dial = runBlocking { calls.receive("لە واتساپ پەیوەندی بە کوڕەکەم بکە"); calls.receive("بەڵێ") }.dial
        assertEquals(Dial("0750111", whatsApp = true), dial)
        assertTrue("واتساپ" in CallConversation.WHATSAPP_FAILED)
    }

    /** Port of the newer `.scratch/simple-ui/routing/main.swift` calling checks (iOS main 190279c). */
    @Test
    fun `WhatsApp is off until it is turned on in Settings`() {
        var allowed = false
        val calls = CallConversation(book = family, contacts = { book }, allowWhatsApp = { allowed })
        assertFalse("واتساپ" in runBlocking { calls.receive("لە واتساپ پەیوەندی بە کوڕەکەم بکە") }.message)
        allowed = true
        calls.clear()
        assertTrue("واتساپ" in runBlocking { calls.receive("لە واتساپ پەیوەندی بە کوڕەکەم بکە") }.message)
    }

    @Test
    fun `an answer that is not yes or no is passed on, and a new call replaces the question`() {
        val calls = CallConversation(book = family, contacts = { book })
        runBlocking {
            calls.receive("پەیوەندی بە کوڕەکەم بکە")
            val passedOn = calls.receive("سەعات چەندە؟")
            assertFalse(passedOn.handled)
            assertFalse(calls.waiting)
            assertNull(passedOn.dial)
            assertEquals("تێنەگەیشتم، پەیوەندی نەکرا.", passedOn.message)
            calls.receive("پەیوەندی بە کوڕەکەم بکە")
            val newCall = calls.receive("پەیوەندی بە ٠٧٥٠ ٢٢٢ ٣٣ ٤٤ بکە")
            assertTrue(newCall.handled && calls.confirming && "07502223344" in newCall.message, newCall.message)
        }
    }

    @Test
    fun `the Help tile asks before calling the emergency contact`() {
        val calls = CallConversation(book = family.copy(emergency = Person("ئارام", "0750999")), contacts = { book })
        val ask = calls.askForHelp()
        assertTrue(calls.confirming && "ئارام" in ask.message)
        assertEquals("0750999", runBlocking { calls.receive("بەڵێ") }.dial?.number)
    }

    @Test
    fun `another name is not a yes to Mum, but «بەڵێ پەیوەندی بکە» is`() {
        val calls = CallConversation(book = FamilyBook().link(Person("دایکم", "0750111"), Role.MOTHER), contacts = { emptyList() })
        runBlocking {
            calls.receive("پەیوەندی بە دایکم بکە")
            assertNull(calls.receive("پەیوەندی بە ئەحمەد بکە").dial)
            calls.receive("پەیوەندی بە دایکم بکە")
            assertEquals("0750111", calls.receive("بەڵێ پەیوەندی بکە").dial?.number)
        }
    }

    @Test
    fun `the family screen lists each linked person once, in family order`() {
        val mum = Person("دایکم", "0750111")
        val son = Person("ئارام", "0750222")
        val book = FamilyBook().link(son, Role.SON).link(mum, Role.MOTHER).link(mum, Role.NEIGHBOUR)
        assertEquals(listOf(mum, son), book.callList())
        assertEquals(emptyList(), FamilyBook().callList())
    }

    @Test
    fun `a reply after 60 seconds is a new request, so it never dials`() {
        var now = 0L
        val calls = CallConversation(book = family, contacts = { book }, clock = { now })
        runBlocking {
            calls.receive("پەیوەندی بە کوڕەکەم بکە")
            now = 61_000
            assertNull(calls.receive("بەڵێ").dial)
        }
    }

    @Test
    fun `without contacts permission it says how to allow it`() {
        val calls = CallConversation(contacts = { null })
        val reply = runBlocking { calls.receive("پەیوەندی بە ئازاد بکە") }
        assertTrue(reply.handled)
        assertEquals("ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان.", reply.message)
    }
}
