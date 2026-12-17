package org.everykurdishvoice.core.commands

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.reminders.SpokenTime
import org.junit.jupiter.api.Assumptions.assumeTrue
import java.io.File
import java.security.MessageDigest
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** ~1,600 Kurdish sentences (titles, words-to-check.md, real, misheard, negated, ordinary) must do the same here as on iOS. */
class IosParityTest {
    @Serializable private data class Match(val name: String, val rest: String, val score: Double)
    @Serializable private data class Result(
        val text: String, val kind: String, val matches: List<Match>, val first: Boolean, val beside: Boolean,
        val repaired: String, val numbers: List<String>, val seconds: Double? = null,
    )
    @Serializable private data class Export(val sources: Map<String, String>, val results: List<Result>)

    private val ios = Json.decodeFromString(Export.serializer(), checkNotNull(javaClass.getResourceAsStream("/ios-results.json")).bufferedReader().readText())
    private val answers = QuickAnswer(battery = { 50 })
    private val now = ZonedDateTime.now()
    private val matcher = CommandMatcher(CommandCatalog.all)

    private fun same(what: String, differs: (Result) -> String?) {
        val wrong = ios.results.mapNotNull { r -> differs(r)?.let { "«${r.text}»: $it" } }
        assertTrue(ios.results.size > 1_500, "too few sentences")
        assertTrue(wrong.isEmpty(), "$what differs from iOS for ${wrong.size} of ${ios.results.size}:\n" + wrong.take(15).joinToString("\n"))
    }

    @Test fun `every sentence finds the same commands with the same free words and score`() = same("match") { r ->
        val (kind, found) = when (val result = matcher.match(r.text)) {
            is CommandResult.Run -> "run" to listOf(result.match)
            is CommandResult.Choose -> "choose" to result.matches
            CommandResult.None -> "none" to emptyList()
        }
        val here = found.map { Match(it.spec.id?.key ?: it.spec.canonical!!, it.rest, it.score) }
        val equal = kind == r.kind && here.size == r.matches.size && here.zip(r.matches).all { (a, b) -> a.name == b.name && a.rest == b.rest && abs(a.score - b.score) < 1e-9 }
        if (equal) null else "$kind $here, iOS ${r.kind} ${r.matches}"
    }

    @Test fun `every sentence goes to the same code`() = same("routing") { r ->
        val found = matcher.match(r.text)
        fun first(beside: Boolean) = commandsFirst(r.text, found, waiting = false, otherQuestion = beside, now = now) { answers.peek(it, now) != null }
        val here = first(false) to first(true)
        if (here == r.first to r.beside) null else "$here, iOS ${r.first to r.beside}"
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
