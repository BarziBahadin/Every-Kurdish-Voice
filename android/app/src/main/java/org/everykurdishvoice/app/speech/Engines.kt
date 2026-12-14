package org.everykurdishvoice.app.speech

/** Live speech-to-text. One recognizer, one stream per utterance. Implemented with sherpa-onnx (src/sherpa). */
interface StreamingRecognizer : AutoCloseable {
    fun open(): RecognizerStream
}

interface RecognizerStream : AutoCloseable {
    /** Feeds 16 kHz audio and decodes what is ready. */
    fun accept(samples: ShortArray)
    /** The text so far. */
    fun text(): String
    /** True after 3 s of silence following speech (older speakers pause). */
    val endpoint: Boolean
    /** Flushes the last audio and returns the final text. */
    fun finish(): String
}

/** An offline Kurdish voice. */
interface KurdishVoice : AutoCloseable {
    val sampleRate: Int
    fun generate(text: String, speed: Float): FloatArray
}

internal fun ShortArray.toFloats() = FloatArray(size) { this[it] / 32_768f }
