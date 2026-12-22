package org.everykurdishvoice.app.commands

import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

/** Asks for a permission the first time a command needs it, through whichever activity is on screen. */
class PermissionAsker(private val context: Context) {
    /** Shows Android's question. Set by the activity; it calls [answered] afterwards. */
    @Volatile var launch: ((Array<String>) -> Unit)? = null
    @Volatile private var waiting: CompletableDeferred<Unit>? = null

    fun granted(permission: String) = context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    /** True when one of [permissions] is allowed. [stopWaiting] ends it early. Never on a locked phone: nobody would see the question. */
    suspend fun ask(vararg permissions: String): Boolean {
        if (permissions.any(::granted)) return true
        if (context.getSystemService(KeyguardManager::class.java).isKeyguardLocked) return false
        val answer = CompletableDeferred<Unit>().also { waiting = it }
        withContext(Dispatchers.Main) { launch?.invoke(arrayOf(*permissions)) ?: answer.complete(Unit) }
        withTimeoutOrNull(60_000) { answer.await() }
        waiting = null
        return permissions.any(::granted)
    }

    fun answered() { waiting?.complete(Unit) }
    fun stopWaiting() = answered()
}
