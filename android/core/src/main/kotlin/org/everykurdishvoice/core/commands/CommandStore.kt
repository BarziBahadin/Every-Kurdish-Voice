package org.everykurdishvoice.core.commands

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption.ATOMIC_MOVE
import java.nio.file.StandardCopyOption.REPLACE_EXISTING

/**
 * What the person asked to keep, in one small JSON file on this phone: not backed up, never sent. Port of iOS `CommandStore`.
 * Times are epoch milliseconds. A field added later needs a default, or older files would count as damaged.
 */
class CommandStore(private val file: File) {
    @Serializable data class Note(val text: String, val date: Long)
    /** [title] is shown when it rings, also after the phone was restarted. */
    @Serializable data class Alarm(val id: String, val end: Long, val title: String)
    @Serializable data class Records(
        val notes: List<Note> = emptyList(), val list: List<String> = emptyList(),
        val pressure: List<Note> = emptyList(), val sugar: List<Note> = emptyList(),
        val water: List<Long> = emptyList(), val medicine: List<Long> = emptyList(),
        val birthYear: Long? = null, val dinarsPer100Dollars: Long? = null, val home: Home? = null,
    )
    @Serializable data class Home(val latitude: Double, val longitude: Double)
    /** Apart from [Records], so "undo" never loses track of an alarm that will still ring. */
    @Serializable data class Timers(val timer: Alarm? = null, val wake: Alarm? = null, val stopwatch: Long? = null)
    @Serializable private data class Saved(val records: Records = Records(), val timers: Timers = Timers())

    sealed interface Change {
        data class Edit(val before: Records) : Change
        data object Timer : Change
        data object Wake : Change
    }

    private val json = Json { ignoreUnknownKeys = true }
    private var saved: Saved? = null
    /** The last change the person made, for "undo". Anything that changes something later replaces or forgets it. */
    var last: Change? = null; private set
    val records get() = saved?.records ?: Records()
    val timers get() = saved?.timers ?: Timers()

    /** False when there is a file that can't be read now: then nothing may overwrite it. */
    fun load(): Boolean {
        if (saved != null) return true
        saved = try {
            if (file.exists()) json.decodeFromString(Saved.serializer(), file.readText()) else Saved()
        } catch (e: IOException) {
            return false
        } catch (e: IllegalArgumentException) { // damaged, also SerializationException: keep it aside
            if (!file.renameTo(File("${file.path}.damaged-${System.currentTimeMillis() / 1000}"))) return false
            Saved()
        }
        return true
    }

    fun change(edit: (Records) -> Records): Boolean {
        val before = saved ?: return false
        if (!write(before.copy(records = edit(before.records)))) return false
        last = Change.Edit(before.records)
        return true
    }

    fun changeTimers(change: Change? = null, edit: (Timers) -> Timers): Boolean {
        val before = saved ?: return false
        if (!write(before.copy(timers = edit(before.timers)))) return false
        last = change
        return true
    }

    fun forgetChange() { last = null }

    /** Takes back the last change to the records; timers are stopped by [VoiceCommands], which can silence them. */
    fun undo(): Boolean {
        val change = last as? Change.Edit ?: return false
        if (!write((saved ?: return false).copy(records = change.before))) return false
        last = null
        return true
    }

    private fun write(next: Saved): Boolean = try {
        file.absoluteFile.parentFile?.mkdirs()
        val temp = File(file.path + ".tmp")
        temp.writeText(json.encodeToString(Saved.serializer(), next))
        Files.move(temp.toPath(), file.toPath(), ATOMIC_MOVE, REPLACE_EXISTING)
        saved = next
        true
    } catch (e: IOException) {
        false
    }
}
