package org.everykurdishvoice.core.commands

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import org.everykurdishvoice.core.answers.QuickAnswer
import org.junit.jupiter.api.Assumptions.assumeTrue
import java.io.File
import java.security.MessageDigest
import java.time.ZonedDateTime
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** Every title, example and other wording in every dialect, also misheard, negated and ordinary sentences: the same command as on iOS. */
class IosCommandParityTest {
    @Serializable private data class Match(val name: String, val rest: String, val score: Double)
    @Serializable private data class Result(val text: String, val kind: String, val matches: List<Match>, val first: Boolean, val beside: Boolean, val asked: Boolean)
    @Serializable private data class Export(val sources: Map<String, String>, val leftOut: List<String>, val results: List<Result>)

    private val ios = Json.decodeFromString(Export.serializer(), checkNotNull(javaClass.getResourceAsStream("/voice-commands-ios.json")).bufferedReader().readText())
    private val answers = QuickAnswer(battery = { 50 })
    private val now = ZonedDateTime.now()
    private val matcher = CommandMatcher(CommandCatalog.all)

    private fun same(what: String, differs: (Result) -> String?) {
        val wrong = ios.results.mapNotNull { r -> differs(r)?.let { "«${r.text}»: $it" } }
        assertTrue(ios.results.size > 4_000, "too few sentences")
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
        fun first(waiting: Boolean, beside: Boolean) = commandsFirst(r.text, found, waiting, otherQuestion = beside, now = now) { answers.peek(it, now) != null }
        val here = listOf(first(false, false), first(false, true), first(true, false))
        if (here == listOf(r.first, r.beside, r.asked)) null else "$here, iOS ${listOf(r.first, r.beside, r.asked)}"
    }

    @Test fun `what Android can't do is not offered`() {
        assertEquals(listOf("openWeather"), ios.leftOut)
        assertTrue(CommandId.entries.none { it.key in ios.leftOut })
    }

    @Test fun `the iOS commands have not changed since the export`() {
        val folder = File("../../ios/EveryKurdishVoice")
        assumeTrue(File(folder, "VoiceCommand.swift").let { it.isFile && "sendHowAreYou" in it.readText() }, "the iPhone's new commands are not in this branch")
        for ((name, hash) in ios.sources) {
            val here = MessageDigest.getInstance("SHA-256").digest(File(folder, name).readBytes()).joinToString("") { "%02x".format(it) }
            assertEquals(hash, here, "$name changed on iOS: bring the change to Android, then run android/tools/command-export/export.sh")
        }
    }
}
