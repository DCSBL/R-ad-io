import AVFoundation
import CoreML
import RadioCore

/// Gives the chance of talk for the sound of the radio, about three times a second.
///
/// Runs on the CPU only: iOS refuses the graphics chip to an app in the background, which is also why
/// Apple's own SoundAnalysis stops when the phone locks.
final class TalkClassifier: @unchecked Sendable {
    private enum Failure: Error {
        case noModel, noScore
    }

    private let onScore: @Sendable (Result<Float, any Error>) -> Void
    private let model: MLModel
    /// Everything below is only touched on this queue.
    private let queue = DispatchQueue(label: "talk-classifier", qos: .utility)
    private var stream: LogMelStream
    /// Only touched on the audio thread that delivers the buffers.
    private var converter: AVAudioConverter?
    private let format = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: LogMelStream.sampleRate, channels: 1, interleaved: false
    )!

    init(onScore: @escaping @Sendable (Result<Float, any Error>) -> Void) throws {
        guard let url = Bundle.main.url(forResource: "SpeechMusic", withExtension: "mlmodelc") else {
            throw Failure.noModel
        }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuOnly
        model = try MLModel(contentsOf: url, configuration: configuration)
        stream = try LogMelStream()
        self.onScore = onScore
    }

    /// Forgets the last sound, for when another station starts.
    func reset() {
        queue.async {
            if let fresh = try? LogMelStream() { self.stream = fresh }
        }
    }

    func analyse(_ buffer: AVAudioPCMBuffer) {
        guard let samples = resampled(buffer) else { return }
        queue.async {
            for patch in self.stream.append(samples) {
                self.onScore(Result { try self.score(patch) })
            }
        }
    }

    private func score(_ patch: [Float]) throws -> Float {
        let shaped = MLShapedArray<Float>(scalars: patch, shape: [1, LogMelStream.frames, LogMelStream.bands])
        let input = try MLDictionaryFeatureProvider(dictionary: ["features": MLMultiArray(shaped)])
        let output = try model.prediction(from: input)
        guard let scores = output.featureValue(for: "probabilities")?.multiArrayValue else { throw Failure.noScore }
        return scores[0].floatValue
    }

    private func resampled(_ buffer: AVAudioPCMBuffer) -> [Float]? {
        if converter?.inputFormat != buffer.format {
            converter = AVAudioConverter(from: buffer.format, to: format)
            converter?.downmix = true
        }
        let capacity = Double(buffer.frameLength) * format.sampleRate / buffer.format.sampleRate + 32
        guard let converter, let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(capacity))
        else { return nil }
        let input = OneBuffer(buffer)
        let status = converter.convert(to: output, error: nil) { _, status in
            let next = input.take()
            status.pointee = next == nil ? .noDataNow : .haveData
            return next
        }
        guard status != .error, let samples = output.floatChannelData?[0] else { return nil }
        return Array(UnsafeBufferPointer(start: samples, count: Int(output.frameLength)))
    }
}

/// Hands a buffer to the converter once. The converter asks for it on the same thread, before convert returns.
private final class OneBuffer: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func take() -> AVAudioPCMBuffer? {
        defer { buffer = nil }
        return buffer
    }
}
