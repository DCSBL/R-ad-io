import XCTest

/// The app as the tests drive it: in Dutch, and with the choices of an earlier test set back.
@MainActor
enum TestApp {
    static func launched(
        talkAction: String = "lower", keepChoices: Bool = false, dark: Bool = false
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(nl)", "-AppleLocale", "nl_NL"]
        app.launchArguments += ["-testLook", dark ? "dark" : "light"]
        if !keepChoices {
            app.launchArguments += [
                "-quietForAdsAndNews", "YES", "-quietForPresenter", "YES", "-talkSeconds", "20", "-talkAction", talkAction,
            ]
        }
        app.launch()
        XCTAssertTrue(app.buttons["Speel"].waitForExistence(timeout: 30))
        return app
    }
}

@MainActor
extension XCUIApplication {
    func openSettings() {
        buttons["Instellingen"].tap()
        XCTAssertTrue(navigationBars["Instellingen"].waitForExistence(timeout: 5), debugDescription)
    }

    /// Closes the screen with this title and waits until it is gone, because a tap during the animation gets lost.
    func closeSheet(_ title: String) {
        let bar = navigationBars[title]
        XCTAssertTrue(bar.exists, debugDescription)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), debugDescription)
    }

    /// Flips a switch and waits until it shows its new value, which it returns.
    @discardableResult
    func flip(_ name: String) -> String {
        let row = switches[name]
        XCTAssertTrue(row.waitForExistence(timeout: 5), debugDescription)
        let value = row.value as? String == "1" ? "0" : "1"
        row.waitUntilStill()
        // The row is one switch for the test, but only its right end reacts.
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let changed = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: row)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed, debugDescription)
        return value
    }

    private func expectation(for predicate: NSPredicate, evaluatedWith object: Any) -> XCTestExpectation {
        XCTNSPredicateExpectation(predicate: predicate, object: object)
    }
}

@MainActor
private extension XCUIElement {
    /// A tap at a place misses while the screen still slides in.
    func waitUntilStill() {
        var last = CGRect.null
        for _ in 0..<20 where last != frame {
            last = frame
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "still")], timeout: 0.3)
        }
    }
}
