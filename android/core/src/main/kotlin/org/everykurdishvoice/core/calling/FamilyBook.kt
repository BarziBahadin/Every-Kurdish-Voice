package org.everykurdishvoice.core.calling

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class Person(val name: String, val phone: String)

/** «0750 123 4567» would read 4567 123 0750 inside right-to-left text. */
fun leftToRight(phone: String) = "\u2066$phone\u2069"

/** A family word, in the same order as [CallMatcher.relations]. */
enum class Role {
    MOTHER, FATHER, SON, DAUGHTER, SISTER, BROTHER, GRANDCHILD, NEIGHBOUR,
    GRANDFATHER, GRANDMOTHER, UNCLE, MATERNAL_UNCLE, AUNT, WIFE, HUSBAND;

    val forms: List<String> get() = CallMatcher.relations[ordinal]

    /** Sorani label for the setup screen. */
    val title: String get() = forms[0]

    /** The first Latin form is the Kurmanji word. */
    fun title(kurmanji: Boolean): String = if (!kurmanji) title else
        forms.firstOrNull { f -> f.firstOrNull(Char::isLetter)?.let { it.code < 0x0250 } == true }
            ?.split(" ")?.joinToString(" ") { w -> w.replaceFirstChar(Char::uppercaseChar) } ?: title

    companion object {
        /** A man has a wife, a woman a husband. No gender set: every role. */
        fun choices(gender: Gender?): List<Role> = entries.filter {
            it != when (gender) { Gender.MALE -> HUSBAND; Gender.FEMALE -> WIFE; null -> null }
        }
    }
}

/** The user's gender, set once at first launch or in Settings. Only changes relation words. */
@Serializable
enum class Gender { MALE, FEMALE }

/**
 * Who each family word means, linked once by a family member at setup, so "call my son" never guesses.
 * Kept on the phone only. Immutable: [link] and [unlink] return a new book.
 */
@Serializable
data class FamilyBook(
    val roles: Map<Role, List<Person>> = emptyMap(),
    /** Called after one «بەڵێ» when the user asks for help. */
    val emergency: Person? = null,
    /** The user's own profile, on the phone only, like the rest of the book. */
    val gender: Gender? = null,
    val name: String? = null,
) {
    /** Two sons are fine: both are linked, and the user is asked "کامیان؟". */
    fun link(person: Person, role: Role): FamilyBook {
        val linked = roles[role].orEmpty()
        return if (person in linked) this else copy(roles = roles + (role to linked + person))
    }

    /** Everyone linked, once each, in family order. Only people someone chose: the app never guesses from Contacts. */
    fun callList(): List<Person> = Role.entries.flatMap { roles[it].orEmpty() }.distinct()

    /** "Remove all family members": the emergency contact and the person's own profile stay. */
    fun removeFamily() = copy(roles = emptyMap())

    fun unlink(person: Person, role: Role): FamilyBook {
        val left = roles[role].orEmpty() - person
        return copy(roles = if (left.isEmpty()) roles - role else roles + (role to left))
    }

    fun toJson(): String = json.encodeToString(serializer(), this)

    companion object {
        private val json = Json { ignoreUnknownKeys = true }
        fun fromJson(text: String): FamilyBook = runCatching { json.decodeFromString(serializer(), text) }.getOrDefault(FamilyBook())
    }
}
