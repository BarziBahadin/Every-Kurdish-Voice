package org.everykurdishvoice.core.calling

import kotlinx.coroutines.runBlocking
import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Issue 05 and review fixes 6–7 of `.scratch/calling/main.swift` (2026-12-22): Kurmanji calls, Hawar, two people with one name. */
class CallKurmanjiTest {
    private val son = Person("ئارام", "0750111")
    private val helper = Person("ڕێبین", "0750555")
    private val mother = Person("دایکم", "0750777")

    private inner class Phone(emergency: Boolean = true) {
        var unlocked = true
        var interface_ = false
        var people: List<Person>? = emptyList()
        val dialled = mutableListOf<String>()
        var said = ""
        val calls = CallConversation(
            book = FamilyBook().link(mother, Role.MOTHER).link(son, Role.SON).copy(emergency = if (emergency) helper else null),
            contacts = { people }, unlocked = { unlocked }, interfaceKurmanji = { interface_ },
        )

        fun say(text: String) = show(runBlocking { calls.receive(text) })
        fun show(reply: CallReply) {
            said = reply.message
            reply.dial?.let { dialled += it.number }
        }
        /** Letters of the saved names, which stay as the family wrote them. */
        val names get() = (calls.book.roles.values.flatten().map { it.name } + listOfNotNull(calls.book.emergency?.name)).joinToString("").toSet()
    }

    /** Kurmanji: Latin first letter and no Arabic letter that isn't in a saved name. */
    private fun latin(phone: Phone, label: String) = assertTrue(
        phone.said.isNotEmpty() && phone.said.first { it.isLetter() }.code < 0x0250 &&
            phone.said.none { it.code in 0x0621..0x06D5 && it !in phone.names },
        "Kurmanji $label: ${phone.said}",
    )

    @Test
    fun `asked in Latin letters, or with the Kurmanji interface, every call text is Kurmanji`() {
        for (interface_ in listOf(false, true)) {
            val phone = Phone().also { it.interface_ = interface_ }
            phone.say("telefonî dayika min bike"); latin(phone, "question")
            assertEquals(listOf("Erê", "Na"), phone.calls.yesNo, "Kurmanji buttons")
            phone.say(phone.calls.yesNo[1]); latin(phone, "no"); assertTrue(phone.dialled.isEmpty(), "«Na» calls no one")
            phone.say("alîkarî"); latin(phone, "Help")
            phone.say("Ez îro baş im"); assertTrue(phone.dialled.isEmpty(), "talk is no yes")
            latin(phone, "dropped question")
            phone.say("telefonî dayika min bike"); phone.say("Erê"); latin(phone, "calling"); assertEquals(listOf("0750777"), phone.dialled, "«Erê» calls")
            phone.unlocked = false; phone.say("telefonî dayika min bike"); latin(phone, "locked"); phone.unlocked = true
            phone.say("telefonî 0750 123 45 67 bike"); latin(phone, "number")
        }
    }

    @Test
    fun `taps have no words, so the interface decides`() {
        val phone = Phone(emergency = false).also { it.interface_ = true }
        phone.show(phone.calls.tappedHelp()); latin(phone, "Help button"); assertTrue("112" in phone.said, "112 in Latin digits: ${phone.said}")
        phone.show(phone.calls.confirm(son)); latin(phone, "photo")
        phone.interface_ = false
        phone.show(phone.calls.confirm(son))
        assertTrue(phone.said.startsWith("پەیوەندی") && phone.calls.yesNo == listOf("بەڵێ", "نەخێر"), "Sorani photo: ${phone.said}")
        phone.say("telefonî dayika min bike"); phone.show(phone.calls.tappedHelp())
        assertTrue(phone.said.startsWith("پەیوەندی"), "a tap after Kurmanji words follows the interface: ${phone.said}")
    }

    @Test
    fun `yes and no agree with what was asked when the answer is one Sorani word`() {
        val phone = Phone().also { it.interface_ = true }
        phone.say("یارمەتی"); latin(phone, "Kurmanji interface, Sorani words")
        phone.say("بەڵێ"); latin(phone, "Sorani yes")
    }

    @Test
    fun `every role has a Kurmanji title`() {
        for (role in Role.entries) {
            assertTrue(role.title(kurmanji = true).first().code < 0x0250, "role $role: ${role.title(kurmanji = true)}")
            assertEquals(role.title, role.title(kurmanji = false))
        }
    }

    @Test
    fun `Hawar is a person when the phone knows one, otherwise a cry for help`() {
        val hawar = Person("هاوار", "0750888")
        for (text in listOf("پەیوەندی بە هاوار بکە", "زەنگ بدە بە هاوار", "تەلەفۆن بۆ هاوار بکە", "telefonî Hawar bike", "پەیوەندی بە کاک هاوار بکە")) {
            var phone = Phone().also { it.people = listOf(Person("ئازاد", "0750999"), if ("Hawar" in text) Person("Hawar", "0750888") else hawar) }
            phone.say(text)
            assertTrue(phone.dialled.isEmpty() && phone.calls.pending?.phone == "0750888", "Hawar is a person: $text ${phone.said}")
            for (people in listOf(emptyList<Person>(), null)) {
                phone = Phone().also { it.people = people }
                phone.say(text)
                assertTrue(phone.dialled.isEmpty() && phone.calls.pending == helper, "no Hawar on the phone, so Help: $text ${phone.said}")
            }
        }
        for (text in listOf("هاوار", "هاوار بکە", "هاوار زەنگ لێبدە", "هاوار پەیوەندی بکە", "هاوار زەنگ بۆ دکتۆر بدە", "هاوار هاوار پەیوەندی بکە")) {
            val phone = Phone().also { it.people = listOf(hawar) }
            phone.say(text)
            assertEquals(helper, phone.calls.pending, "still a cry: $text ${phone.said}")
        }
    }

    @Test
    fun `two people with one name - the buttons show the numbers, and each calls its own person`() {
        val two = listOf(Person("ئازاد", "0750001"), Person("ئازاد", "0750002"))
        val phone = Phone().also { it.people = two }
        phone.say("پەیوەندی بە ئازاد بکە")
        assertEquals(listOf("ئازاد \u20660750001\u2069", "ئازاد \u20660750002\u2069"), phone.calls.choiceTitles)
        phone.show(phone.calls.pick(two[1])!!)
        assertEquals(two[1], phone.calls.pending, "the second Azad")
    }
}
