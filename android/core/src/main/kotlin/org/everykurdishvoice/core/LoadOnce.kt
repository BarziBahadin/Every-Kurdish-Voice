package org.everykurdishvoice.core

import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/** Something large, loaded once and then kept: the speech model. Whoever asks during the load waits for that load. */
class LoadOnce<T : Any>(private val load: () -> T?, private val close: (T) -> Unit) {
    private val lock = ReentrantLock()
    private val users = AtomicInteger()
    @Volatile private var value: T? = null

    val ready get() = value != null

    /** Blocks while it loads. null when it can't be loaded; the next call tries again. */
    fun get(): T? = value ?: lock.withLock { value ?: load().also { value = it } }

    /** From before [get] until the last use: [trim] leaves it alone. End with [letGo]. */
    fun hold() { users.incrementAndGet() }
    fun letGo() { users.decrementAndGet() }

    /** The phone is short of memory: closes it unless it is in use or loading. Never waits. */
    fun trim() {
        if (!lock.tryLock()) return
        try {
            val unused = value ?: return
            value = null // before looking for users: whoever holds it from now on finds nothing and waits for the lock
            if (users.get() > 0) value = unused else close(unused)
        } finally {
            lock.unlock()
        }
    }
}
