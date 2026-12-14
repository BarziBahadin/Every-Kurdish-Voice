package org.everykurdishvoice.core.history

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.io.File
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class HistoryLogTest {
    @TempDir lateinit var dir: File

    @Test
    fun `records newest first, skips blanks, keeps the limit, survives a restart`() {
        val file = File(dir, "history.json")
        val log = HistoryLog(file, limit = 2)
        log.record("  یەکەم  ", HistoryAction.NONE, 1)
        log.record("   ", HistoryAction.NONE, 2)
        log.record("دووەم", HistoryAction.CALL, 3)
        log.record("سێیەم", HistoryAction.ANSWER, 4)
        assertEquals(listOf("سێیەم", "دووەم"), log.entries.map { it.text })
        assertEquals(listOf("سێیەم", "دووەم"), HistoryLog(file).entries.map { it.text })
    }

    @Test
    fun `deletes one or all`() {
        val log = HistoryLog(File(dir, "h.json"))
        log.record("a"); log.record("b")
        log.delete(log.entries.first().id)
        assertEquals(listOf("a"), log.entries.map { it.text })
        log.deleteAll()
        assertTrue(log.entries.isEmpty())
    }

    @Test
    fun `a damaged file is kept aside, not overwritten`() {
        val file = File(dir, "history.json").apply { writeText("not json") }
        val log = HistoryLog(file)
        assertTrue(log.entries.isEmpty())
        assertTrue(dir.listFiles()!!.any { it.name.startsWith("history.json.damaged-") })
    }
}
