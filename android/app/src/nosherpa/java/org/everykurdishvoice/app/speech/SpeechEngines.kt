package org.everykurdishvoice.app.speech

import java.io.File

/**
 * Used when app/libs/sherpa-onnx.aar is absent, so the project still builds without big files.
 * Live text and spoken replies then report "model missing"; everything else works.
 */
object SpeechEngines {
    const val AVAILABLE = false

    @Suppress("UNUSED_PARAMETER")
    fun recognizer(dir: File): StreamingRecognizer? = null

    @Suppress("UNUSED_PARAMETER")
    fun voice(dir: File, speed: Float = 0.9f): KurdishVoice? = null
}
