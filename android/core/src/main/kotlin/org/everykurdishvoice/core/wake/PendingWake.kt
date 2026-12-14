package org.everykurdishvoice.core.wake

/**
 * A wake command heard while the app is busy waits here and runs when it is free. Port of iOS `PendingWake`.
 * After 30 s it is dropped: "call mum" should not happen minutes later. Times are epoch milliseconds.
 */
class PendingWake {
    data class Held(val command: String, val heard: Long)

    private var held: Held? = null

    fun hold(command: String, at: Long = System.currentTimeMillis()) {
        held = Held(command, at)
    }

    /** Put [Held.heard] back into [hold] if the app is busy again, so 30 s counts from the first time. */
    fun take(at: Long = System.currentTimeMillis()): Held? {
        val taken = held
        held = null
        return taken?.takeIf { at - it.heard <= LIMIT }
    }

    private companion object {
        const val LIMIT = 30_000L
    }
}
