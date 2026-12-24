import RadioCore
import XCTest

final class RulesTests: XCTestCase {
    func testMeterWaitsForEnoughScores() {
        var meter = TalkMeter()
        for _ in 1..<Limits.scoresPerJudgement { meter.add(1) }
        XCTAssertEqual(meter.content, .unknown)
        meter.add(1)
        XCTAssertEqual(meter.content, .talk)
    }

    func testMeterStaysOnTalkInTheGap() {
        var meter = TalkMeter()
        for _ in 0..<30 { meter.add(1) }
        for _ in 0..<30 { meter.add(0.3) }
        XCTAssertEqual(meter.content, .talk)
        for _ in 0..<30 { meter.add(0) }
        XCTAssertEqual(meter.content, .music)
        for _ in 0..<30 { meter.add(0.3) }
        XCTAssertEqual(meter.content, .music)
    }

    func testAdvisesThePlaylistOncePerStretchOfTalk() {
        var rules = SwitchRules()
        XCTAssertNil(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 0))
        XCTAssertNil(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 19))
        XCTAssertEqual(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 20), .playlist)
        XCTAssertNil(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 60))
        XCTAssertNil(rules.advice(content: .music, playing: .radio, talkSeconds: 20, time: 70))
        XCTAssertNil(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 80))
        XCTAssertEqual(rules.advice(content: .talk, playing: .radio, talkSeconds: 20, time: 100), .playlist)
    }

    func testReturnsToTheRadioWhenMusicLasts() {
        var rules = SwitchRules()
        _ = rules.advice(content: .talk, playing: .playlist, talkSeconds: 20, time: 0)
        XCTAssertNil(rules.advice(content: .music, playing: .playlist, talkSeconds: 20, time: 5))
        XCTAssertNil(rules.advice(content: .talk, playing: .playlist, talkSeconds: 20, time: 10))
        XCTAssertNil(rules.advice(content: .music, playing: .playlist, talkSeconds: 20, time: 15))
        XCTAssertEqual(rules.advice(content: .music, playing: .playlist, talkSeconds: 20, time: 27), .radio)
    }

    func testChoosingThePlaylistDuringMusicCountsFromThatMoment() {
        var rules = SwitchRules()
        _ = rules.advice(content: .music, playing: .radio, talkSeconds: 20, time: 0)
        rules.sourceChanged(time: 100)
        XCTAssertNil(rules.advice(content: .music, playing: .playlist, talkSeconds: 20, time: 101))
    }

    func testCleansAPastedAddress() throws {
        let station = try Station.cleaned(name: " Kink ", address: " url: stream.example.nl/kink.mp3\n")
        XCTAssertEqual(station.name, "Kink")
        XCTAssertEqual(station.url.absoluteString, "https://stream.example.nl/kink.mp3")
    }

    func testRefusesWhatCannotPlay() {
        let cases: [(String, String, Station.Problem)] = [
            ("", "https://a.nl/b", .noName),
            (String(repeating: "a", count: 61), "https://a.nl/b", .nameTooLong),
            ("A", "", .noAddress),
            ("A", "radio", .noAddress),
            ("A", "http://a.nl/b", .notSecure),
            ("A", "https://a.nl/b.m3u8", .playlistFile),
        ]
        for (name, address, problem) in cases {
            XCTAssertThrowsError(try Station.cleaned(name: name, address: address)) {
                XCTAssertEqual($0 as? Station.Problem, problem)
            }
        }
    }
}
