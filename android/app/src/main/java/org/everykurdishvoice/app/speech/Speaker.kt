package org.everykurdishvoice.app.speech

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import org.everykurdishvoice.core.speech.SpokenText
import org.everykurdishvoice.core.speech.Voice
import java.io.File
import kotlin.coroutines.coroutineContext

/**
 * Says replies aloud with the offline Kurdish voice, sentence by sentence so long replies start quickly.
 * [speaking] lets the wake service ignore the microphone meanwhile, so the app never answers itself.
 */
class Speaker(
    private val voicesDir: File,
    private val scope: CoroutineScope,
    /** Each time the voice stops: what the microphone heard meanwhile was the app itself. */
    private val quiet: () -> Unit = {},
) {
    private val voices = mutableMapOf<Voice, KurdishVoice?>()
    private var job: Job? = null
    private val _speaking = MutableStateFlow(false)
    val speaking: StateFlow<Boolean> = _speaking

    /** Starts speaking [text]; join the returned job to wait until it has been said (or stopped). */
    @Synchronized
    fun speak(text: String): Job {
        stop()
        _speaking.value = true
        lateinit var self: Job
        self = scope.launch(Dispatchers.Default) {
            try {
                val voiceName = SpokenText.voiceFor(text)
                val voice = load(voiceName) ?: return@launch
                for (sentence in SpokenText.sentences(text)) {
                    ensureActive()
                    play(voice.generate(SpokenText.normalised(sentence, voiceName), speed = 1f), voice.sampleRate)
                }
            } finally {
                // Only the newest reply clears the flag, so a cancelled one can't hide a reply still playing.
                synchronized(this@Speaker) { if (job === self) { _speaking.value = false; job = null } }
                quiet()
            }
        }
        job = self
        return self
    }

    @Synchronized
    fun stop() {
        job?.cancel()
        job = null
        _speaking.value = false
        quiet()
    }

    @Synchronized
    private fun load(voice: Voice): KurdishVoice? = voices.getOrPut(voice) { SpeechEngines.voice(File(voicesDir, voice.folder)) }

    private suspend fun play(samples: FloatArray, sampleRate: Int) {
        if (samples.isEmpty()) return
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                    .setSampleRate(sampleRate)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes(AudioTrack.getMinBufferSize(sampleRate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT))
            .build()
        try {
            track.play()
            var offset = 0
            val chunk = sampleRate / 10
            while (offset < samples.size) {
                coroutineContext.ensureActive()
                val count = minOf(chunk, samples.size - offset)
                track.write(samples, offset, count, AudioTrack.WRITE_BLOCKING)
                offset += count
            }
            // Let the last chunk play out before the next sentence or the microphone reopens.
            kotlinx.coroutines.delay((track.bufferSizeInFrames * 1000L) / sampleRate)
        } finally {
            track.stop()
            track.release()
        }
    }
}
