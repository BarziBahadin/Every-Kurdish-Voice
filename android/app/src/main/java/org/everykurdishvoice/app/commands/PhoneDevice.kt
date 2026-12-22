package org.everykurdishvoice.app.commands

import android.Manifest
import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationManager
import android.media.AudioManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.SystemClock
import android.provider.MediaStore
import android.provider.Settings
import android.util.Log
import androidx.core.location.LocationManagerCompat
import androidx.core.os.CancellationSignal
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.everykurdishvoice.app.calling.Contacts
import org.everykurdishvoice.app.device.DeviceActions
import org.everykurdishvoice.core.answers.Place
import org.everykurdishvoice.core.commands.CommandStore
import org.everykurdishvoice.core.commands.VoiceCommands
import org.everykurdishvoice.core.commands.VoiceCommands.Located
import org.everykurdishvoice.core.commands.VoiceCommands.Opening
import org.everykurdishvoice.core.commands.VoiceCommands.Permission
import org.everykurdishvoice.core.commands.VoiceCommands.Scheduled

/** The real phone, with Android's own means only: no Google Play services and nothing online. */
class PhoneDevice(
    private val context: Context,
    private val device: DeviceActions,
    private val contacts: Contacts,
    private val permissions: PermissionAsker,
    private val alarms: Alarms,
) : VoiceCommands.Device {
    private val keyguard = context.getSystemService(KeyguardManager::class.java)
    private val locations = context.getSystemService(LocationManager::class.java)
    @Volatile private var locating: CompletableDeferred<Location?>? = null

    /** The activity also shows over the lock screen, so being visible is not enough. */
    override fun unlocked() = device.activity?.get() != null && !keyguard.isKeyguardLocked

    override fun wouldAsk(permission: Permission) = when (permission) {
        Permission.LOCATION -> LOCATION.none(permissions::granted)
        Permission.ALARM -> !alarms.exactAllowed || !alarms.canNotify
    }

    override suspend fun allowCamera() = permissions.ask(Manifest.permission.CAMERA)

    override suspend fun locate(): Located {
        if (!permissions.ask(*LOCATION)) return Located.Denied
        return position()?.let { Located.At(Place(it.latitude, it.longitude)) } ?: Located.Failed
    }

    /** A fix from the last minute, or the first new one within 10 s from any source: satellites alone rarely work indoors. */
    @SuppressLint("MissingPermission") // [locate] asked
    private suspend fun position(): Location? {
        val answer = CompletableDeferred<Location?>().also { locating = it }
        val stop = CancellationSignal()
        return try {
            val sources = locations.getProviders(true) - LocationManager.PASSIVE_PROVIDER
            sources.mapNotNull(locations::getLastKnownLocation)
                .filter { SystemClock.elapsedRealtimeNanos() - it.elapsedRealtimeNanos < 60_000_000_000 }
                .minByOrNull { it.accuracy }
                ?.let { return it }
            for (source in sources) {
                LocationManagerCompat.getCurrentLocation(locations, source, stop, context.mainExecutor) { if (it != null) answer.complete(it) }
            }
            withTimeoutOrNull(10_000) { answer.await() }
        } catch (e: SecurityException) { // only the approximate place is allowed, and this phone has no such source
            Log.w(TAG, "No location", e)
            null
        } finally {
            locating = null
            stop.cancel()
        }
    }

    override fun stopWaiting() {
        permissions.stopWaiting()
        locating?.complete(null)
    }

    override suspend fun schedule(alarm: CommandStore.Alarm): Scheduled {
        if (!alarms.canNotify && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) permissions.ask(Manifest.permission.POST_NOTIFICATIONS)
        if (!alarms.canNotify) return Scheduled.DENIED
        if (!alarms.exactAllowed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Not a question but a page in the phone's settings: the switch for this app, one tap.
            start(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.fromParts("package", context.packageName, null)))
            return Scheduled.DENIED
        }
        return if (alarms.schedule(alarm)) Scheduled.DONE else Scheduled.FAILED
    }

    override fun cancelAlarm(id: String) = alarms.cancel(id)
    override fun cancelAllAlarms(): Boolean { alarms.stopRinging(); return true }
    override fun isRinging(id: String) = alarms.isRinging(id)

    override suspend fun contacts() = if (permissions.granted(Manifest.permission.READ_CONTACTS) || unlocked() && permissions.ask(Manifest.permission.READ_CONTACTS)) {
        contacts.load()
    } else null

    override fun battery() = device.battery()?.let { VoiceCommands.Battery(it, context.getSystemService(BatteryManager::class.java).isCharging) }

    /** Airplane mode with Wi-Fi off. Anything finer needs a network permission, which this app never has. */
    override fun offline(): Boolean {
        fun setting(name: String) = Settings.Global.getInt(context.contentResolver, name, -1)
        return setting(Settings.Global.AIRPLANE_MODE_ON) == 1 && setting(Settings.Global.WIFI_ON) in WIFI_IS_OFF
    }

    override fun freeSpace() = context.filesDir.usableSpace.takeIf { it > 0 }

    override fun volume(): Int? = context.getSystemService(AudioManager::class.java).let { audio ->
        audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC).takeIf { it > 0 }?.let { 100 * audio.getStreamVolume(AudioManager.STREAM_MUSIC) / it }
    }

    override suspend fun open(what: Opening): Boolean = when (what) {
        is Opening.App -> what.packages.firstNotNullOfOrNull(context.packageManager::getLaunchIntentForPackage)?.let { start(it) } ?: false
        is Opening.OwnApp -> start(Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, "android.intent.category.APP_${what.kind}"))
        is Opening.Sms -> start(Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", what.number, null)).putExtra("sms_body", what.body))
        is Opening.Link -> start(Intent(Intent.ACTION_VIEW, Uri.parse(what.uri)))
        is Opening.VideoCall -> start(Intent("$MEET.action.CALL", Uri.fromParts("tel", what.number, null)).setPackage(MEET))
        Opening.Camera -> start(Intent(MediaStore.INTENT_ACTION_STILL_IMAGE_CAMERA))
        Opening.InternetSettings -> start(
            Intent(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) Settings.Panel.ACTION_INTERNET_CONNECTIVITY else Settings.ACTION_WIRELESS_SETTINGS),
        )
    }

    private suspend fun start(intent: Intent): Boolean = withContext(Dispatchers.Main) {
        try {
            (device.activity?.get() ?: return@withContext false).startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: SecurityException) {
            Log.w(TAG, "Not allowed to open", e)
            false
        }
    }

    private companion object {
        const val TAG = "PhoneDevice"
        /** Google Meet (before, Duo): comes with most Android phones and can start a video call to a number. */
        const val MEET = "com.google.android.apps.tachyon"
        val LOCATION = arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        /** 0: off. 3: off because of airplane mode. */
        val WIFI_IS_OFF = setOf(0, 3)
    }
}
