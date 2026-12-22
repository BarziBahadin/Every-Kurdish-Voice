package org.everykurdishvoice.core.calling

import org.everykurdishvoice.core.PrivateFile
import java.io.File

/** The family book's file. Port of the file half of iOS `Calling`: a book that can't be read yet is never overwritten. */
class FamilyFile(file: File) {
    private val file = PrivateFile(file)
    private var loaded: FamilyBook? = null

    /** Empty while the file can't be read yet; every use tries again. Change it with [save]. */
    val book: FamilyBook
        @Synchronized get() {
            if (loaded == null) loaded = when (val saved = file.read(FamilyBook.serializer())) {
                is PrivateFile.Content.Value -> saved.value
                PrivateFile.Content.None -> FamilyBook()
                PrivateFile.Content.NotYet -> null
            }
            return loaded ?: FamilyBook()
        }

    /** False, with the old book kept, when it can't be saved. */
    @Synchronized
    fun save(new: FamilyBook): Boolean {
        book // a book that can't be read yet must not be overwritten
        if (loaded == null || !file.write(FamilyBook.serializer(), new)) return false
        loaded = new
        return true
    }

    /** The damaged family file that was kept aside: the setup screen tells the family. */
    val hasDamagedBook get() = file.damagedCopies.isNotEmpty()

    fun deleteDamagedBook() = file.deleteDamagedCopies()

    /** Family, emergency contact, profile and damaged copies. False when a file is still there. */
    @Synchronized
    fun deleteAll(): Boolean {
        loaded = FamilyBook()
        return file.delete()
    }
}
