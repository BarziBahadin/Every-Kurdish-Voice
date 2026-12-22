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

    /** From .scratch/history/HistoryTests.swift. */
    @Test
    fun `a file that can't be read yet is not overwritten, and a full phone is told once`() {
        val file = File(dir, "history.json")
        val capped = HistoryLog(file, limit = 3)
        for (n in 1..5) capped.record("ژمارە $n")
        // Not unlocked since the phone started: the file is there but can't be read.
        file.setReadable(false)
        val locked = HistoryLog(file)
        locked.record("سەعات چەندە")
        assertTrue(locked.entries.map { it.text } == listOf("سەعات چەندە") && !locked.saveFailed, "locked: kept in mind, no complaint")
        file.setReadable(true)
        assertEquals(3, HistoryLog(file).entries.size, "locked: the file was not overwritten")
        locked.record("سوپاس")
        assertEquals(listOf("سوپاس", "سەعات چەندە", "ژمارە 5", "ژمارە 4", "ژمارە 3"), HistoryLog(file).entries.map { it.text }, "after unlocking everything is there")

        // Full phone (here: a folder that can't be written).
        dir.setWritable(false)
        locked.record("یەک"); val first = locked.takeFailure()
        locked.record("دوو"); val second = locked.takeFailure()
        assertTrue(locked.saveFailed && first && !second, "a failed save is told once")
        assertTrue(!locked.delete(locked.entries[0].id) && locked.entries.size == 7, "a failed delete puts the entry back")
        assertTrue(!locked.deleteAll() && locked.entries.size == 7, "and so does delete all")
        dir.setWritable(true)
        locked.record("سێ")
        assertTrue(!locked.saveFailed && HistoryLog(file).entries.size == 8, "space again: all of it is saved")
    }

    @Test
    fun `delete all takes the damaged copies too`() {
        val file = File(dir, "history.json").apply { writeText("not json") }
        val log = HistoryLog(file)
        log.record("سڵاو")
        File(dir, "history.json.tmp").writeText("half written") // left by a write the phone stopped
        assertTrue(log.deleteAll() && dir.listFiles()!!.isEmpty() && log.entries.isEmpty())
    }

    @Test
    fun `a correction replaces the misheard entry`() {
        val log = HistoryLog(File(dir, "c.json"))
        val misheard = log.record("misheard", HistoryAction.NONE, 1)
        log.record("a", HistoryAction.NONE, 2)
        log.record("fixed", HistoryAction.ANSWER, 3, replacing = misheard)
        assertEquals(listOf("fixed", "a"), log.entries.map { it.text })
        assertEquals(HistoryAction.ANSWER, log.entries.first().action)
    }
}
