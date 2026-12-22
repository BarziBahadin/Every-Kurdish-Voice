package org.everykurdishvoice.core

import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption.ATOMIC_MOVE
import java.nio.file.StandardCopyOption.REPLACE_EXISTING

/**
 * One JSON file about the person: only on this phone, not backed up. Port of iOS `PrivateFile`.
 * A damaged file is kept beside it as "<name>.damaged-<time>", never overwritten.
 */
class PrivateFile(val file: File) {
    /** [NotYet]: the file is there but can't be read (or a damaged file that wouldn't move): nothing may overwrite it. */
    sealed interface Content<out T> {
        data class Value<T>(val value: T) : Content<T>
        data object None : Content<Nothing>
        data object NotYet : Content<Nothing>
    }

    fun <T> read(serializer: KSerializer<T>): Content<T> {
        if (!file.exists()) return Content.None
        val text = try { file.readText() } catch (e: IOException) { return Content.NotYet }
        return try {
            Content.Value(json.decodeFromString(serializer, text))
        } catch (e: IllegalArgumentException) { // damaged, also SerializationException: keep it aside
            if (file.renameTo(File("${file.path}.damaged-${System.currentTimeMillis() / 1000}"))) Content.None else Content.NotYet
        }
    }

    /** False when it isn't on the phone, for example because the phone is full. */
    fun <T> write(serializer: KSerializer<T>, value: T): Boolean {
        val temp = File(file.path + ".tmp")
        return try {
            file.absoluteFile.parentFile?.mkdirs()
            temp.writeText(json.encodeToString(serializer, value))
            Files.move(temp.toPath(), file.toPath(), ATOMIC_MOVE, REPLACE_EXISTING)
            true
        } catch (e: IOException) {
            temp.delete()
            false
        }
    }

    val damagedCopies: List<File>
        get() = file.absoluteFile.parentFile?.listFiles { f -> f.name.startsWith(file.name + ".damaged-") }.orEmpty().toList()

    /** False when a copy is still there. */
    fun deleteDamagedCopies(): Boolean {
        damagedCopies.forEach { it.delete() }
        return damagedCopies.isEmpty()
    }

    /** The file, a half-written copy and its damaged copies. False when something is still there. */
    fun delete(): Boolean {
        file.delete()
        File(file.path + ".tmp").delete()
        return deleteDamagedCopies() && !file.exists()
    }

    private companion object {
        val json = Json { ignoreUnknownKeys = true }
    }
}
