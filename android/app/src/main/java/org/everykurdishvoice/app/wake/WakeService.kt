package org.everykurdishvoice.app.wake

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleService
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import org.everykurdishvoice.app.Locales
import org.everykurdishvoice.app.MainActivity
import org.everykurdishvoice.app.Notifications
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.container
import org.everykurdishvoice.app.speech.RecognizerStream
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.wake.WakeGate
import org.everykurdishvoice.core.wake.WakeWord
import java.io.IOException

/**
 * Listens for «برادەر» with the screen locked. A foreground service with a visible notification, as Android
 * requires for the microphone in the background. The model runs only while there is sound ([WakeGate]).
 * While the app waits for «بەڵێ», the next sentence needs no wake word.
 */
class WakeService : LifecycleService() {
    private var loop: Job? = null

    override fun attachBaseContext(base: Context) = super.attachBaseContext(Locales.wrap(base))

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        super.onStartCommand(intent, flags, startId)
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            ServiceCompat.startForeground(this, Notifications.WAKE_ID, notification(null), ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } catch (e: RuntimeException) {
            // Android restarted the service in the background, where it may not use the microphone: it starts again with the app.
            Log.w("WakeService", "Not started", e)
            stopSelf()
            return START_NOT_STICKY
        }
        if (loop == null) loop = lifecycleScope.launch {
            // Pause whenever the screen is using the microphone.
            container.micBusy.collectLatest { busy ->
                while (!busy) {
                    try {
                        listen()
                        break
                    } catch (e: IOException) {
                        Log.w("WakeService", "Microphone stopped", e) // another app took it: try again
                        delay(2_000)
                    }
                }
            }
        }
        return START_STICKY
    }

    private suspend fun listen() {
        val recognizer = container.recognizer() ?: return stopWithNotice()
        val assistant = container.assistant
        val speaking = container.speaker.speaking
        val beeping = container.findPhone.playing
        var gate = WakeGate()
        var stream: RecognizerStream? = null
        try {
            container.microphone.blocks().collect { block ->
                if (speaking.value || beeping.value) { // never answer our own voice
                    stream?.close(); stream = null; gate = WakeGate()
                    return@collect
                }
                val result = gate.push(block)
                if (result.blocks.isNotEmpty() && stream == null) stream = recognizer.open()
                result.blocks.forEach { stream?.accept(it) }
                if (!result.segmentEnded) return@collect
                val text = stream?.finish().orEmpty()
                stream?.close()
                stream = null
                val command = if (assistant.waiting) text.trim() else WakeWord.command(text, final = true)
                if (command.isNullOrEmpty()) return@collect
                val outcome = assistant.handle(command)
                if (outcome.action == Action.Stop) {
                    container.setWakeEnabled(false)
                    stopSelf()
                } else if (!outcome.cancelled) {
                    show(notification("$command\n${outcome.reply}"))
                }
            }
        } finally {
            stream?.close()
        }
    }

    private fun stopWithNotice() {
        show(notification(getString(R.string.model_missing)))
        container.setWakeEnabled(false)
        stopSelf()
    }

    private fun show(notification: android.app.Notification) {
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED ||
            android.os.Build.VERSION.SDK_INT < android.os.Build.VERSION_CODES.TIRAMISU
        ) {
            NotificationManagerCompat.from(this).notify(Notifications.WAKE_ID, notification)
        }
    }

    /** What was said and answered shows only on an unlocked phone; the lock screen shows that the app listens. */
    private fun notification(detail: String?): android.app.Notification = NotificationCompat.Builder(this, Notifications.WAKE_CHANNEL)
        .setSmallIcon(R.drawable.ic_stat_listen)
        .setContentTitle(getString(R.string.wake_title))
        .setContentText(detail ?: getString(R.string.wake_text))
        .setStyle(NotificationCompat.BigTextStyle().bigText(detail ?: getString(R.string.wake_text)))
        .setOngoing(true)
        .setVisibility(if (detail == null) NotificationCompat.VISIBILITY_PUBLIC else NotificationCompat.VISIBILITY_PRIVATE)
        .setPublicVersion(if (detail == null) null else notification(null))
        .setContentIntent(PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
        .build()

    companion object {
        /** Must be called while the app is on screen (Android blocks starting a microphone service from the background). */
        fun start(context: Context) = ContextCompat.startForegroundService(context, Intent(context, WakeService::class.java))
        fun stop(context: Context) = context.stopService(Intent(context, WakeService::class.java))
    }
}
