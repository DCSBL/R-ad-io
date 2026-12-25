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

    /// 70 minutes of the Top 2000 on 25 December 2026 from 06:26:48, measured with tools/measure_station.py: titles and
    /// scores only. Six breaks: five of a presenter, one of eleven minutes with ads and news.
    private func quietPeriods(for kinds: Set<TalkKind>) throws -> [(Double, Double)] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/radio2-hour", withExtension: "json"))
        let hour = try JSONDecoder().decode(Hour.self, from: Data(contentsOf: url))
        var (judge, rules, loudness) = (ContentJudge(), SwitchRules(), Loudness.full)
        var titles = hour.titles[...]
        var periods: [(Double, Double)] = []
        for (index, score) in hour.scores.enumerated() {
            let time = Double(index) * LogMelStream.secondsPerPatch
            while let title = titles.first, title.time <= time {
                judge.add(StreamTitle(title.text, station: radio2), of: radio2)
                titles.removeFirst()
            }
            judge.add(score)
            let advice = rules.advice(
                content: judge.content, now: loudness, quietFor: kinds, talkSeconds: 10, time: time,
                minuteOfHour: (26.8 + time / 60).truncatingRemainder(dividingBy: 60)
            )
            guard let advice else { continue }
            loudness = advice
            if advice == .quiet { periods.append((time, 0)) } else { periods[periods.count - 1].1 = time }
        }
        return periods
    }

    private func check(_ periods: [(Double, Double)], _ expected: [(Double, Double)]) {
        XCTAssertEqual(periods.count, expected.count)
        for (period, real) in zip(periods, expected) {
            XCTAssertEqual(period.0, real.0, accuracy: 2)
            XCTAssertEqual(period.1, real.1, accuracy: 2)
        }
    }

    func testFindsTheSixBreaksInARealHour() throws {
        let presenter: [(Double, Double)] = [(16, 61), (989, 1043), (2637, 2690), (3605, 3649), (4088, 4137)]
        let adsAndNews: [(Double, Double)] = [(1754, 2406)]
        check(try quietPeriods(for: [.presenter]), presenter)
        check(try quietPeriods(for: [.adsAndNews]), adsAndNews)
        check(
            try quietPeriods(for: [.presenter, .adsAndNews]),
            (presenter + adsAndNews).sorted { $0.0 < $1.0 }
        )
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
