import XCTest

/// Walks through the app as a person does and keeps a picture of every screen, light and dark.
@MainActor
final class ScreenshotTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages", "(nl)", "-AppleLocale", "nl_NL"]
    }

    func testLight() {
        XCUIDevice.shared.appearance = .light
        walk("light")
    }

    func testDark() {
        XCUIDevice.shared.appearance = .dark
        walk("dark")
    }

    private func walk(_ look: String) {
        app.launch()
        XCTAssertTrue(app.buttons["Speel"].waitForExistence(timeout: 20))
        keep("1-start-\(look)")

        app.buttons["Voeg zender toe"].tap()
        XCTAssertTrue(app.buttons["Bewaar"].waitForExistence(timeout: 5))
        app.buttons["Bewaar"].tap()
        XCTAssertTrue(app.staticTexts["Geef de zender een naam."].waitForExistence(timeout: 5))
        keep("2-add-station-\(look)")
        close()

        app.buttons["Detectie"].tap()
        let spotify = app.switches["Spotify"]
        XCTAssertTrue(spotify.waitForExistence(timeout: 5))
        if spotify.value as? String == "0" {
            // The row is one switch for the test, but only its right end reacts.
            spotify.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
        keep("3-detection-\(look)")
        close()

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Afspeellijst'")).firstMatch.tap()
        // iOS asks for Apple Music the first time.
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.element(boundBy: 1)
        if allow.waitForExistence(timeout: 5) { allow.tap() }
        let service = app.buttons["Spotify"]
        XCTAssertTrue(service.waitForExistence(timeout: 5))
        service.tap()
        XCTAssertTrue(app.buttons["Kopieer"].waitForExistence(timeout: 5))
        keep("4-spotify-\(look)")
        close()

        // The real station, so this picture depends on the network. Only the button is checked.
        app.buttons["Speel"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        let heard = NSPredicate(format: "label CONTAINS 'Luistert mee'")
        _ = app.descendants(matching: .any).matching(heard).firstMatch.waitForExistence(timeout: 20)
        keep("5-playing-\(look)")
        app.buttons["Stop"].tap()
    }

    private func close() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: app.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
