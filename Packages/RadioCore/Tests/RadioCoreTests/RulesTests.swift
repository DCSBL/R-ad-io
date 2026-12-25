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

    func testLeavesTheRadioOncePerStretchOfTalk() {
        var rules = SwitchRules()
        func advice(_ content: Content, _ time: Double) -> SwitchRules.Advice? {
            rules.advice(content: content, playing: .radio, talkSeconds: 20, time: time)
        }
        XCTAssertNil(advice(.talk, 0))
        XCTAssertNil(advice(.talk, 19))
        XCTAssertEqual(advice(.talk, 20), .leaveRadio)
        XCTAssertNil(advice(.talk, 60))
        XCTAssertNil(advice(.music, 70))
        XCTAssertNil(advice(.talk, 80))
        XCTAssertEqual(advice(.talk, 100), .leaveRadio)
    }

    func testReturnsWhenMusicLastsAndSoonerWhenOnlyTurnedDown() {
        for (source, seconds) in [(Source.playlist, Limits.musicBeforeReturn), (.quiet, Limits.musicBeforeLouder)] {
            var rules = SwitchRules()
            func advice(_ content: Content, _ time: Double) -> SwitchRules.Advice? {
                rules.advice(content: content, playing: source, talkSeconds: 20, time: time)
            }
            XCTAssertNil(advice(.talk, 0))
            XCTAssertNil(advice(.music, 10))
            XCTAssertNil(advice(.talk, 10 + seconds - 1))
            XCTAssertNil(advice(.music, 50))
            XCTAssertNil(advice(.music, 50 + seconds - 1))
            XCTAssertEqual(advice(.music, 50 + seconds), .returnToRadio)
        }
    }

    func testKeepsWhatAPersonChoseUntilTheRadioChanges() {
        var rules = SwitchRules()
        func advice(_ content: Content, _ source: Source, _ time: Double) -> SwitchRules.Advice? {
            rules.advice(content: content, playing: source, talkSeconds: 20, time: time)
        }
        // Sound back on during talk: not turned down again for the same talk.
        XCTAssertNil(advice(.talk, .quiet, 0))
        rules.sourceChanged()
        XCTAssertNil(advice(.talk, .radio, 100))
        // The playlist during music: stays, and only returns after the next talk.
        XCTAssertNil(advice(.music, .radio, 110))
        rules.sourceChanged()
        XCTAssertNil(advice(.music, .playlist, 200))
        XCTAssertNil(advice(.talk, .playlist, 210))
        XCTAssertNil(advice(.music, .playlist, 220))
        XCTAssertEqual(advice(.music, .playlist, 240), .returnToRadio)
    }

    func testReadsTheSongAsEveryStationSendsIt() throws {
        func track(_ text: String, _ name: String) throws -> Track? {
            Track(streamTitle: text, station: try XCTUnwrap(Station.builtIn.first { $0.name == name }))
        }
        let doors = try track("The Doors - Touch Me", "NPO Radio 2")
        XCTAssertEqual(doors?.artist, "The Doors")
        XCTAssertEqual(doors?.title, "Touch Me")
        let marley = try track("One Love  - BOB MARLEY & THE WAILERS", "Joe")
        XCTAssertEqual(marley?.artist, "BOB MARLEY & THE WAILERS")
        XCTAssertEqual(marley?.title, "One Love")
        XCTAssertNil(try track("NPO Radio 2 - NPO Radio 2 Top 2000 - NPO", "NPO Radio 2"))
        XCTAssertNil(try track("NPO FunX - FunX Vibes - NPO,FunX", "NPO FunX"))
        XCTAssertEqual(try track("'Bee Gees - Stayin' Alive'", "NPO Radio 5")?.title, "Stayin' Alive")
        XCTAssertNil(try track("", "KINK"))
        XCTAssertNil(try track("Alternative Rock Radio", "KINK"))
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
