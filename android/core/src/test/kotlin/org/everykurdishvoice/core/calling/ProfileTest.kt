package org.everykurdishvoice.core.calling

import kotlinx.coroutines.runBlocking
import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The user's profile (port of iOS 2f4a72d): a man has a wife, a woman a husband. */
class ProfileTest {
    @Test
    fun `family setup offers a man his wife and a woman her husband`() {
        assertTrue(Role.WIFE in Role.choices(Gender.MALE))
        assertFalse(Role.HUSBAND in Role.choices(Gender.MALE))
        assertTrue(Role.HUSBAND in Role.choices(Gender.FEMALE))
        assertFalse(Role.WIFE in Role.choices(Gender.FEMALE))
        assertEquals(Role.entries, Role.choices(null))
    }

    @Test
    fun `spouse words follow the user's gender`() {
        assertEquals(Role.WIFE, CallMatcher.role("پەیوەندی بە خێزانەکەم بکە", Gender.MALE))
        assertEquals(Role.HUSBAND, CallMatcher.role("پەیوەندی بە خێزانەکەم بکە", Gender.FEMALE))
        assertEquals(Role.HUSBAND, CallMatcher.role("پەیوەندی بە هاوسەرەکەم بکە", Gender.FEMALE))
        assertEquals(Role.WIFE, CallMatcher.role("telefonî hevserê min bike", Gender.MALE))
        assertEquals(Role.WIFE, CallMatcher.role("پەیوەندی بە خێزانەکەم بکە"), "no gender keeps the old wife default")
        assertNull(CallMatcher.role("پەیوەندی بە ژنەکەم بکە", Gender.FEMALE), "a woman has no wife role")
    }

    private val husband = Person("کاروان", "0750666")
    private val her = FamilyBook(gender = Gender.FEMALE, name = "گوڵاڵە").link(husband, Role.HUSBAND)

    @Test
    fun `a woman asking for her spouse reaches her linked husband`() {
        assertEquals(listOf(husband), CallMatcher.find("پەیوەندی بە خێزانەکەم بکە", emptyList(), her))
        val calls = CallConversation(book = her, contacts = { emptyList() })
        runBlocking {
            calls.receive("پەیوەندی بە هاوسەرەکەم بکە")
            assertEquals("0750666", calls.receive("بەڵێ").dial?.number)
        }
    }

    @Test
    fun `gender and name are saved on the phone, and an old family file still loads`() {
        assertEquals(her, FamilyBook.fromJson(her.toJson()))
        val old = FamilyBook.fromJson("""{"roles":{}}""")
        assertNull(old.gender)
        assertNull(old.name)
    }
}
