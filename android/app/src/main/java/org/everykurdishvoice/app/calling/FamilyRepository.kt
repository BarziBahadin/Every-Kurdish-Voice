package org.everykurdishvoice.app.calling

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.FamilyFile
import org.everykurdishvoice.core.calling.Gender
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import java.io.File

/** Who «کوڕەکەم», «دایکم» … mean, set once by a family member. One local file. Each change is false when it can't be saved. */
class FamilyRepository(file: File) {
    val store = FamilyFile(file)
    private val _book = MutableStateFlow(store.book)
    val book: StateFlow<FamilyBook> = _book
    /** A damaged family file was kept aside: the setup screen tells the family. */
    private val _damaged = MutableStateFlow(store.hasDamagedBook)
    val damaged: StateFlow<Boolean> = _damaged
    var onChange: (FamilyBook) -> Unit = {}

    fun link(person: Person, role: Role) = save(_book.value.link(person, role))
    fun unlink(person: Person, role: Role) = save(_book.value.unlink(person, role))
    fun removeFamily() = save(_book.value.removeFamily())
    fun setEmergency(person: Person?) = save(_book.value.copy(emergency = person))
    /** The user's own gender and name: on the phone only, in the same file. */
    fun setProfile(gender: Gender?, name: String?) = save(_book.value.copy(gender = gender, name = name?.trim()?.ifEmpty { null }))

    fun deleteDamagedBook() = store.deleteDamagedBook().also { _damaged.value = store.hasDamagedBook }

    /** After "Delete all my data". */
    fun refresh() {
        _book.value = store.book
        _damaged.value = store.hasDamagedBook
        onChange(_book.value)
    }

    private fun save(book: FamilyBook): Boolean {
        if (!store.save(book)) return false
        _book.value = book
        onChange(book)
        return true
    }
}
