package org.everykurdishvoice.core.history

import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import org.everykurdishvoice.core.PrivateFile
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
class HistoryLog(file: File, private val limit: Int = 500) {
    private val file = PrivateFile(file)
    private val serializer = ListSerializer(HistoryEntry.serializer())

    var entries: List<HistoryEntry> = emptyList(); private set
    /** The last change is not on the phone: it is full. */
    var saveFailed = false; private set
    /** False while the file can't be read yet: what is said meanwhile waits in memory, and the file is not overwritten. */
    private var loaded = false
    private var untold = false

    init { load() }

    @Synchronized
    fun load() {
        if (loaded) return
        when (val saved = file.read(serializer)) {
            is PrivateFile.Content.Value -> entries = (entries + saved.value).take(limit)
            PrivateFile.Content.None -> Unit
            PrivateFile.Content.NotYet -> return
        }
        loaded = true
    }

    /** [replacing]: the misheard entry that this text corrects. Returns the new entry's id. */
    @Synchronized
    fun record(text: String, action: HistoryAction = HistoryAction.NONE, date: Long = System.currentTimeMillis(), replacing: String? = null): String? {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return null
        load()
        val entry = HistoryEntry(date = date, text = trimmed, action = action)
        entries = (listOf(entry) + entries.filter { it.id != replacing }).take(limit)
        save()
        return entry.id
    }

    /** False, with the entry kept, when the change can't be saved. */
    @Synchronized
    fun delete(id: String): Boolean {
        load()
        val before = entries
        entries = entries.filter { it.id != id }
        if (save()) return true
        entries = before
        return false
    }

    /** Damaged copies too: they hold the same words. */
    @Synchronized
    fun deleteAll(): Boolean {
        saveFailed = !file.delete()
        if (!saveFailed) {
            entries = emptyList()
            loaded = true
        }
        return !saveFailed
    }

    /** True once each time saving starts to fail, so the app says it once and not after every sentence. */
    @Synchronized
    fun takeFailure(): Boolean = untold.also { untold = false }

    private fun save(): Boolean {
        if (!loaded) return false
        val saved = file.write(serializer, entries)
        if (!saved && !saveFailed) untold = true
        saveFailed = !saved
        return saved
    }
}
