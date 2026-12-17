package org.everykurdishvoice.app.commands

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.sin

/** «مۆبایلەکەم لە کوێیە؟»: loud beeps for 20 seconds at the full alarm volume, also on silent. The volume goes back after. */
class FindPhoneSound(context: Context, private val scope: CoroutineScope) {
    private val audio = context.getSystemService(AudioManager::class.java)
    private var job: Job? = null
    private val _playing = MutableStateFlow(false)
    val playing: StateFlow<Boolean> = _playing

    @Synchronized
    fun play() {
        if (job?.isActive == true) return
        _playing.value = true
        job = scope.launch {
            val before = audio.getStreamVolume(AudioManager.STREAM_ALARM)
            val track = beep()
            try {
                volume(audio.getStreamMaxVolume(AudioManager.STREAM_ALARM))
                track.play()
                delay(20_000)
            } finally {
                track.release()
                volume(before)
                _playing.value = false
            }
        }
    }

    @Synchronized
    fun stop() { job?.cancel() }

    private fun volume(level: Int) = try {
        audio.setStreamVolume(AudioManager.STREAM_ALARM, level, 0)
    } catch (e: SecurityException) { // "do not disturb" can forbid it
        Log.w("FindPhoneSound", "Volume not changed", e)
    }

    /** One second, repeated: a 2 kHz tone for 0.6 s, then silence. */
    private fun beep(): AudioTrack {
        val samples = ShortArray(RATE) { i -> if (i < RATE * 6 / 10) (30_000 * sin(2 * PI * 2000 * i / RATE)).toInt().toShort() else 0 }
        return AudioTrack.Builder()
            .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
            .setAudioFormat(
                AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(RATE).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
            )
            .setTransferMode(AudioTrack.MODE_STATIC)
            .setBufferSizeInBytes(samples.size * 2)
            .build()
            .apply { write(samples, 0, samples.size); setLoopPoints(0, samples.size, -1) }
    }

    private companion object { const val RATE = 16_000 }
}
