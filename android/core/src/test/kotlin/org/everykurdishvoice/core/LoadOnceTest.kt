package org.everykurdishvoice.core

import org.junit.jupiter.api.Test
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** The speech model: loaded once in the background, kept while the app is open, given back only when nobody uses it. */
class LoadOnceTest {
    private val loads = AtomicInteger()
    private val closed = mutableListOf<Any>()

    @Test
    fun `Speak during the load joins it`() {
        val started = CountDownLatch(1)
        val finish = CountDownLatch(1)
        val model = LoadOnce({ loads.incrementAndGet(); started.countDown(); finish.await(5, TimeUnit.SECONDS); Any() }, closed::add)
        var early: Any? = null
        var tapped: Any? = null
        val background = thread { early = model.get() }
        started.await(5, TimeUnit.SECONDS)
        val tap = thread { tapped = model.get() }
        model.trim() // the phone is short of memory meanwhile: must not wait for the load, or break it
        finish.countDown()
        background.join(5_000); tap.join(5_000)
        assertEquals(1, loads.get())
        assertTrue(early != null)
        assertSame(early, tapped)
        assertTrue(closed.isEmpty())
    }

    @Test
    fun `it is given back when memory is short, never during a recording, and loaded again when needed`() {
        val model = LoadOnce({ loads.incrementAndGet(); Any() }, closed::add)
        model.hold()
        val used = model.get()
        model.trim()
        assertTrue(closed.isEmpty() && model.ready)
        model.letGo()
        model.trim()
        assertEquals(listOf(used), closed)
        assertFalse(model.ready)
        model.trim()
        assertEquals(1, closed.size, "closed once")
        assertTrue(model.get() != null)
        assertEquals(2, loads.get())
    }

    @Test
    fun `a missing model is looked for again next time`() {
        var there = false
        val model = LoadOnce({ if (there) Any() else null }, closed::add)
        assertNull(model.get())
        there = true
        assertTrue(model.get() != null)
    }
}
