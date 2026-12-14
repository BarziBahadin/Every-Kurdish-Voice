package org.everykurdishvoice.app.speech

import org.everykurdishvoice.core.KurdishText
import com.k2fsa.sherpa.onnx.EndpointConfig
import com.k2fsa.sherpa.onnx.EndpointRule
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineStream
import com.k2fsa.sherpa.onnx.OnlineTransducerModelConfig
import java.io.File

/** sherpa-onnx's official Kotlin API, loading model files from app storage (no assets, no download). */
object SpeechEngines {
    const val AVAILABLE = true

    fun recognizer(dir: File): StreamingRecognizer? {
        val (encoder, decoder, joiner, tokens) = listOf("encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt").map { File(dir, it) }
        if (!listOf(encoder, decoder, joiner, tokens).all { it.isFile }) return null
        val config = OnlineRecognizerConfig(
            featConfig = FeatureConfig(sampleRate = 16_000, featureDim = 80),
            modelConfig = OnlineModelConfig(
                transducer = OnlineTransducerModelConfig(encoder = encoder.path, decoder = decoder.path, joiner = joiner.path),
                tokens = tokens.path,
                numThreads = 2,
                provider = "cpu",
            ),
            // 3 s of quiet after speech ends the sentence (owner rule); give up after 8 s of no speech or 30 s total.
            endpointConfig = EndpointConfig(
                rule1 = EndpointRule(false, 8.0f, 0.0f),
                rule2 = EndpointRule(true, 3.0f, 0.0f),
                rule3 = EndpointRule(false, 0.0f, 30.0f),
            ),
            enableEndpoint = true,
            decodingMethod = "greedy_search",
        )
        return runCatching { SherpaRecognizer(OnlineRecognizer(assetManager = null, config = config)) }.getOrNull()
    }

    /** files/tts/<voice>/model.onnx + tokens.txt, and espeak-ng-data/ when the voice needs it. */
    fun voice(dir: File, speed: Float = 0.9f): KurdishVoice? {
        val model = File(dir, "model.onnx")
        val tokens = File(dir, "tokens.txt")
        if (!model.isFile || !tokens.isFile) return null
        val espeak = File(dir, "espeak-ng-data")
        val config = OfflineTtsConfig(
            model = OfflineTtsModelConfig(
                vits = OfflineTtsVitsModelConfig(
                    model = model.path,
                    tokens = tokens.path,
                    dataDir = if (espeak.isDirectory) espeak.path else "",
                    noiseScale = 0.667f,
                    noiseScaleW = 0.8f,
                    lengthScale = 1f / maxOf(speed, 0.5f),
                ),
                numThreads = 2,
                provider = "cpu",
            ),
        )
        return runCatching { SherpaVoice(OfflineTts(assetManager = null, config = config)) }.getOrNull()
    }
}

private class SherpaRecognizer(private val recognizer: OnlineRecognizer) : StreamingRecognizer {
    override fun open(): RecognizerStream = SherpaStream(recognizer, recognizer.createStream())
    override fun close() = recognizer.release()
}

private class SherpaStream(private val recognizer: OnlineRecognizer, private val stream: OnlineStream) : RecognizerStream {
    override fun accept(samples: ShortArray) {
        stream.acceptWaveform(samples.toFloats(), sampleRate = 16_000)
        while (recognizer.isReady(stream)) recognizer.decode(stream)
    }

    // Live text, final text and the wake word all come from here, so all pass the Kurdish-only filter.
    override fun text(): String = KurdishText.transcript(recognizer.getResult(stream).text)

    override val endpoint: Boolean get() = recognizer.isEndpoint(stream)

    override fun finish(): String {
        stream.inputFinished()
        while (recognizer.isReady(stream)) recognizer.decode(stream)
        return text()
    }

    override fun close() = stream.release()
}

private class SherpaVoice(private val tts: OfflineTts) : KurdishVoice {
    override val sampleRate get() = tts.sampleRate()
    // Speed is set through lengthScale when the voice loads; 1 here keeps that setting.
    override fun generate(text: String, speed: Float): FloatArray = tts.generate(text = text, sid = 0, speed = speed).samples
    override fun close() = tts.release()
}
