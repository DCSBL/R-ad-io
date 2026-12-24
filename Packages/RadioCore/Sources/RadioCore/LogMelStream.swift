import Accelerate
import Foundation

/// Turns 16 kHz mono samples into the patches the speech and music network was trained on:
/// 68 frames of 21 mel bands, each patch scaled to mean 0 and deviation 1.
///
/// That scaling makes the volume irrelevant, so the radio can be judged while it plays inaudibly soft.
public struct LogMelStream {
    public static let sampleRate = 16_000.0
    public static let frames = 68
    public static let bands = 21
    /// A new patch every 34 frames of 10 ms.
    public static let secondsPerPatch = 0.34

    private static let window = 400
    private static let hop = 160
    private static let size = 512
    private static let framesPerPatch = 34

    private let transform: vDSP.DiscreteFourierTransform<Float>
    private let hann: [Float]
    private let filters: [[Float]]
    private var samples: [Float] = []
    private var mel: [[Float]] = []

    public init() throws {
        transform = try vDSP.DiscreteFourierTransform(
            previous: nil, count: Self.size, direction: .forward, transformType: .complexComplex, ofType: Float.self
        )
        hann = (0..<Self.window).map { index -> Float in
            Float(0.5 - 0.5 * cos(2 * Double.pi * Double(index) / Double(Self.window - 1)))
        }
        filters = Self.melFilters()
    }

    /// Adds samples and returns the patches that became complete. Digital silence gives no patch.
    public mutating func append(_ new: [Float]) -> [[Float]] {
        samples += new
        var patches: [[Float]] = []
        var start = 0
        while start + Self.window <= samples.count {
            mel.append(melFrame(Array(samples[start..<start + Self.window])))
            start += Self.hop
            if mel.count == Self.frames {
                if let patch = Self.normalised(mel) { patches.append(patch) }
                mel.removeFirst(Self.framesPerPatch)
            }
        }
        samples.removeFirst(start)
        return patches
    }

    private func melFrame(_ frame: [Float]) -> [Float] {
        var real = [Float](repeating: 0, count: Self.size)
        // Pre-emphasis restarts in every frame, as it did in training.
        real[0] = frame[0] * 0.03 * hann[0]
        for index in 1..<Self.window {
            real[index] = (frame[index] - 0.97 * frame[index - 1]) * hann[index]
        }
        let spectrum = transform.transform(real: real, imaginary: [Float](repeating: 0, count: Self.size))
        let power = (0...Self.size / 2).map { bin -> Float in
            spectrum.real[bin] * spectrum.real[bin] + spectrum.imaginary[bin] * spectrum.imaginary[bin]
        }
        return filters.map { filter in log(max(vDSP.dot(filter, power), 1e-30)) }
    }

    private static func normalised(_ frames: [[Float]]) -> [Float]? {
        let values = frames.flatMap { $0 }
        let mean = vDSP.mean(values)
        let centred = vDSP.add(-mean, values)
        let deviation = vDSP.rootMeanSquare(centred)
        guard deviation > 1e-4 else { return nil }
        return vDSP.divide(centred, deviation)
    }

    /// The lowest 21 of 24 triangular filters between 100 Hz and 8 kHz on the mel scale.
    private static func melFilters() -> [[Float]] {
        func mel(_ hertz: Double) -> Double { 2595 * log10(1 + hertz / 700) }
        func hertz(_ mel: Double) -> Double { 700 * (pow(10, mel / 2595) - 1) }
        let low = mel(100)
        let step = (mel(8000) - low) / 25
        let edges = (0..<26).map { hertz(low + Double($0) * step) }
        return (0..<bands).map { band -> [Float] in
            let (left, centre, right) = (edges[band], edges[band + 1], edges[band + 2])
            let height = 2 / (right - left)
            return (0...size / 2).map { bin -> Float in
                let frequency = Double(bin) * sampleRate / Double(size)
                if frequency > left, frequency <= centre {
                    return Float(height * (frequency - left) / (centre - left))
                }
                if frequency > centre, frequency < right {
                    return Float(height * (right - frequency) / (right - centre))
                }
                return 0
            }
        }
    }
}
