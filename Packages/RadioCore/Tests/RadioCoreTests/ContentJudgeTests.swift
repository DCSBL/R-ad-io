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

    private func station(_ name: String) throws -> Station {
        try XCTUnwrap(Station.builtIn.first { $0.name == name })
    }

    /// When the radio is quiet in a measured piece of radio. The files hold titles and scores only, no sound.
    private func quietPeriods(_ file: String, _ station: Station, titles useTitles: Bool = true) throws
        -> [(Double, Double)] {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures/\(file)", withExtension: "json"))
        let hour = try JSONDecoder().decode(Hour.self, from: Data(contentsOf: url))
        var (judge, rules, loudness) = (ContentJudge(), SwitchRules(), Loudness.full)
        var titles = useTitles ? hour.titles[...] : []
        var periods: [(Double, Double)] = []
        for (index, score) in hour.scores.enumerated() {
            let time = Double(index) * LogMelStream.secondsPerPatch
            while let title = titles.first, title.time <= time {
                judge.add(StreamTitle(title.text, station: station), of: station)
                titles.removeFirst()
            }
            judge.add(score)
            guard let advice = rules.advice(content: judge.content, now: loudness, talkSeconds: 10, time: time)
            else { continue }
            loudness = advice
            if advice == .quiet { periods.append((time, 0)) } else { periods[periods.count - 1].1 = time }
        }
        return periods
    }

    /// 70 minutes of the Top 2000: five breaks of a presenter and one of eleven minutes with ads and news.
    func testFindsTheSixBreaksInARealHour() throws {
        let breaks = [(16, 61), (989, 1043), (1754, 2406), (2637, 2690), (3605, 3649), (4088, 4137)]
        let periods = try quietPeriods("radio2-hour", radio2)
        XCTAssertEqual(periods.count, breaks.count)
        for (period, real) in zip(periods, breaks) {
            XCTAssertEqual(period.0, Double(real.0), accuracy: 2)
            XCTAssertEqual(period.1, Double(real.1), accuracy: 2)
        }
    }

    /// Ads, news and ads again on Sky Radio, which takes its title away for the whole block.
    func testAnEmptyTitleHoldsABlockTogether() throws {
        let sky = try station("Sky Radio")
        XCTAssertEqual(try quietPeriods("sky-block", sky).count, 1)
        XCTAssertGreaterThan(try quietPeriods("sky-block", sky, titles: false).count, 1)
    }

    func testKnowsHowEveryStationSaysThereIsNoMusic() throws {
        for (name, title, expected) in [
            ("Joe", "Ad break", StreamTitle.noMusic), ("Joe", "JOE nieuws", .noMusic), ("Joe", "", .empty),
            ("Radio 538", "", .noMusic), ("Sky Radio", "", .noMusic), ("KINK", "", .noMusic),
            ("NPO 3FM", "NPO 3FM - 3FM Top Serious Request - KRO-NCRV", .noMusic), ("NPO 3FM", "", .empty),
            ("100% NL", "", .empty),
        ] {
            XCTAssertEqual(StreamTitle(title, station: try station(name)), expected, "\(name): \(title)")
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

    func testASongDoesNotHideTalkOnAStationThatLeavesItThere() throws {
        let sky = try station("Sky Radio")
        var judge = ContentJudge()
        judge.add(StreamTitle("Wham! - Last Christmas", station: sky), of: sky)
        for _ in 0..<30 { judge.add(1) }
        XCTAssertEqual(judge.content, .talk)
    }
}
