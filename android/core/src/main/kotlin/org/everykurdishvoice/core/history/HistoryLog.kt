package org.everykurdishvoice.core.history

import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json
import java.io.File
import java.util.UUID

enum class HistoryAction { NONE, REMINDER, CALL, ANSWER }

@Serializable
data class HistoryEntry(
    val id: String = UUID.randomUUID().toString(),
    /** Epoch milliseconds. */
    val date: Long,
    val text: String,
    val action: HistoryAction,
)

/**
 * What people said, newest first, in one local JSON file. Port of iOS `History`.
 * Never sent anywhere; the Android app also excludes it from backup.
 */
class HistoryLog(private val file: File, private val limit: Int = 500) {
    private val json = Json { ignoreUnknownKeys = true }
    private val serializer = ListSerializer(HistoryEntry.serializer())

    var entries: List<HistoryEntry> = load(); private set

    @Synchronized
    fun record(text: String, action: HistoryAction = HistoryAction.NONE, date: Long = System.currentTimeMillis()) {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return
        entries = (listOf(HistoryEntry(date = date, text = trimmed, action = action)) + entries).take(limit)
        save()
    }

    @Synchronized
    fun delete(id: String) {
        entries = entries.filter { it.id != id }
        save()
    }

    @Synchronized
    fun deleteAll() {
        entries = emptyList()
        save()
    }

    private fun load(): List<HistoryEntry> {
        if (!file.exists()) return emptyList()
        return try {
            json.decodeFromString(serializer, file.readText())
        } catch (e: Exception) {
            // Keep the damaged file aside rather than overwrite it on the next save.
            file.renameTo(File(file.path + ".damaged-" + System.currentTimeMillis() / 1000))
            emptyList()
        }
    }

    private fun save() {
        file.parentFile?.mkdirs()
        val temp = File(file.path + ".tmp")
        temp.writeText(json.encodeToString(serializer, entries))
        if (!temp.renameTo(file)) { file.delete(); temp.renameTo(file) }
    }
}
