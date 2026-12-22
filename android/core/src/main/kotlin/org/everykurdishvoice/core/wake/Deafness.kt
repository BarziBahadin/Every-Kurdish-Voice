package org.everykurdishvoice.core.wake

/** What the wake service must not act on: speech from before a tap, or the app's own voice. Times are milliseconds of [clock]. */
class Deafness(private val clock: () -> Long) {
    @Volatile private var until = 0L

    /** Drops speech heard until now, and [ms] more. */
    @Synchronized
    fun deafen(ms: Long = 0) { until = maxOf(until, clock() + ms) }

    fun drops(heard: Long) = heard <= until

    /** Writing a sentence down takes a while. null when a tap (Help, Home) dropped it meanwhile: the person has moved on. */
    fun <T> unlessDropped(heard: Long, write: () -> T): T? = write().takeUnless { drops(heard) }
}
