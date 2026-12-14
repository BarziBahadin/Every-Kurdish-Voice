import Foundation

/// The live (streaming transducer) model, described by `model.json` in Documents/streaming.
/// Swapping in a new model, such as our own 160 ms INT8 Zipformer, is a file swap: copy its four files
/// and a model.json naming them. Without a model.json the folder holds today's Sorani model.
struct LiveModel: Decodable, Equatable {
    let name: String
    let encoder: String, decoder: String, joiner: String, tokens: String
    /// The encoder's chunk (decode step) in milliseconds: how often new words can appear.
    let chunkMs: Int

    static let soraniV1 = LiveModel(name: "amin-khattab-sorani-320", encoder: "encoder.onnx", decoder: "decoder.onnx",
                                    joiner: "joiner.onnx", tokens: "tokens.txt", chunkMs: 320)

    enum Failure: LocalizedError {
        case invalidConfig
        var errorDescription: String? { "The live model's model.json is not valid." }
    }

    var chunkSamples: Int { chunkMs * 16 }  // 16 kHz

    /// Reads `model.json` from the folder; refuses a config with missing fields, empty names, paths or no chunk size.
    /// A refused config falls back to the previous Sorani model when its files are still in the folder.
    static func load(from folder: URL) throws -> LiveModel {
        let url = folder.appendingPathComponent("model.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return .soraniV1 }
        if let model = try? JSONDecoder().decode(LiveModel.self, from: Data(contentsOf: url)),
           model.chunkMs > 0,
           [model.encoder, model.decoder, model.joiner, model.tokens].allSatisfy({ !$0.isEmpty && !$0.contains("/") && !$0.hasPrefix(".") }) {
            return model
        }
        guard soraniV1.missingFiles(in: folder).isEmpty else { throw Failure.invalidConfig }
        return .soraniV1
    }

    /// Encoder, decoder, joiner and tokens, in that order.
    func paths(in folder: URL) -> [URL] {
        [encoder, decoder, joiner, tokens].map { folder.appendingPathComponent($0) }
    }

    func missingFiles(in folder: URL) -> [String] {
        paths(in: folder).filter { !FileManager.default.fileExists(atPath: $0.path) }.map(\.lastPathComponent)
    }
}

/// One update from the live model, sent after every decoded chunk, even when the words did not change.
struct Partial: Equatable {
    let text: String
    let chunk: Int
    let changed: Bool
    let ns: UInt64
}

struct Partials {
    private var chunks = 0
    private var shown = ""

    mutating func chunkDone(text: String, at ns: UInt64) -> Partial {
        chunks += 1
        defer { shown = text }
        return Partial(text: text, chunk: chunks, changed: text != shown, ns: ns)
    }
}
