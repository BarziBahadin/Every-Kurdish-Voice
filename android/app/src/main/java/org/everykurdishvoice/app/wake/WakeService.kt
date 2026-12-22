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
import kotlinx.coroutines.flow.onStart
import kotlinx.coroutines.launch
import org.everykurdishvoice.app.Locales
import org.everykurdishvoice.app.MainActivity
import org.everykurdishvoice.app.Notifications
import org.everykurdishvoice.app.R
import org.everykurdishvoice.app.container
import org.everykurdishvoice.app.speech.RecognizerStream
import org.everykurdishvoice.core.answers.Action
import org.everykurdishvoice.core.wake.WakeGate
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Listens for «برادەر» with the screen locked. A foreground service with a visible notification, as Android
 * requires for the microphone in the background. The model runs only while there is sound ([WakeGate]).
 * While a yes/no question is open, a strict yes or no needs no wake word ([WakeGate.End.request]).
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
                        // Another app or a phone call took it, or the headset changed: start the microphone again.
                        Log.w("WakeService", "Microphone stopped", e)
                        pause(true)
                        delay(2_000)
                    }
                }
            }
        }
        return START_STICKY
    }

    /** "Not listening now" on the lock screen while a call has the microphone; back to listening after. */
    @Volatile private var paused = false

    private fun pause(on: Boolean) {
        if (on == paused) return
        paused = on
        show(notification(null))
    }

    private suspend fun listen() {
        container.recognizer.hold()
        try {
            hear()
        } finally {
            container.recognizer.letGo()
        }
    }

    private suspend fun hear() {
        val recognizer = withContext(Dispatchers.IO) { container.recognizer.get() } ?: return stopWithNotice()
        val assistant = container.assistant
        val speaking = container.speaker.speaking
        val beeping = container.findPhone.playing
        val gate = WakeGate()
        var stream: RecognizerStream? = null
        fun drop() {
            stream?.close()
            stream = null
        }
        fun feed(blocks: List<ShortArray>) {
            for (block in blocks) {
                val open = stream ?: recognizer.open().also { stream = it }
                open.accept(block)
                gate.heard(open.text(), block.size)
            }
        }
        try {
            container.microphone.timedBlocks(::pause).onStart { pause(false) }.collect { (heard, block) ->
                // Deaf to our own voice, and to what was said before the last request was carried out or a tap
                // dropped the question: it can't answer a question that wasn't asked yet.
                if (speaking.value || beeping.value || container.deafness.drops(heard)) {
                    gate.deafen()
                    drop()
                    return@collect
                }
                // The published state, not the router: that changes on other threads.
                val step = gate.push(block, asked = assistant.last.value.confirming)
                feed(step.feed)
                val end = step.end ?: return@collect
                val final = container.deafness.unlessDropped(heard) { if (end.text == null) stream?.finish().orEmpty() else "" }
                drop()
                if (final == null) return@collect
                val request = end.request(final, asked = assistant.last.value.confirming)
                if (request == null) {
                    feed(step.next)
                    return@collect
                }
                val outcome = assistant.handle(request.text)
                container.deafness.deafen()
                if (outcome.action == Action.Stop) {
                    container.setWakeEnabled(false)
                    stopSelf()
                } else if (!outcome.cancelled) {
                    show(notification("${request.text}\n${outcome.reply}", understood = !outcome.hint))
                }
            }
        } finally {
            drop()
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

    /**
     * What was said and answered shows only on an unlocked phone. The lock screen shows that the app listens and, as on
     * iOS, «تێگەیشتم» after a request was [understood]: never the words.
     */
    private fun notification(detail: String?, understood: Boolean = false): android.app.Notification {
        val text = detail ?: if (paused) null else getString(if (understood) R.string.wake_understood else R.string.wake_text)
        return NotificationCompat.Builder(this, Notifications.WAKE_CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_listen)
            .setContentTitle(getString(if (paused) R.string.wake_paused else R.string.wake_title))
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setOngoing(true)
            .setVisibility(if (detail == null) NotificationCompat.VISIBILITY_PUBLIC else NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(if (detail == null) null else notification(null, understood))
            .setContentIntent(PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE))
            .build()
    }

    companion object {
        /** Must be called while the app is on screen (Android blocks starting a microphone service from the background). */
        fun start(context: Context) = ContextCompat.startForegroundService(context, Intent(context, WakeService::class.java))
        fun stop(context: Context) = context.stopService(Intent(context, WakeService::class.java))
    }
}
