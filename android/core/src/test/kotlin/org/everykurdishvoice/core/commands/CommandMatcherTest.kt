package org.everykurdishvoice.core.commands

import org.everykurdishvoice.core.commands.CommandId.*
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Copied from .scratch/voice-commands/matcher/main.swift (without its speed bench). */
class CommandMatcherTest {
    private val open = listOf("بکەرەوە", "ڤەکە", "veke")
    private fun spec(id: CommandId?, vararg slots: List<String>, title: String = "", rest: Boolean = false, careful: Boolean = false, canonical: String? = null) =
        CommandSpec(id, title, slots.toList(), rest, careful, canonical)
    private fun matcher(vararg specs: CommandSpec) = CommandMatcher(specs.toList())
    private fun l(vararg words: String) = words.toList()

    private val basic = matcher(
        spec(OpenWhatsApp, l("واتساپ", "whatsapp"), open), spec(OpenCamera, l("کامێرا", "kamera"), open),
        spec(OpenViber, l("ڤایبەر", "viber"), open), spec(OpenFacebook, l("فەیسبووک", "facebook"), open),
        spec(Sunrise, l("کەی", "kengî"), l("خۆر هەڵدێت", "roj hiltê")), spec(Sunset, l("کەی", "kengî"), l("خۆر ئاوا دەبێت", "roj diçe ava")),
        spec(WriteNote, l("تێبینی", "nîşe"), l("بنووسە", "binivîse"), rest = true),
        spec(ClearList, l("لیست", "lîste"), l("بسڕەوە", "jê bibe"), careful = true),
        spec(ShowList, l("لیست", "lîste"), l("پیشان بدە", "nîşan bide")), spec(Month, l("چ مانگێکە", "kîjan meh e")),
    )
    private fun ran(text: String, m: CommandMatcher = basic) = (m.match(text) as? CommandResult.Run)?.match
    private fun offered(text: String, m: CommandMatcher = basic) = (m.match(text) as? CommandResult.Choose)?.matches.orEmpty()
    private fun nothing(text: String, m: CommandMatcher = basic) = assertEquals(CommandResult.None, m.match(text), text)

    @Test fun `wrong letters, any order, split and joined words, endings`() {
        for ((text, id) in listOf(
            "واتساپ بکەرەوە" to OpenWhatsApp, "Kamera veke" to OpenCamera, "واتساپ بكەرەوە!" to OpenWhatsApp, "KAMERA, VEKE." to OpenCamera,
            "واتساب بکەرەوە" to OpenWhatsApp, "کامیرا بکەروە" to OpenCamera, "ڤایبەر بکەڕەوە" to OpenViber, "camera veke" to OpenCamera,
            "nişe binîvise şîr bikire" to WriteNote, "veke kamera" to OpenCamera, "بکەرەوە کامێرا" to OpenCamera, "وات ساپ بکەرەوە" to OpenWhatsApp,
            "فەیس بووک بکە رەوە" to OpenFacebook, "کامێرابکەرەوە" to OpenCamera, "چ مانگێ کە" to Month, "کامێراکە بکەرەوە" to OpenCamera,
            "لیستەکەم پیشان بدە" to ShowList, "lîsteya min nîşan bide" to ShowList, "کەی خۆر هەڵدێت؟" to Sunrise, "کەی خۆر ئاوا دەبێت؟" to Sunset,
            "roj diçe ava kengî" to Sunset,
        )) assertEquals(id, ran(text)?.spec?.id, text)
    }

    @Test fun `the free words come back as said`() {
        assertEquals("سبەی دکتۆرم هەیە", ran("تێبینییەک بنووسە سبەی دکتۆرم هەیە")?.rest)
        assertEquals("سبەی سەعات 7:30 دکتۆر", ran("سبەی سەعات 7:30 دکتۆر تێبینی بنووسە")?.rest)
        assertEquals("Şîr û Nan bikire", ran("Nîşe binivîse Şîr û Nan bikire")?.rest)
        assertEquals("", ran("کامێراکەم بکەرەوە")?.rest)
        val long = List(12) { "ئەمڕۆ چووم بۆ بازاڕ و نانم کڕی" }.joinToString(" ")
        assertEquals(long, ran("تێبینی بنووسە $long")?.rest)
        nothing("$long کامێرا بکەرەوە")
    }

