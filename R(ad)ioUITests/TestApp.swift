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
            app.launchArguments += ["-talkSeconds", "20", "-talkAction", talkAction]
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
}
