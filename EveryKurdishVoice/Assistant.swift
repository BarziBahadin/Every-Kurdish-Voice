import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if canImport(llama)
import llama
#endif

/// Fixed Sorani answers for everyday questions. No model, no download, instant and always correct.
enum QuickAnswer {
    /// Returns nil when the question is not one of the fixed ones.
    static func answer(_ question: String, now: Date = .now) -> String? {
        let q = question.replacingOccurrences(of: "ك", with: "ک").replacingOccurrences(of: "ي", with: "ی")
        let has = { (words: [String]) in words.contains { q.contains($0) } }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ckb")
        if has(["پاتری", "باتری", "شەحن", "شارژ"]) {
            guard let level = batteryLevel() else { return nil }
            return "پاترییەکەت لە سەدا \(level.formatted(.number.locale(formatter.locale)))ی ماوە."
        }
        if has(["سەعات", "کاتژمێر"]) || q.contains("کات چەندە") {
            formatter.dateFormat = "h:mm"
            let hour = Calendar.current.component(.hour, from: now)
            let part = (5..<12).contains(hour) ? "بەیانییە" : (12..<15).contains(hour) ? "نیوەڕۆیە" : (15..<19).contains(hour) ? "ئێوارەیە" : "شەوە"
            return "ئێستا کاتژمێر \(formatter.string(from: now))ی \(part)."
        }
        if has(["بەروار", "چەندی مانگە", "ئەمڕۆ چ ڕۆژێکە", "ئەمڕۆ چ ڕۆژە", "ئەمڕۆ چەندە"]) {
            formatter.dateFormat = "EEEE، d MMMM yyyy"
            return "ئەمڕۆ \(formatter.string(from: now))."
        }
        return nil
    }

    private static func batteryLevel() -> Int? {
#if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        return level < 0 ? nil : Int((level * 100).rounded())
#else
        return nil
#endif
    }
}

/// Answers a question in Sorani Kurdish with SoftMaxRD/Qwen3.5-2B-Kurdish-Sorani (Q4_K_M GGUF) on llama.cpp.
/// Keeps the conversation for follow-up questions. Not thread-safe: call from one background queue.
final class Assistant {
    static let modelFile = "qwen3.5-2b-sorani-q4_k_m.gguf"

    enum Failure: LocalizedError {
        case missingRuntime, missingModel, modelLoad, tooLong, inference

        var errorDescription: String? {
            switch self {
            case .missingRuntime: return "The answer engine is missing from this build."
            case .missingModel: return "Copy \(Assistant.modelFile) to Every Kurdish Voice in Files."
            case .modelLoad: return "The answer model could not be loaded."
            case .tooLong: return "The question is too long."
            case .inference: return "No answer was produced. Try again."
            }
        }
    }

    // The system prompt from the model card, plus: answer briefly and warmly (replies are read aloud).
    static let systemPrompt = "تۆ یاریدەدەرێکی زیرەک و بەتوانایت کە بە کوردیی سۆرانیی ستاندارد و ڕوون وەڵام دەدەیتەوە. وەڵامەکانت کورت و گەرم و دۆستانە بن."

#if canImport(llama)
    private let model: OpaquePointer
    private let context: OpaquePointer
    private let vocab: OpaquePointer
    private let sampler: UnsafeMutablePointer<llama_sampler>
    private let batch: OpaquePointer
    private let contextSize: Int32 = 4096
    private var position: Int32 = 0

