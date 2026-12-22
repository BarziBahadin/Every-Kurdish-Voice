// WBS 3.2.6: the live engine takes any streaming transducer from one config file.
// Run: zsh .scratch/live-model/run-tests.sh
import Foundation

var failed = 0
func check(_ ok: Bool, _ what: String) { if !ok { failed += 1; print("FAIL", what) } }
let folder = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

// 1. No model.json: today's Sorani model (320 ms, plain file names).
var model = try! LiveModel.load(from: folder)
check(model == .soraniV1, "default is the current model")
check(model.chunkMs == 320 && model.chunkSamples == 5_120, "default chunk 320 ms")
check(model.paths(in: folder).map(\.lastPathComponent) == ["encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt"], "default names")

// 2. Our own 160 ms INT8 model is a file swap: drop the files and a model.json.
let json = #"{"name": "ekv-zipformer-160", "encoder": "encoder.int8.onnx", "decoder": "decoder.int8.onnx", "joiner": "joiner.int8.onnx", "tokens": "tokens.txt", "chunkMs": 160}"#
try! json.write(to: folder.appendingPathComponent("model.json"), atomically: true, encoding: .utf8)
model = try! LiveModel.load(from: folder)
check(model.name == "ekv-zipformer-160" && model.chunkMs == 160 && model.chunkSamples == 2_560, "160 ms config \(model)")
check(model.paths(in: folder)[0].lastPathComponent == "encoder.int8.onnx", "int8 encoder")
check(model.missingFiles(in: folder).count == 4, "all four files missing")
for name in ["encoder.int8.onnx", "decoder.int8.onnx", "joiner.int8.onnx", "tokens.txt"] {
    FileManager.default.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data())
}
check(model.missingFiles(in: folder).isEmpty, "files present")

// 3. A bad config is refused, never half-used.
for bad in [#"{"name":"x","encoder":"../e.onnx","decoder":"d","joiner":"j","tokens":"t","chunkMs":160}"#,
            #"{"name":"x","encoder":"e","decoder":"d","joiner":"j","tokens":"t","chunkMs":0}"#,
            #"{"name":"x","encoder":"","decoder":"d","joiner":"j","tokens":"t","chunkMs":160}"#,
            #"{"encoder":"e"}"#] {
    try! bad.write(to: folder.appendingPathComponent("model.json"), atomically: true, encoding: .utf8)
    check((try? LiveModel.load(from: folder)) == nil, "refuses \(bad)")
}

// 3b. Pre-freeze review #2: a model.json with a missing field is .invalidConfig (not a raw decoding error),
// and falls back to the previous Sorani files when they are still in the folder.
let noName = #"{"encoder":"e","decoder":"d","joiner":"j","tokens":"t","chunkMs":160}"#
try! noName.write(to: folder.appendingPathComponent("model.json"), atomically: true, encoding: .utf8)
do { _ = try LiveModel.load(from: folder); check(false, "missing name must throw") }
catch { check(error as? LiveModel.Failure == .invalidConfig, "missing name is invalidConfig, got \(error)") }
for name in ["encoder.onnx", "decoder.onnx", "joiner.onnx", "tokens.txt"] {
    FileManager.default.createFile(atPath: folder.appendingPathComponent(name).path, contents: Data())
}
check((try? LiveModel.load(from: folder)) == .soraniV1, "bad config falls back to the previous model")

// 4. Partials: one event per decoded chunk, even when the words did not change.
var partials = Partials()
check(partials.chunkDone(text: "", at: 100) == Partial(text: "", chunk: 1, changed: false, ns: 100), "empty first chunk")
check(partials.chunkDone(text: "سڵاو", at: 200) == Partial(text: "سڵاو", chunk: 2, changed: true, ns: 200), "first words")
check(partials.chunkDone(text: "سڵاو", at: 300) == Partial(text: "سڵاو", chunk: 3, changed: false, ns: 300), "same words, still emitted")
check(partials.chunkDone(text: "سڵاو باوک", at: 400).changed, "new word")

// 5. First partial: the first chunk result at or after speech starts in the fed audio.
let starts: [UInt64] = [1_000, 1_320, 1_640, 1_960]
check(LatencyBench.firstPartial(chunkNs: starts, speechStartsNs: 1_300) == 1_320, "first chunk after speech")
check(LatencyBench.firstPartial(chunkNs: starts, speechStartsNs: 2_000) == nil, "none after speech")

// 6. First-word race: two streams, the second half a chunk later; the first with words is kept.
var race = FirstWordRace(limit: 16_000)
check(race.offset(chunkSamples: 2_560) == 1_280, "second stream starts half a chunk later")
check(race.active == [0, 1], "both streams run before any words")
check(race.chunkDone(stream: 0, text: ""), "empty chunks are still reported")
check(race.chunkDone(stream: 1, text: "سڵاو") && race.winner == 1, "first words win")
check(race.active == [1], "only the winner runs after that")
check(!race.chunkDone(stream: 0, text: "سڵاو"), "the loser is not shown")
check(race.chunkDone(stream: 1, text: "سڵاو باوک"), "the winner keeps reporting")
var quiet = FirstWordRace(limit: 16_000)
quiet.fed(15_999)
check(quiet.winner == nil, "still racing before the limit")
quiet.fed(1)
check(quiet.winner == 0 && quiet.active == [0], "no words by the limit: the first stream alone, to save battery")
var tie = FirstWordRace(limit: 16_000)
_ = tie.chunkDone(stream: 0, text: "ئەمە")
check(!tie.chunkDone(stream: 1, text: "ئەمە") && tie.winner == 0, "a win is final")

print(failed == 0 ? "ALL PASS" : "\(failed) FAILED")
exit(failed == 0 ? 0 : 1)
