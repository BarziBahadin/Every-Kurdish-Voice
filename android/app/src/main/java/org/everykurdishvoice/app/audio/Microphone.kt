package org.everykurdishvoice.app.audio

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.isActive
import java.io.IOException

/** 16 kHz mono 16-bit blocks of 0.1 s, the format every model here expects. Stops when collection stops. */
class Microphone {
    /** Callers check RECORD_AUDIO first; without it AudioRecord fails to start and the flow throws an IOException. */
    @SuppressLint("MissingPermission")
    fun blocks(): Flow<ShortArray> = flow {
        val minimum = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION, SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT, maxOf(minimum, BLOCK * 4 * 2),
        )
        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            throw IOException("Microphone unavailable")
        }
        recorder.startRecording()
        try {
            while (currentCoroutineContext().isActive) {
                val block = ShortArray(BLOCK)
                val read = recorder.read(block, 0, BLOCK)
                if (read < 0) throw IOException("Microphone read failed: $read")
                if (read > 0) emit(if (read == BLOCK) block else block.copyOf(read))
            }
        } finally {
            recorder.stop()
            recorder.release()
        }
    }.flowOn(Dispatchers.IO)

    companion object {
        const val SAMPLE_RATE = 16_000
        const val BLOCK = 1_600
    }
}