    init(modelURL: URL = URL.documentsDirectory.appendingPathComponent(Assistant.modelFile)) throws {
        guard FileManager.default.fileExists(atPath: modelURL.path) else { throw Failure.missingModel }
        llama_backend_init()
        guard let model = modelURL.path.withCString({ llama_model_load_from_file($0, llama_model_default_params()) }) else {
            throw Failure.modelLoad
        }
        var params = llama_context_default_params()
        params.n_ctx = UInt32(contextSize)
        params.n_batch = UInt32(contextSize) // the whole prompt goes in one llama_process call
        guard let context = llama_init_from_model(model, params), let batch = llama_batch_ext_init(context) else {
            llama_model_free(model)
            throw Failure.modelLoad
        }
        self.model = model
        self.context = context
        self.batch = batch
        vocab = llama_model_get_vocab(model)

        // Settings from the model card: temperature 0.2, top-p 0.9, repetition penalty 1.05.
        sampler = llama_sampler_chain_init(llama_sampler_chain_default_params())
        llama_sampler_chain_add(sampler, llama_sampler_init_top_k(40))
        llama_sampler_chain_add(sampler, llama_sampler_init_penalties(llama_vocab_n_tokens(vocab), 64, 1.05, 0, 0))
        llama_sampler_chain_add(sampler, llama_sampler_init_top_p(0.9, 1))
        llama_sampler_chain_add(sampler, llama_sampler_init_temp(0.2))
        llama_sampler_chain_add(sampler, llama_sampler_init_dist(LLAMA_DEFAULT_SEED))
    }

    deinit {
        llama_sampler_free(sampler)
        llama_batch_ext_free(batch)
        llama_free(context)
        llama_model_free(model)
    }

    /// Forgets the conversation. Reminders and other app data are untouched.
    func newConversation() {
        llama_memory_clear(llama_get_memory(context), true)
        llama_sampler_reset(sampler)
        position = 0
    }

    /// Text question in, Sorani text answer out. Blocks for a few seconds; never call on the main thread.
    func answer(_ question: String, maxTokens: Int32 = 256) throws -> String {
        let question = question.trimmingCharacters(in: .whitespacesAndNewlines)
        // ChatML as in the model's chat_template.jinja, with thinking off (empty <think> block).
        let turn = "<|im_start|>user\n\(question)<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"
        var prompt = tokens(position == 0 ? system + turn : "<|im_end|>\n" + turn)
        // shortcut: when the context fills up, start over and forget earlier turns; upgrade to summarising if follow-ups suffer.
        if position + Int32(prompt.count) + maxTokens > contextSize {
            newConversation()
            prompt = tokens(system + turn)
        }
        guard Int32(prompt.count) + maxTokens <= contextSize else { throw Failure.tooLong }
        try process(prompt)

        var bytes: [UInt8] = []
        for _ in 0..<maxTokens {
            let token = llama_sampler_sample(sampler, context, -1)
            if llama_vocab_is_eog(vocab, token) { break }
            bytes += piece(token)
            try process([token])
        }
        // Decode once at the end: one Kurdish letter can be split across two tokens.
        let text = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Failure.inference }
        return text
    }

    private var system: String { "<|im_start|>system\n\(Assistant.systemPrompt)<|im_end|>\n" }

    private func process(_ tokens: [llama_token]) throws {
        llama_batch_ext_clear(batch)
        for token in tokens {
            let index = llama_batch_ext_add_token(batch, 0, token)
            guard index >= 0 else { throw Failure.tooLong }
            var pos = position
            llama_batch_ext_set_pos(batch, index, &pos)
            position += 1
        }
        llama_batch_ext_set_output_logits(batch, Int32(tokens.count) - 1, true)
        guard llama_process(context, LLAMA_PROCESS_TYPE_DECODE, batch) == 0 else { throw Failure.inference }
    }

    private func tokens(_ text: String) -> [llama_token] {
        let utf8 = Array(text.utf8CString)
        var result = [llama_token](repeating: 0, count: utf8.count + 1)
        let count = llama_tokenize(vocab, utf8, Int32(utf8.count - 1), &result, Int32(result.count), false, true)
        return Array(result.prefix(Int(max(count, 0))))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 64)
        let count = llama_token_to_piece(vocab, token, &buffer, Int32(buffer.count), 0, false)
        return buffer.prefix(Int(max(count, 0))).map { UInt8(bitPattern: $0) }
    }
#else
    init(modelURL: URL? = nil) throws { throw Failure.missingRuntime }
    func newConversation() {}
    func answer(_ question: String, maxTokens: Int32 = 256) throws -> String { throw Failure.missingRuntime }
#endif
}
