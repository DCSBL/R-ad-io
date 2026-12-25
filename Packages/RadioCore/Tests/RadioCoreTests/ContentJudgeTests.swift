import Foundation
import RadioCore
import XCTest

final class ContentJudgeTests: XCTestCase {
    private struct Hour: Decodable {
        struct Title: Decodable {
            let time: Double
            let text: String
        }

        let titles: [Title]
        let scores: [Float]
    }

    private let radio2 = Station.builtIn[0]

    /// 70 minutes of the Top 2000 on 25 December 2026, measured with tools/measure_station.py: titles and scores only.
    /// It holds six real breaks, one of them eleven minutes of ads and news, and short jingles between songs.
    func testFindsTheSixBreaksInARealHour() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/radio2-hour", withExtension: "json"))
        let hour = try JSONDecoder().decode(Hour.self, from: Data(contentsOf: url))
        var (judge, rules, playing) = (ContentJudge(), SwitchRules(), Source.radio)
        var titles = hour.titles[...]
        var (quiet, loud): ([Double], [Double]) = ([], [])
        for (index, score) in hour.scores.enumerated() {
            let time = Double(index) * LogMelStream.secondsPerPatch
            while let title = titles.first, title.time <= time {
                judge.add(StreamTitle(title.text, station: radio2), of: radio2)
                titles.removeFirst()
            }
            judge.add(score)
            switch rules.advice(content: judge.content, playing: playing, talkSeconds: 10, time: time) {
            case .leaveRadio:
                playing = .quiet
                quiet.append(time)
            case .returnToRadio:
                playing = .radio
                loud.append(time)
            case nil:
                break
            }
        }
        let expected: [(Double, Double)] = [
            (16, 61), (989, 1043), (1754, 2406), (2637, 2690), (3605, 3649), (4088, 4137),
        ]
        XCTAssertEqual(quiet.count, expected.count)
        XCTAssertEqual(loud.count, expected.count)
        for ((from, to), real) in zip(zip(quiet, loud), expected) {
            XCTAssertEqual(from, real.0, accuracy: 2)
            XCTAssertEqual(to, real.1, accuracy: 2)
        }
    }

    func testNetworkOverrulesATitleThatIsStuck() {
        for (title, score, stuck, real) in [
            ("Coldplay - Yellow", Float(1), Content.music, Content.talk),
            ("NPO Radio 2 - NPO Radio 2 Top 2000 - NPO", Float(0), Content.talk, Content.music),
        ] {
            var judge = ContentJudge()
            judge.add(StreamTitle(title, station: radio2), of: radio2)
            for _ in 0..<40 { judge.add(score) }
            XCTAssertEqual(judge.content, stuck)
            for _ in 0..<40 { judge.add(score) }
            XCTAssertEqual(judge.content, real)
        }
    }

    func testOnlyTheNetworkCountsForAStationWithoutProgrammes() throws {
        let sky = try XCTUnwrap(Station.builtIn.first { $0.name == "Sky Radio" })
        var judge = ContentJudge()
        judge.add(StreamTitle("Wham! - Last Christmas", station: sky), of: sky)
        for _ in 0..<30 { judge.add(1) }
        XCTAssertEqual(judge.content, .talk)
    }
}
