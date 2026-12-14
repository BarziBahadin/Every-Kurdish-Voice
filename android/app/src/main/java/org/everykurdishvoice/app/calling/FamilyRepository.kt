package org.everykurdishvoice.app.calling

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.everykurdishvoice.core.calling.FamilyBook
import org.everykurdishvoice.core.calling.Gender
import org.everykurdishvoice.core.calling.Person
import org.everykurdishvoice.core.calling.Role
import java.io.File

/** Who «کوڕەکەم», «دایکم» … mean, set once by a family member. One local file. */
class FamilyRepository(private val file: File) {
    private val _book = MutableStateFlow(if (file.exists()) FamilyBook.fromJson(file.readText()) else FamilyBook())
    val book: StateFlow<FamilyBook> = _book
    var onChange: (FamilyBook) -> Unit = {}

    fun link(person: Person, role: Role) = save(_book.value.link(person, role))
    fun unlink(person: Person, role: Role) = save(_book.value.unlink(person, role))
    fun setEmergency(person: Person?) = save(_book.value.copy(emergency = person))
    /** The user's own gender and name: on the phone only, in the same file. */
    fun setProfile(gender: Gender?, name: String?) = save(_book.value.copy(gender = gender, name = name?.trim()?.ifEmpty { null }))

    private fun save(book: FamilyBook) {
        file.writeText(book.toJson())
        _book.value = book
        onChange(book)
    }
}
