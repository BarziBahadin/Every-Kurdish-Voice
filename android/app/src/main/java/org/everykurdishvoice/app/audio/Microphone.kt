package org.everykurdishvoice.app.audio

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecordingConfiguration
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.isActive
import java.io.IOException
import java.util.concurrent.Executor

/** 16 kHz mono 16-bit blocks of 0.1 s, the format every model here expects. Stops when collection stops. */
class Microphone {
    /** Callers check RECORD_AUDIO first; without it AudioRecord fails to start and the flow throws an IOException. */
    fun blocks(): Flow<ShortArray> = timedBlocks().map { it.second }

    /**
     * Blocks with the [SystemClock.elapsedRealtime] when each was read, so a reader that falls behind can drop old speech.
     * [paused] turns true while Android silences this recording (a phone call has the microphone, Android 10+) and false
     * when it hears again; the recording itself goes on and needs no restart.
     */
    @SuppressLint("MissingPermission")
    fun timedBlocks(paused: (Boolean) -> Unit = {}): Flow<Pair<Long, ShortArray>> = flow {
        val minimum = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT, maxOf(minimum, BLOCK * 4 * 2),
        )
        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            throw IOException("Microphone unavailable")
        }
        val watch = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            object : AudioManager.AudioRecordingCallback() {
                override fun onRecordingConfigChanged(configs: List<AudioRecordingConfiguration>) {
                    paused(recorder.activeRecordingConfiguration?.isClientSilenced == true)
                }
            }.also { recorder.registerAudioRecordingCallback(Executor(Runnable::run), it) }
        } else null
        recorder.startRecording()
        try {
            while (currentCoroutineContext().isActive) {
                val block = ShortArray(BLOCK)
                val read = recorder.read(block, 0, BLOCK)
                if (read < 0) throw IOException("Microphone read failed: $read")
                if (read > 0) emit(SystemClock.elapsedRealtime() to if (read == BLOCK) block else block.copyOf(read))
            }
        } finally {
            if (watch != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) recorder.unregisterAudioRecordingCallback(watch)
            recorder.stop()
            recorder.release()
        }
    }.flowOn(Dispatchers.IO)

    companion object {
        const val SAMPLE_RATE = 16_000
        const val BLOCK = 1_600
    }
}
