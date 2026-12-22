package org.everykurdishvoice.core.wake

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Help, Home and other taps drop what «برادەر» listening is hearing. */
class DeafnessTest {
    private var now = 1_000L
    private val deafness = Deafness { now }

    @Test
    fun `speech from before a tap, and just after it, is dropped`() {
        assertFalse(deafness.drops(1_000))
        deafness.deafen(300)
        assertTrue(deafness.drops(1_000) && deafness.drops(1_300))
        assertFalse(deafness.drops(1_301))
        deafness.deafen()
        assertTrue(deafness.drops(1_300), "a shorter one never ends a longer one")
    }

    @Test
    fun `Help while the sentence is still being written down drops it`() {
        assertEquals("پەیوەندی بە دایکم بکە", deafness.unlessDropped(heard = 1_000) { "پەیوەندی بە دایکم بکە" })
        assertNull(deafness.unlessDropped(heard = 1_000) {
            now = 1_900 // writing it down took 0.9 s, and Help was tapped meanwhile
            deafness.deafen(300)
            "پەیوەندی بە دایکم بکە"
        })
    }
}
