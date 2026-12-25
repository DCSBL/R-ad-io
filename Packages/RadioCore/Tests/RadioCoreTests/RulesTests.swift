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

    /// Feeds the rules one moment. Half past the hour unless told otherwise.
    private func advice(
        _ rules: inout SwitchRules, _ content: Content, _ loudness: Loudness, _ time: Double,
        for kinds: Set<TalkKind> = [.adsAndNews, .presenter], minute: Double = 30
    ) -> Loudness? {
        rules.advice(
            content: content, now: loudness, quietFor: kinds, talkSeconds: 20, time: time, minuteOfHour: minute
        )
    }

    func testGoesQuietDuringTalkAndComesBackWithMusic() {
        var rules = SwitchRules()
        XCTAssertNil(advice(&rules, .talk, .full, 0))
        XCTAssertNil(advice(&rules, .talk, .full, 19))
        XCTAssertEqual(advice(&rules, .talk, .full, 20), .quiet)
        XCTAssertNil(advice(&rules, .talk, .quiet, 60))
        XCTAssertNil(advice(&rules, .music, .quiet, 70))
        XCTAssertNil(advice(&rules, .music, .quiet, 72))
        XCTAssertEqual(advice(&rules, .music, .quiet, 73), .full)
        XCTAssertNil(advice(&rules, .music, .full, 80))
    }

    func testKeepsWhatAPersonChoseUntilTheRadioChanges() {
        var rules = SwitchRules()
        XCTAssertNil(advice(&rules, .talk, .quiet, 0))
        rules.personChose()
        XCTAssertNil(advice(&rules, .talk, .full, 100))
        XCTAssertNil(advice(&rules, .music, .full, 110))
        rules.personChose()
        XCTAssertNil(advice(&rules, .music, .quiet, 200))
        XCTAssertNil(advice(&rules, .talk, .quiet, 210))
        XCTAssertNil(advice(&rules, .music, .quiet, 220))
        XCTAssertEqual(advice(&rules, .music, .quiet, 223), .full)
    }

    func testOnlyAdsAndNewsLeavesPresentersAlone() {
        var rules = SwitchRules()
        XCTAssertNil(advice(&rules, .talk, .full, 0, for: [.adsAndNews]))
        XCTAssertNil(advice(&rules, .talk, .full, 89, for: [.adsAndNews]))
        XCTAssertEqual(advice(&rules, .talk, .full, 90, for: [.adsAndNews]), .quiet)

        for minute in [54.0, 59.9, 0, 6.9] {
            var rules = SwitchRules()
            XCTAssertNil(advice(&rules, .talk, .full, 0, for: [.adsAndNews], minute: minute))
            XCTAssertEqual(advice(&rules, .talk, .full, 20, for: [.adsAndNews], minute: minute), .quiet)
        }
    }

    func testOnlyPresentersComesBackForAdsAndNews() {
        var rules = SwitchRules()
        XCTAssertNil(advice(&rules, .talk, .full, 0, for: [.presenter]))
        XCTAssertEqual(advice(&rules, .talk, .full, 20, for: [.presenter]), .quiet)
        XCTAssertEqual(advice(&rules, .talk, .quiet, 90, for: [.presenter]), .full)
        XCTAssertNil(advice(&rules, .talk, .full, 200, for: [.presenter]))
    }

    func testNothingChosenDoesNothing() {
        var rules = SwitchRules()
        XCTAssertNil(advice(&rules, .talk, .full, 0, for: []))
        XCTAssertNil(advice(&rules, .talk, .full, 500, for: []))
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