    @Test fun `ordinary sentences run nothing`() {
        for (text in listOf(
            "بکەرەوە", "کامێرا", "لیست", "ئەمڕۆ هەوا زۆر خۆشە و دەچینە بازاڕ", "دوێنێ لەگەڵ براکەم کامێرایەکی نوێم کڕی و ماڵەوە دەرگاکەم بکەرەوە گوت",
            "ez îro çûm bazarê û min nan û penîr kirî", "مانگی داهاتوو دەچین بۆ هەولێر", "", "؟!",
            "مامۆستا گوتی تێبینی لەسەر دەفتەرەکە بنووسە و بیهێنەوە بۆ قوتابخانە", "تابینی ئەمڕۆ چووم بۆ بازاڕ و نانم کڕی بنوێنە",
        )) nothing(text)
        assertNull(ran("تابلۆی بنوێنە سبەی دکتۆرم هەیە"))
    }

    @Test fun `not sure offers at most three, best first`() {
        offered("ایبەر بکەرەوە").let { assertTrue(it.isEmpty() || it[0].spec.id == OpenViber) }
        val twins = CommandMatcher(listOf("شیرین", "شیرێن", "شیلین", "شیڕین").map { spec(null, listOf(it), open, canonical = it) })
        val offered = offered("شیرین بکەرەوە", twins)
        assertEquals(3, offered.size)
        assertEquals("شیرین", offered[0].spec.canonical)
    }

    @Test fun `the command that explains more of the sentence wins`() {
        assertEquals(Month, ran("چ مانگێکە", matcher(spec(Month, l("چ مانگێکە")), spec(Month, l("مانگێکە"), l("چ"))))?.spec?.id)
        val nested = matcher(spec(DialPad, l("ژمارە"), l("پیشان بدە")), spec(EmergencyNumbers, l("ژمارە"), l("فریاکەوتن"), l("پیشان بدە")))
        assertEquals(EmergencyNumbers, ran("ژمارەکانی فریاکەوتن پیشان بدە", nested)?.spec?.id)
        assertEquals(DialPad, ran("ژمارەکان پیشان بدە", nested)?.spec?.id)
        val places = matcher(spec(GoTo, l("من ببە", "بمگەیەنە"), rest = true), spec(GoHome, l("ماڵەوە"), l("من ببە", "بمگەیەنە")))
        assertEquals(GoHome, ran("ماڵەشوە بمگەیەنە", places)?.spec?.id)
        assertEquals("هەولێر", ran("هەولێر بمگەیەنە", places)?.rest)
        val day = matcher(spec(Today, l("ئەمڕۆ"), l("چیم هەیە", "چی هەیە")))
        assertNull(ran("ئەمڕۆ چەندە؟", day))
        assertNotNull(ran("ئەمڕۆ چیم هەیە؟", day))
    }

    @Test fun `messages - fine or not well asks, and a long rest is not a name`() {
        val health = matcher(spec(SendFine, l("بڵێ"), l("چاکم"), rest = true, careful = true), spec(SendUnwell, l("بڵێ"), l("چاک نیم"), rest = true, careful = true))
        assertEquals(2, offered("بڵێ چاک یم", health).size)
        assertEquals(SendUnwell, ran("بڵێ چاک نیم", health)?.spec?.id)
        val location = matcher(spec(SendLocation, l("شوێنەکەم", "جێگاکەم"), l("بنێرە", "کیانە"), rest = true, careful = true))
        assertEquals("بۆ کوڕە گەورەکەم لە واتساپ", ran("شوێنەکەم بۆ کوڕە گەورەکەم لە واتساپ بنێرە", location)?.rest)
        nothing("شوێنەکەم بۆ هەموو هاوڕێ و خزمەکانی ئێمە لە هەولێر بنێرە", location)
    }

