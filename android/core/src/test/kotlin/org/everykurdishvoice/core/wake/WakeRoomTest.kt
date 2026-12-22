package org.everykurdishvoice.core.wake

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.wake.WakeGate.Request
import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/**
 * Port of the room half of `.scratch/wake-word/main.swift` (2026-12-22). A pretend room and speech model: every word is
 * 0.4 s of sound that carries the word's number, so the model writes a word only when all of it reached the same pass,
 * 0.5 s late, as the real one does. Android has one model stream per pass (no `FirstWordRace`), so it reports once.
 */
class WakeRoomTest {
    private class Room {
        val gate = WakeGate()
        var noise: Short = 0 // steady noise between and under the words
        var asked = false
        var voice = false // the app is speaking
        val requests = mutableListOf<Request>()
        var act: (Request) -> Unit = {}
        var passes = 0
        var longest = 0
        var time = 0.0
        var answeredAt = 0.0
        private val words = mutableListOf<String>()
        private var pass: MutableList<Int>? = null

        fun say(text: String) {
            for (word in text.split(" ").filter { it.isNotEmpty() }) {
                words += word
                repeat(4) { hear((3000 + words.size).toShort()) }
            }
        }

        fun wait(seconds: Double) = repeat(Math.round(seconds * 10).toInt()) { hear(noise) }

        private fun written(blocks: List<Int>): String {
            val count = blocks.filter { it > 3000 }.groupingBy { it }.eachCount()
            return count.filterValues { it == 4 }.keys.sorted().joinToString(" ") { words[it - 3001] }
        }

        private fun feed(blocks: List<ShortArray>) {
            if (blocks.isEmpty()) return
            val p = pass ?: mutableListOf<Int>().also { pass = it; passes++ }
            for (block in blocks) {
                p += block[0].toInt()
                gate.heard(written(p.dropLast(5)), block.size)
            }
            longest = maxOf(longest, p.size)
        }

        private fun hear(level: Short) {
            time += 0.1
            if (voice) { gate.deafen(); pass = null; return }
            val step = gate.push(ShortArray(1600) { level }, asked)
            feed(step.feed)
            val end = step.end ?: return
            val request = end.request(written(pass.orEmpty()), asked)
            pass = null
            if (request != null) {
                requests += request
                answeredAt = time
                gate.deafen()
                act(request)
            } else {
                feed(step.next)
            }
        }
    }

    private val mum = "پەیوەندی بە دایکم بکە"
    private fun talk(words: Int) = (0 until words).joinToString(" ") { listOf("ئەمڕۆ", "هەوا", "زۆر", "خۆشە", "و", "دەچین", "بۆ", "بازاڕ")[it % 8] }
    private fun command(text: String): Request = Request.Command(text)
    private fun answer(text: String): Request = Request.Answer(text)

    @Test
    fun `a quiet room answers only after 3 s of quiet`() {
        val room = Room()
        room.wait(2.0); room.say("برادەر $mum"); room.wait(2.9)
        assertTrue(room.requests.isEmpty())
        room.wait(10.0)
        assertEquals(listOf(command(mum)), room.requests)
    }

    @Test
    fun `steady noise ends a command when the words stand still`() {
        val room = Room().apply { noise = 800 }
        room.wait(30.0); room.say("برادەر $mum"); val said = room.time; room.wait(30.0)
        assertEquals(listOf(command(mum)), room.requests)
        assertTrue(room.answeredAt - said in 3.0..5.0, "answered after ${room.answeredAt - said} s")
        assertTrue(room.longest <= 210, "a pass lasted ${room.longest} blocks")
    }

    @Test
    fun `a TV that never stops`() {
        val room = Room().apply { noise = 800 }
        room.say(talk(60)); room.say("برادەر $mum"); val said = room.time; room.say(talk(100))
        val first = room.requests.firstOrNull() as? Request.Command
        assertTrue(first != null, "a TV drowns the wake word")
        assertTrue(room.requests.size == 1 && first.text.startsWith(mum) && room.answeredAt - said < 13, "${room.requests}, ${room.answeredAt - said} s")
    }

