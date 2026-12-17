package org.everykurdishvoice.app.calling

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.telecom.TelecomManager
import org.everykurdishvoice.core.calling.Dial
import org.everykurdishvoice.core.calling.PhoneNumber

/**
 * Places the call the user confirmed with «بەڵێ». TelecomManager works from the wake service with the
 * screen locked, where starting an activity is not allowed; without CALL_PHONE it opens the dial pad instead.
 */
class Dialer(private val context: Context) {
    /** False when WhatsApp would not open; the user agreed to WhatsApp, not to a phone call, so nothing is dialled. */
    fun dial(dial: Dial): Boolean {
        if (dial.whatsApp) return openWhatsApp(dial.number)
        val uri = Uri.fromParts("tel", dial.number, null)
        if (context.checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED) {
            context.getSystemService(TelecomManager::class.java).placeCall(uri, Bundle())
        } else {
            context.startActivity(Intent(Intent.ACTION_DIAL, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
        return true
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
