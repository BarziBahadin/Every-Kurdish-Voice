import AVFoundation
import Foundation

enum OmniASRTranscriber {
    private enum Failure: LocalizedError {
        case missingAssets, invalidTokenizer

        var errorDescription: String? {
            switch self {
            case .missingAssets:
                return "Copy the complete FP16 model.onnx and model.onnx.data files to the app’s OmniASR-CTC folder in Files."
            case .invalidTokenizer:
                return "The OmniASR tokenizer table does not match the model."
            }
        }
    }

    static let folder = URL.documentsDirectory.appendingPathComponent("OmniASR-CTC", isDirectory: true)
    static let modelFiles = ["model.onnx": 627_717, "model.onnx.data": 677_832_896]

    static var installed: Bool { hasAssets(in: folder) }

    private static func hasAssets(in directory: URL) -> Bool {
        modelFiles.allSatisfy { name, bytes in
            (try? directory.appendingPathComponent(name).resourceValues(forKeys: [.fileSizeKey]).fileSize) == bytes
        }
    }

    private static let vocabulary = Result<[String], Error> {
        guard let tokenizer = Bundle.main.url(forResource: "omniasr-ctc-v2-token-pieces", withExtension: "json") else {
            throw Failure.invalidTokenizer
        }
        let pieces = try JSONDecoder().decode([String].self, from: Data(contentsOf: tokenizer))
        guard pieces.count == 10_288 else { throw Failure.invalidTokenizer }
        return pieces
    }

    /// One byte per token, 1 where the token can appear in Kurdish (see `KurdishText.allowedTokens`).
    private static let kurdishTokens = Result<Data, Error> { try tokenMask(latin: true) }
    private static let arabicScriptTokens = Result<Data, Error> { try tokenMask(latin: false) }

    private static func tokenMask(latin: Bool) throws -> Data {
        Data(KurdishText.allowedTokens(try vocabulary.get(), latin: latin).map { $0 ? 1 : 0 })
    }

    static func prepare() throws {
        guard installed else { throw Failure.missingAssets }
        _ = try vocabulary.get()
        try OmniASRBridge.prepare(folder: folder)
    }

    /// Frees the model's memory; the next use loads it again. Call it only from `LocalRecognizer`, like the decodes.
    static func unload() { OmniASRBridge.unload() }

    /// `latin: false` for people who write Kurdish in Arabic script (`KurdishVariety.keepsLatin`).
    static func transcribe(_ buffer: AVAudioPCMBuffer, folder: URL = OmniASRTranscriber.folder, latin: Bool) throws -> String {
        guard hasAssets(in: folder) else { throw Failure.missingAssets }
        let pieces = try vocabulary.get()
        guard let floats = buffer.floatChannelData?[0] else { throw HawramiTranscriber.Failure.invalidAudio }
        let samples = Data(bytes: floats, count: Int(buffer.frameLength) * MemoryLayout<Float>.size)
        let allowed = try (latin ? kurdishTokens : arabicScriptTokens).get()
        let tokens = try OmniASRBridge.transcribe(samples: samples, folder: folder, allowed: allowed) { Task.isCancelled }
        try Task.checkCancellation()
        let transcript = try tokens.map { token in
            guard pieces.indices.contains(token.intValue) else { throw Failure.invalidTokenizer }
            return pieces[token.intValue]
        }.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !transcript.isEmpty else { throw HawramiTranscriber.Failure.emptyTranscript }
        return transcript
    }
}
