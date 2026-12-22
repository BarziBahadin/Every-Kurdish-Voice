package org.everykurdishvoice.core.calling

import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.io.File
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** From .scratch/calling/main.swift: damaged, locked and full, the family list is never overwritten without a word. */
class FamilyFileTest {
    @TempDir lateinit var dir: File

    private val family = FamilyBook().link(Person("ئارام", "0750111"), Role.SON)
    private val her = FamilyBook(gender = Gender.FEMALE)
    private fun names() = dir.list()!!.sorted()

    @Test
    fun `locked, full, damaged and deleted`() {
        val bookFile = File(dir, "family.json")
        assertTrue(FamilyFile(bookFile).save(family), "saved")
        // Not unlocked since the phone started: the file is there but can't be read.
        bookFile.setReadable(false)
        val locked = FamilyFile(bookFile)
        assertTrue(locked.book == FamilyBook() && !locked.save(her) && !locked.hasDamagedBook, "unreadable is not damaged, and nothing is saved over it")
        bookFile.setReadable(true)
        assertEquals(family, locked.book, "after unlocking the family is back")
        // Full phone (here: a folder that can't be written).
        dir.setWritable(false)
        assertTrue(!locked.save(her) && locked.book == family, "a failed save is reported and the old family stays")
        assertTrue(!locked.deleteAll(), "a file that stays is reported")
        dir.setWritable(true)
        assertEquals(family, FamilyFile(bookFile).book, "on the phone too")

        bookFile.writeText("{\"roles\":[\"son\"")
        val damaged = FamilyFile(bookFile)
        assertTrue(damaged.book == FamilyBook() && damaged.hasDamagedBook, "a damaged file: empty, and the setup screen can say so")
        assertTrue(damaged.save(family) && FamilyFile(bookFile).book == family, "linked again")
        val aside = names().filter { "damaged" in it }
        assertTrue(aside.size == 1 && File(dir, aside[0]).readText() == "{\"roles\":[\"son\"", "the damaged copy is kept as it was")
        assertTrue(FamilyFile(bookFile).hasDamagedBook, "still told after a restart")
        assertTrue(damaged.deleteDamagedBook() && !damaged.hasDamagedBook && names() == listOf("family.json"), "until the family deletes the copy")

        File(dir, "family.json.damaged-1").writeText("x")
        val all = FamilyFile(bookFile)
        assertTrue(all.deleteAll() && names().isEmpty() && all.book == FamilyBook(), "delete all: file and damaged copy")
    }

    /** From .scratch/ui-polish/main.swift (owner, 2026-12-22): nobody chosen, nobody shown; removing the family keeps the rest. */
    @Test
    fun `remove all family members empties the family only, also after a restart`() {
        assertEquals(emptyList(), FamilyBook().callList())
        val son = Person("ئارام", "2")
        val full = FamilyBook(emergency = son, gender = Gender.FEMALE, name = "شیرین").link(son, Role.SON).link(Person("نەسرین", "1"), Role.MOTHER)
        val file = FamilyFile(File(dir, "family.json"))
        assertTrue(file.save(full) && file.save(full.removeFamily()))
        val again = FamilyFile(File(dir, "family.json")).book
        assertEquals(emptyList(), again.callList())
        assertEquals(FamilyBook(emergency = son, gender = Gender.FEMALE, name = "شیرین"), again)
    }
}
