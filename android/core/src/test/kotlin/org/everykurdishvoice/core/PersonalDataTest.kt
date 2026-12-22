package org.everykurdishvoice.core

import kotlinx.coroutines.runBlocking
import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallConversation
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.FamilyFile
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.commands.CommandId
import org.everykurdishvoice.core.commands.CommandMatch
import org.everykurdishvoice.core.commands.CommandResult
import org.everykurdishvoice.core.commands.CommandSpec
import org.everykurdishvoice.core.commands.CommandStore
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.history.HistoryLog
import org.everykurdishvoice.core.reminders.FileReminderStore
import org.everykurdishvoice.core.reminders.ReminderConversation
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir
import java.io.File
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** From .scratch/history/HistoryTests.swift: "Delete all my data", with every store full and damaged copies. */
class PersonalDataTest {
    @TempDir lateinit var dir: File

    private var alarms = 1
    private var alarmsStick = true
    private val phone = object : VoiceCommands.Device {
        override fun unlocked() = true
        override fun wouldAsk(permission: VoiceCommands.Permission) = false
        override suspend fun allowCamera() = false
        override suspend fun locate() = VoiceCommands.Located.Failed
        override suspend fun schedule(alarm: CommandStore.Alarm) = VoiceCommands.Scheduled.FAILED
        override fun cancelAlarm(id: String) = Unit
        override fun cancelAllAlarms(): Boolean { if (!alarmsStick) alarms = 0; return !alarmsStick }
        override fun isRinging(id: String) = false
        override suspend fun contacts() = null
        override fun battery() = null
        override fun offline() = true
        override fun freeSpace() = null
        override fun volume(): Int? = null
        override suspend fun open(what: VoiceCommands.Opening) = false
    }

    private fun left() = dir.walkTopDown().drop(1).map { it.relativeTo(dir).path }.sorted().toList()

    @Test
    fun `everything goes, models and settings stay`() = runBlocking<Unit> {
        val history = HistoryLog(File(dir, "history.json"))
        history.record("پەیوەندی بە دایکم بکە", HistoryAction.CALL)
        val family = FamilyFile(File(dir, "family.json"))
        assertTrue(family.save(FamilyBook(name = "گوڵاڵە", emergency = Person("ئارام", "0750111"))), "family saved")
        val note = CommandResult.Run(CommandMatch(CommandSpec(CommandId.WriteNote, "", emptyList()), "کلیل", 1.0))
        val commands = VoiceCommands({ note }, File(dir, "commands.json"), phone)
        val reminders = ReminderConversation(FileReminderStore(File(dir, "reminders.json")))
        reminders.receive("بیرم بخەرەوە ڕۆژانە سەعات ٩ی بەیانی حەب بخۆم"); reminders.receive("بەڵێ")
        val router = Router(CallConversation(book = family.book, contacts = { emptyList() }), reminders, QuickAnswer(), commands)
        commands.receive("تێبینی", VoiceCommands.Context())
        for (name in listOf("history", "family", "commands", "reminders")) File(dir, "$name.json.damaged-1").writeText("x")
        File(dir, "streaming").mkdir(); File(dir, "streaming/tokens.txt").writeText("model")
        assertEquals(10, left().size, "everything is there first: ${left()}")
        router.answers.lastReply = "تێبینییەکانت: کلیل"

        assertTrue(!PersonalData.deleteAll(history, family, router) && alarms == 1, "an alarm that stays is reported")
        assertEquals(listOf("streaming", "streaming/tokens.txt"), left(), "the rest is deleted all the same")
        alarmsStick = false
        assertTrue(PersonalData.deleteAll(history, family, router) && alarms == 0, "trying again finishes it")
        assertTrue(
            history.entries.isEmpty() && family.book == FamilyBook() && router.calls.book == FamilyBook() &&
                router.answers.lastReply == null && commands.message.isEmpty() && reminders.items().isEmpty(),
            "nothing stays in mind",
        )
        assertTrue(PersonalData.deleteAll(history, family, router), "with nothing there it is no failure")
    }
}
