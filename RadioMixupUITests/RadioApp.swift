import XCTest

/// The app as the tests drive it: in Dutch, and with the choices of an earlier test set back.
@MainActor
enum RadioApp {
    static func launched(keepChoices: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(nl)", "-AppleLocale", "nl_NL"]
        if !keepChoices { app.launchArguments += ["-usesSpotify", "NO", "-talkSeconds", "20"] }
        app.launch()
        XCTAssertTrue(app.buttons["Speel"].waitForExistence(timeout: 30))
        return app
    }
}

@MainActor
extension XCUIApplication {
    func closeSheet() {
        navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// Opens the playlists. iOS asks for Apple Music the first time.
    func openPlaylists() {
        buttons.matching(NSPredicate(format: "label BEGINSWITH 'Afspeellijst'")).firstMatch.tap()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.element(boundBy: 1)
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    /// Turns on the Spotify experiment and closes the screen again.
    func turnOnSpotify() {
        buttons["Detectie"].tap()
        let spotify = switches["Spotify"]
        XCTAssertTrue(spotify.waitForExistence(timeout: 5))
        XCTAssertEqual(spotify.value as? String, "0")
        // The row is one switch for the test, but only its right end reacts.
        spotify.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let isOn = expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: spotify)
        XCTAssertEqual(XCTWaiter.wait(for: [isOn], timeout: 5), .completed)
    }

    private func expectation(for predicate: NSPredicate, evaluatedWith object: Any) -> XCTestExpectation {
        XCTNSPredicateExpectation(predicate: predicate, object: object)
    }
}
