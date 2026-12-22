package org.everykurdishvoice.app.calling

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.telecom.TelecomManager
import android.util.Log
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.calling.PhoneNumber

/**
 * Places the call the user confirmed with «بەڵێ». TelecomManager works from the wake service with the
 * screen locked, where starting an activity is not allowed; without CALL_PHONE it opens the dial pad instead.
 * [unlocked]: the app is on screen and the phone unlocked, so an activity may start.
 */
class Dialer(private val context: Context, private val unlocked: () -> Boolean) {
    /** With the phone permission the call starts; without it only the dial pad opens. */
    val mayCall get() = context.checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED

    /**
     * Whether a call can open now. Unlike iOS, Android calls from a locked phone with CALL_PHONE,
     * so «unlock first» is said only when the dial pad would be needed.
     */
    fun canCall() = mayCall || unlocked()

    /** False when the call or WhatsApp did not open: then it must be said that no call was made. */
    fun dial(dial: Dial): Boolean {
        if (dial.whatsApp) return openWhatsApp(dial.number)
        if (!mayCall) return openPad(dial.number)
        return try {
            context.getSystemService(TelecomManager::class.java).placeCall(Uri.fromParts("tel", dial.number, null), Bundle())
            true
        } catch (e: SecurityException) { // the permission was taken back meanwhile
            Log.w("Dialer", "The call was refused", e)
            false
        }
    }

    /** The phone's own dial pad with [number] typed in; nothing is called. False when there is no phone app. */
    fun openPad(number: String): Boolean = try {
        context.startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: ActivityNotFoundException) {
        Log.w("Dialer", "This device has no phone app", e)
        false
    }

    /**
     * WhatsApp has no public "start a call" link: open the chat, where the call button is one tap.
     */
    private fun openWhatsApp(number: String): Boolean {
        val chat = Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/${PhoneNumber.international(number)}"))
            .setPackage("com.whatsapp")
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            context.startActivity(chat)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