    private val verbs = matcher(
        spec(TookMedicine, l("دەرمان", "min dermanê xwe"), l("خوارد", "خواردم", "xwar"), careful = true),
        spec(DrankWater, l("ئاو", "av"), l("خواردەوە", "خواردمەوە", "vexwar")), spec(OpenCamera, l("کامێرا", "kamera"), open),
        spec(SendArrived, l("بڵێ", "bêje"), l("گەیشتم", "gihîştim", "ez gihîştim"), rest = true, careful = true),
        spec(WakeMe, l("هەڵمبستێنە", "min şiyar bike"), rest = true), spec(ShowNotes, l("ناوەکان", "navnîşan"), l("پیشان بدە", "nîşan bide")),
        spec(NearMosque, l("نزیکترین", "nêzîktirîn"), l("مزگەوت", "mizgeft")), spec(NearHospital, l("نزیکترین", "nêzîktirîn"), l("نەخۆشخانە", "nexweşxane")),
    )

    @Test fun `a negated verb never runs the command`() {
        for (text in listOf(
            "min dermanê xwe nexwar", "دەرمانم نەخوارد", "دەرمانەکەم نەمخوارد", "ئاوم نەخواردەوە", "ئاوم نەمخواردەوە", "min av venexwar", "min av nevexwar",
            "کامێرا مەکەرەوە", "کامێرا مەیکەرەوە", "کامێرا نەکەرەوە", "kamera veneke", "کامێرا ڤەنەکە", "بڵێ نەگەیشتم", "bêje ez negihîştim",
            "سەعات ٧ هەڵمەستێنە", "هەڵممەستێنە", "min şiyar neke", "saet 7 min şiyar meke",
            "دەرمانم نەرخوارد", "دەرمانمنەخوارد", "ئاوم نەخوادەوە", "ناوەکان پیشان مەدە", "navnîşan nîşan nede",
            "دەرمانم نە خوارد", "ئاوم نە خواردەوە", "bêje ez ne gihîştim", "min av ne vexwar", "کامێرا مە کەرەوە", "بڵێ نە گەیشتم", "min şiyar ne bike", "ناوەکان پیشان مە دە",
        )) nothing(text, verbs)
    }

    @Test fun `words that only look negated still run`() {
        for ((text, id) in listOf(
            "min dermanê xwe xwar" to TookMedicine, "ئاوم خواردەوە" to DrankWater, "min av vexwar" to DrankWater, "kamera veke" to OpenCamera,
            "bêje ez gihîştim" to SendArrived, "هەڵمبستێنە" to WakeMe, "ناوەکان پیشان بدە" to ShowNotes, "navnîşan nîşan bide" to ShowNotes,
            "نزیکترین مزگەوت" to NearMosque, "نزیکترین مەزگەوت" to NearMosque, "نزیکترین نەخۆشخانە" to NearHospital, "نزیکترین نەخشخانە" to NearHospital,
            "nêzîktirîn nexweşxane" to NearHospital, "nêzîktirîn nexweşxana" to NearHospital, "نە کامێرا بکەرەوە" to OpenCamera, "هەڵمبستێ نە" to WakeMe,
        )) assertEquals(id, ran(text, verbs)?.spec?.id, text)
        val no = "نەخێر کامێراکە بکەرەوە، نا"
        assertTrue(ran(no, verbs)?.rest == "نەخێر نا" || offered(no, verbs).firstOrNull()?.spec?.id == OpenCamera)
        assertEquals("na", ran("na kamera veke", verbs)?.rest)
    }

    @Test fun `deleting needs a closer match than opening`() {
        fun pair(careful: Boolean) = matcher(spec(ClearList, l("لیست"), l("بسڕەوە"), careful = careful))
        assertNotNull(ran("لیست بسڕەوە", pair(true)))
        assertNotNull(ran("لست بصحەوە", pair(false)))
        assertNull(ran("لست بصحەوە", pair(true)))
        nothing("کامێرا", matcher())
    }
}
