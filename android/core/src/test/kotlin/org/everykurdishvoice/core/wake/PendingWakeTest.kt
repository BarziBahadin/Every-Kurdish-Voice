package org.everykurdishvoice.core.wake

import org.junit.jupiter.api.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** A wake command heard while busy waits, then runs once; after 30 s it is dropped. Port of the iOS routing check. */
class PendingWakeTest {
    @Test
    fun `a queued wake runs once, a stale one is dropped`() {
        val queue = PendingWake()
        queue.hold("سەعات چەندە", at = 0)
        assertEquals("سەعات چەندە", queue.take(at = 5_000)?.command)
        assertNull(queue.take(at = 6_000))
        queue.hold("پەیوەندی بە دایکم بکە", at = 0)
        assertNull(queue.take(at = 31_000))
    }

    @Test
    fun `held again while busy, it keeps the time it was first heard`() {
        val queue = PendingWake()
        queue.hold("پەیوەندی بە دایکم بکە", at = 0)
        queue.take(at = 20_000)?.let { queue.hold(it.command, it.heard) }
        assertNull(queue.take(at = 31_000))
    }
}