    @Test
    fun `2,5 s pauses of an older speaker`() {
        for (noise in listOf<Short>(0, 800)) {
            val room = Room().apply { this.noise = noise }
            room.wait(1.0); room.say("برادەر"); room.wait(2.5); room.say("پەیوەندی بە"); room.wait(2.5)
            room.say("دایکم بکە"); room.wait(8.0)
            assertEquals(listOf(command(mum)), room.requests, "noise $noise")
        }
    }

    @Test
    fun `a wake word anywhere around the 20 s cut is whole and answered once`() {
        for (lead in 40..56) for (part in 0 until 4) {
            val room = Room().apply { noise = 800 }
            room.wait(part / 10.0); room.say(talk(lead)); room.say("برادەر $mum"); room.wait(12.0)
            assertEquals(listOf(command(mum)), room.requests, "$lead words and 0.$part s in")
            assertTrue(room.passes > 1, "no cut in ${room.time} s")
        }
    }

    @Test
    fun `the 20 s limit doesn't cut a command that has begun`() {
        val room = Room()
        val long = "بیرم بخەرەوە " + talk(20)
        room.say(talk(42)); room.say("برادەر $long"); room.wait(8.0)
        assertEquals(listOf(command(long)), room.requests)
    }

    @Test
    fun `one answer for each wake word`() {
        val room = Room().apply { noise = 800 }
        repeat(2) { room.say("برادەر یارمەتی"); room.wait(8.0) }
        assertEquals(listOf(command("یارمەتی"), command("یارمەتی")), room.requests)
    }

    @Test
    fun `the name alone, a friend in a story, or a yes nobody asked for asks for nothing`() {
        val room = Room()
        for (text in listOf("برادەر", "برادەرەکەم دوێنێ هات", "بەڵێ", "نەخێر")) { room.say(text); room.wait(5.0) }
        assertTrue(room.requests.isEmpty(), "${room.requests}")
    }

    @Test
    fun `an open question takes a strict yes or no without the wake word`() {
        val cases = listOf(
            "بەڵێ" to answer("بەڵێ"), "نەخێر" to answer("نەخێر"), "نا" to answer("نا"), "ئەرێ" to answer("ئەرێ"),
            "erê" to answer("erê"), "نا سوپاس" to answer("نا سوپاس"), "بەڵێ پەیوەندی بکە" to answer("بەڵێ پەیوەندی بکە"),
            "برادەر بەڵێ" to command("بەڵێ"),
        )
        for ((text, want) in cases) for (noise in listOf<Short>(0, 800)) {
            val room = Room().apply { this.noise = noise; asked = true }
            room.wait(1.2); room.say(text); room.wait(6.0)
            assertEquals(listOf(want), room.requests, "«$text» with noise $noise")
        }
    }

    private val ordinary = listOf(
        "ئەمڕۆ هەوا زۆر خۆشە", "یارمەتی", "یارمەتیم بدە", "هاوار", "فریام کەون", "١١٢", "بەڵێ دەزانم", "بەڵێ وایە بەڵام نایەم", "ئەرێ بۆ",
        "ئەرێ تۆ لە کوێیت", "باشە بۆ", "باشە دواتر دێم", "باشە وەرە", "نا بابە ئەوە چییە", "نا ئەو کەسە نییە", "نەخێر ئێمە دوێنێ چووین",
        "ها", "هە هە هە", "ئا", "ئێ", "تەواو بوو", "وەرە بەسە", "پەیوەندی بە دایکم بکە", "چا بخۆوە", "کاتژمێر چەندە", "دایکم هات",
        "بەڵێ بەڵێ من لە ماڵم", "سوپاس", "ez baş im", "erê tu çawa yî",
        "باشە", "تەواو", "تەمام", "باشە بەڵێ", "baş", "temam", "ok", "okay", "yes", // "fine", "done": said to someone in the room all day
    )

    @Test
    fun `room speech never answers an open question`() {
        for (text in ordinary) for (noise in listOf<Short>(0, 800)) {
            val room = Room().apply { this.noise = noise; asked = true }
            room.wait(1.2); room.say(text); room.wait(6.0)
            assertTrue(room.requests.isEmpty(), "room speech «$text» answered: ${room.requests}")
        }
    }

