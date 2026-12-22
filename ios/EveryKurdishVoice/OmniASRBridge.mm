#import "OmniASRBridge.h"

#include <onnxruntime_cxx_api.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <memory>
#include <numeric>
#include <stdexcept>
#include <vector>

namespace {
constexpr int64_t vocabularySize = 10288;

Ort::SessionOptions sessionOptions() {
    Ort::SessionOptions options;
    options.SetIntraOpNumThreads(4);
    options.DisableMemPattern();
    options.DisableCpuMemArena();
    // Let the persistent CPU session pack constant matrix weights once for repeated drafts.
    return options;
}

// LocalRecognizer serializes every use, so the graph is never freed during a decode.
std::unique_ptr<Ort::Session> loadedSession;

Ort::Session &modelSession(NSURL *folder) {
    // Reuse the loaded graph for subsequent recordings.
    static Ort::Env &environment = *new Ort::Env(ORT_LOGGING_LEVEL_WARNING, "EveryKurdishVoice");  // outlives the session at exit
    NSURL *graph = [folder URLByAppendingPathComponent:@"model.onnx"];
    if (!loadedSession) {
        loadedSession = std::make_unique<Ort::Session>(environment, graph.fileSystemRepresentation, sessionOptions());
    }
    return *loadedSession;
}

// `allowed` has one byte per token: OmniASR is multilingual, so without it Kurdish speech it is unsure of
// can come out in another script (Cyrillic «срачепа», 2026-12-14). Only Kurdish-writable tokens can win.
NSArray<NSNumber *> *decode(const Ort::Value &logits, const uint8_t *allowed) {
    const auto info = logits.GetTensorTypeAndShapeInfo();
    const auto shape = info.GetShape();
    if (info.GetElementType() != ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT ||
        shape.size() != 3 || shape[0] != 1 || shape[1] <= 0 || shape[2] != vocabularySize) {
        throw std::runtime_error("Unexpected OmniASR CTC output");
    }
    const float *row = logits.GetTensorData<float>();
    NSMutableArray<NSNumber *> *tokens = [NSMutableArray array];
    int64_t previous = 0;
    for (int64_t frame = 0; frame < shape[1]; ++frame, row += vocabularySize) {
        int64_t token = 0;
        for (int64_t index = 1; index < vocabularySize; ++index) {
            if (allowed[index] && row[index] > row[token]) token = index;
        }
        if (!std::isfinite(row[token])) throw std::runtime_error("Invalid OmniASR scores");
        // Collapse repeats before removing blank frames. A blank separates repeated letters.
        if (token != 0 && token != previous) [tokens addObject:@(token)];
        previous = token;
    }
    return tokens;
}
}  // namespace

@implementation OmniASRBridge
+ (void)unload {
    loadedSession.reset();
}

+ (BOOL)prepareModelFolder:(NSURL *)folder error:(NSError **)error {
    try {
        modelSession(folder);
        return YES;
    } catch (const std::exception &failure) {
        if (error) {
            *error = [NSError errorWithDomain:@"EveryKurdishVoice.OmniASR" code:1
                                     userInfo:@{NSLocalizedDescriptionKey: @(failure.what())}];
        }
        return NO;
    }
}

+ (NSArray<NSNumber *> *)transcribeSamples:(NSData *)samples modelFolder:(NSURL *)folder
                            allowedTokens:(NSData *)allowed
                              isCancelled:(BOOL (^)(void))isCancelled error:(NSError **)error {
    try {
        if (allowed.length != vocabularySize) throw std::runtime_error("OmniASR token mask does not match the model");
        const NSUInteger sampleCount = samples.length / sizeof(float);
        if (sampleCount < 400 || sampleCount > 464000 || samples.length % sizeof(float) != 0) {
            throw std::runtime_error("Use a mono 16 kHz recording between 25 ms and 29 seconds");
        }
        std::vector<float> audio(sampleCount);
        [samples getBytes:audio.data() length:samples.length];
        const double mean = std::accumulate(audio.begin(), audio.end(), 0.0) / sampleCount;
        double sum = 0;
        for (float &value : audio) {
            value -= mean;
            sum += double(value) * value;
        }
        const double scale = std::sqrt(sum / sampleCount + 1e-5);
        for (float &value : audio) value /= scale;

        auto &session = modelSession(folder);
        if (isCancelled()) return @[];
        const auto memory = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
        const std::array<int64_t, 2> shape{1, static_cast<int64_t>(audio.size())};
        auto waveform = Ort::Value::CreateTensor<float>(memory, audio.data(), audio.size(),
                                                        shape.data(), shape.size());
        const char *inputs[] = {"audio"};
        const char *outputs[] = {"logits"};
        auto result = session.Run(Ort::RunOptions{nullptr}, inputs, &waveform, 1, outputs, 1);
        return decode(result.front(), static_cast<const uint8_t *>(allowed.bytes));
    } catch (const std::exception &failure) {
        if (error) {
            *error = [NSError errorWithDomain:@"EveryKurdishVoice.OmniASR" code:1
                                     userInfo:@{NSLocalizedDescriptionKey: @(failure.what())}];
        }
        return nil;
    }
}
@end
