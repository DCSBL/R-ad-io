import CoreML
import RadioCore
import XCTest

final class LogMelStreamTests: XCTestCase {
    private struct Fixture: Decodable {
        let first: [Float]
        let patches: Int
        let firstScore: Float
        let talk: [Float]
        let talkScore: Float
    }

    /// The same made-up signal as tools/convert_model.py: a gliding tone that pulses, with a hum below it.
    private func signal(volume: Double = 1) -> [Float] {
        (0..<32_000).map { index in
            let time = Double(index) / 16_000
            let glide = sin(2 * .pi * (300 * time + 400 * time * time)) * (0.6 + 0.4 * sin(2 * .pi * 4 * time))
            return Float(volume * (0.3 * glide + 0.05 * sin(2 * .pi * 120 * time)))
        }
    }

    private func fixture() throws -> Fixture {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/features", withExtension: "json"))
        return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
    }

    func testMatchesTheFeaturesOfTheOriginalModel() throws {
        let fixture = try fixture()
        var stream = try LogMelStream()
        let patches = stream.append(signal())
        XCTAssertEqual(patches.count, fixture.patches)
        for (ours, theirs) in zip(try XCTUnwrap(patches.first), fixture.first) {
            XCTAssertEqual(ours, theirs, accuracy: 0.02)
        }
    }

    func testChunksAndVolumeMakeNoDifference() throws {
        var whole = try LogMelStream()
        var chunked = try LogMelStream()
        let expected = whole.append(signal())
        let soft = signal(volume: 0.0005)
        let patches = stride(from: 0, to: soft.count, by: 1_365).flatMap { start in
            chunked.append(Array(soft[start..<min(start + 1_365, soft.count)]))
        }
        XCTAssertEqual(patches.count, expected.count)
        for (ours, theirs) in zip(patches.joined(), expected.joined()) {
            XCTAssertEqual(ours, theirs, accuracy: 0.02)
        }
    }

    func testSilenceGivesNoPatch() throws {
        var stream = try LogMelStream()
        XCTAssertTrue(stream.append([Float](repeating: 0, count: 32_000)).isEmpty)
    }

    func testConvertedModelGivesTheOriginalScores() async throws {
        let package = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../../../RadioMixup/Resources/SpeechMusic.mlpackage").standardizedFileURL
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuOnly
        let compiled = try await MLModel.compileModel(at: package)
        let model = try MLModel(contentsOf: compiled, configuration: configuration)
        let fixture = try fixture()
        for (patch, score) in [(fixture.first, fixture.firstScore), (fixture.talk, fixture.talkScore)] {
            let input = MLMultiArray(MLShapedArray<Float>(scalars: patch, shape: [1, 68, 21]))
            let output = try await model.prediction(from: MLDictionaryFeatureProvider(dictionary: ["features": input]))
            let scores = try XCTUnwrap(output.featureValue(for: "probabilities")?.multiArrayValue)
            XCTAssertEqual(scores[0].floatValue, score, accuracy: 0.02)
        }
    }
}
