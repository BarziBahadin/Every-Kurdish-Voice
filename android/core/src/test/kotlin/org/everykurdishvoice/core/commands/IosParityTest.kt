package org.everykurdishvoice.core.commands

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.reminders.ReminderParser
import org.everykurdishvoice.core.reminders.SpokenTime
import org.junit.jupiter.api.Assumptions.assumeTrue
import java.io.File
import java.security.MessageDigest
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** ~1,600 Kurdish sentences (titles, words-to-check.md, real, misheard, negated, ordinary) must do the same here as on iOS. The commands themselves: [IosCommandParityTest]. */
class IosParityTest {
    @Serializable private data class Request(
        val title: String, val date: Double? = null, val frequency: String, val end: Double? = null, val others: List<Double>, val known: Double? = null,
    )
    @Serializable private data class Match(val name: String, val rest: String, val score: Double)
    @Serializable private data class Result(
        val text: String, val kind: String, val matches: List<Match>, val first: Boolean, val beside: Boolean,
        val repaired: String, val numbers: List<String>, val seconds: Double? = null,
        val help: Boolean, val cry: Boolean, val asksForHelp: Boolean, val clearHelp: Boolean, val only112: Boolean, val answer: Boolean? = null, val roomAnswer: Boolean? = null,
        val callingFirst: Boolean, val call: Boolean, val knows: Boolean, val commandsAsked: Boolean, val reminder: Request? = null,
    )
    @Serializable private data class Export(val sources: Map<String, String>, val results: List<Result>)

    private val ios = Json.decodeFromString(Export.serializer(), checkNotNull(javaClass.getResourceAsStream("/ios-results.json")).bufferedReader().readText())
    private val answers = QuickAnswer(battery = { 50 })
    private val now = ZonedDateTime.now()

    private fun same(what: String, differs: (Result) -> String?) {
        val wrong = ios.results.mapNotNull { r -> differs(r)?.let { "«${r.text}»: $it" } }
        assertTrue(ios.results.size > 1_500, "too few sentences")
        assertTrue(wrong.isEmpty(), "$what differs from iOS for ${wrong.size} of ${ios.results.size}:\n" + wrong.take(15).joinToString("\n"))
    }

    @Test fun `help, yes, no and 112 are heard the same`() = same("calling") { r ->
        val here = listOf(CallMatcher.isHelp(r.text), CallMatcher.isCry(r.text), CallMatcher.asksForHelp(r.text), CallMatcher.isClearHelp(r.text), CallMatcher.isOnly112(r.text), CallMatcher.answer(r.text), CallMatcher.roomAnswer(r.text))
        val there = listOf(r.help, r.cry, r.asksForHelp, r.clearHelp, r.only112, r.answer, r.roomAnswer)
        if (here == there) null else "help, cry, asks, clear, 112, yes: $here, iOS $there"
    }

    @Test fun `help and calls reach calling the same`() = same("calling first") { r ->
        val here = callingFirst(r.text, callWaiting = false, now = now) { answers.peek(it, now) != null }
        if (here == r.callingFirst) null else "calling: $here, iOS ${r.callingFirst}"
    }

    @Test fun `calls and fixed answers are the same`() = same("call or answer") { r ->
        val here = CallMatcher.isCall(r.text) to (answers.peek(r.text, now) != null)
        if (here == r.call to r.knows) null else "call, answer: $here, iOS ${r.call to r.knows}"
    }

    @Test fun `reminders get the same date, repeat, title and other times`() = same("reminder") { r ->
        val monday = ZonedDateTime.of(2026, 12, 14, 10, 0, 0, 0, ZoneId.of("Asia/Baghdad"))
        fun seconds(at: Instant?) = at?.epochSecond?.toDouble()
        val here = ReminderParser.parse(SpokenTime.repair(r.text), monday)?.let {
            Request(it.title, seconds(it.date), it.frequency.name.lowercase(), seconds(it.end), it.others.map { o -> o.epochSecond.toDouble() }, seconds(it.known))
        }
        if (here == r.reminder) null else "$here, iOS ${r.reminder}"
    }

    @Test fun `reminder and timer sentences are repaired the same`() = same("repair") { r ->
        SpokenTime.repair(r.text).let { if (it == r.repaired) null else "«$it», iOS «${r.repaired}»" }
    }

    @Test fun `numbers and lengths of time are read the same`() = same("numbers") { r ->
        val here = KurdishNumbers.tokens(r.text) to KurdishNumbers.seconds(r.text)
        if (here == r.numbers to r.seconds) null else "$here, iOS ${r.numbers to r.seconds}"
    }

    @Test fun `the iOS code has not changed since the export`() {
        val ios = File("../../ios/EveryKurdishVoice")
        assumeTrue(ios.isDirectory, "no iOS code next to this project")
        for ((name, hash) in this.ios.sources) {
            val now = MessageDigest.getInstance("SHA-256").digest(File(ios, name).readBytes()).joinToString("") { "%02x".format(it) }
            assertEquals(hash, now, "$name changed on iOS: bring the change to Android, then run android/tools/ios-export/export.sh")
        }
    }
}