    @Test
    fun `a long talk that ends in «بەڵێ» answers nothing, also when the cut leaves only that word`() {
        for (lead in 40..56) {
            val room = Room().apply { asked = true; noise = 800 }
            room.say(talk(lead) + " بەڵێ"); room.wait(8.0)
            assertTrue(room.requests.isEmpty(), "talk of $lead words and «بەڵێ»: ${room.requests}")
        }
    }

    @Test
    fun `«بەڵێ» said before the question isn't its answer`() {
        val room = Room()
        room.wait(1.0); room.say("بەڵێ"); room.wait(1.0); room.asked = true; room.wait(5.0)
        assertTrue(room.requests.isEmpty())
    }

    @Test
    fun `deaf to the app's own voice, then a yes counts`() {
        val room = Room().apply { asked = true }
        room.voice = true; room.say("پەیوەندی بە برادەر بکەم بڵێ بەڵێ"); room.voice = false
        room.wait(6.0)
        assertTrue(room.requests.isEmpty(), "own voice: ${room.requests}")
        room.say("بەڵێ"); room.wait(4.0)
        assertEquals(listOf(answer("بەڵێ")), room.requests)
    }

    @Test
    fun `the end of someone's sentence when the app stops speaking answers nothing`() {
        val room = Room().apply { asked = true; noise = 800 }
        room.voice = true; room.say(talk(5)); room.voice = false; room.say("ئەوە بەڵێ"); room.wait(6.0)
        assertTrue(room.requests.isEmpty(), "${room.requests}")
    }

    /** The whole way to a call. Nothing is dialled: numbers are only written down. */
    private class Phone {
        var now = 0L
        val links = mutableListOf<String>()
        val calls = CallConversation(
            book = FamilyBook(emergency = Person("ڕێبین", "0750111")), contacts = { emptyList() }, clock = { now },
        )
        val room = Room().also { room ->
            room.act = { request ->
                runBlocking { calls.receive(request.text) }.dial?.let { links += it.number }
                room.asked = calls.confirming
            }
        }
    }

    @Test
    fun `a drama that shouts for help neither asks nor calls`() {
        val phone = Phone(); val room = phone.room; room.noise = 800
        repeat(3) { room.say("یارمەتی یارمەتی"); room.wait(6.0) }
        assertTrue(!phone.calls.waiting && phone.links.isEmpty(), "a drama asks or calls")
        room.say("برادەر یارمەتی"); room.wait(6.0)
        assertTrue(phone.calls.confirming && phone.links.isEmpty(), "Help asks first")
        for (text in listOf("یارمەتی", "یارمەتی یارمەتی", "یارمەتیم بدە") + ordinary) { room.say(text); room.wait(6.0) }
        assertTrue(phone.calls.confirming && phone.links.isEmpty(), "a drama answers the Help question: ${phone.links}")
        room.say("برادەر یارمەتی"); room.wait(6.0)
        assertEquals(listOf("0750111"), phone.links, "«برادەر یارمەتی» again calls")
    }

    @Test
    fun `people on a loud TV talk on after «برادەر یارمەتی», their words answer nothing`() {
        val phone = Phone(); phone.room.noise = 800
        phone.room.say(talk(20) + " برادەر یارمەتی " + talk(120))
        assertTrue(phone.calls.confirming && phone.links.isEmpty(), "${phone.room.requests}")
    }

    @Test
    fun `Help, then a yes calls and a no doesn't`() {
        for ((text, want) in listOf("بەڵێ" to listOf("0750111"), "نەخێر" to emptyList())) {
            val phone = Phone()
            phone.room.say("برادەر یارمەتی"); phone.room.wait(5.0); phone.room.say(text); phone.room.wait(5.0)
            assertTrue(phone.links == want && !phone.calls.waiting, "Help, then «$text»: ${phone.links}")
        }
    }

    @Test
    fun `a question from a minute ago takes no answer from the room`() {
        val phone = Phone(); val room = phone.room
        room.say("برادەر یارمەتی"); room.wait(5.0)
        phone.now += 61_000
        phone.calls.expireIfDue() // the app's tick, once a second
        room.asked = phone.calls.confirming
        room.say("بەڵێ"); room.wait(5.0)
        assertTrue(room.requests.size == 1 && phone.links.isEmpty(), "late yes from the room")
    }
}
