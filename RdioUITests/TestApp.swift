import XCTest

/// The app as the tests drive it: in Dutch, and with the choices of an earlier test set back.
@MainActor
enum TestApp {
    static func launched(
        talkAction: String = "lower", spotify: Bool = false, keepChoices: Bool = false
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(nl)", "-AppleLocale", "nl_NL"]
        if !keepChoices {
            app.launchArguments += [
                "-usesSpotify", spotify ? "YES" : "NO", "-talkSeconds", "20", "-talkAction", talkAction,
            ]
        }
        app.launch()
        XCTAssertTrue(app.buttons["Speel"].waitForExistence(timeout: 30))
        return app
    }
}

@MainActor
extension XCUIApplication {
    /// Closes the screen with this title and waits until it is gone, because a tap during the animation gets lost.
    func closeSheet(_ title: String) {
        let bar = navigationBars[title]
        XCTAssertTrue(bar.exists, debugDescription)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), debugDescription)
    }

    /// Opens the playlists. iOS asks for Apple Music the first time.
    func openPlaylists() {
        buttons.matching(NSPredicate(format: "label BEGINSWITH 'Afspeellijst'")).firstMatch.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.element(boundBy: 1)
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    /// Opens the Detectie screen and turns on the Spotify experiment.
    func turnOnSpotify() {
        buttons["Detectie"].tap()
        let spotify = switches["Spotify"]
        XCTAssertTrue(navigationBars["Detectie"].waitForExistence(timeout: 5), debugDescription)
        XCTAssertTrue(spotify.waitForExistence(timeout: 5), debugDescription)
        XCTAssertEqual(spotify.value as? String, "0")
        spotify.waitUntilStill()
        // The row is one switch for the test, but only its right end reacts.
        spotify.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let isOn = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: spotify)
        XCTAssertEqual(XCTWaiter.wait(for: [isOn], timeout: 5), .completed, debugDescription)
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
