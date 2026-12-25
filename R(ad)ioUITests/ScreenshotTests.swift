import XCTest

/// Keeps a picture of every screen, light and dark.
@MainActor
final class ScreenshotTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testLight() {
        walk("light")
    }

    func testDark() {
        walk("dark")
    }

    private func walk(_ look: String) {
        let app = TestApp.launched(dark: look == "dark")
        keep("1-start-\(look)")

        app.buttons["Voeg zender toe"].tap()
        XCTAssertTrue(app.buttons["Bewaar"].waitForExistence(timeout: 5))
        keep("2-add-station-\(look)")
        app.closeSheet("Voeg zender toe")

        app.openSettings()
        keep("3-settings-\(look)")
        app.buttons["Debug"].tap()
        XCTAssertTrue(app.navigationBars["Debug"].waitForExistence(timeout: 5))
        keep("4-debug-\(look)")
        app.navigationBars["Debug"].buttons["Instellingen"].tap()
        XCTAssertTrue(app.navigationBars["Instellingen"].waitForExistence(timeout: 5))
        app.closeSheet("Instellingen")

        // The real station, so what the plane says in these pictures depends on the network. That is not checked.
        // This one plays long pieces, so there is nearly always music.
        app.buttons["NPO Klassiek"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        let connecting = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '(verbinden)'"))
        _ = connecting.firstMatch.waitForNonExistence(timeout: 20)
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "title")], timeout: 5)
        keep("5-playing-\(look)")
        app.buttons["Zet zachter"].tap()
        XCTAssertTrue(app.buttons["Zet geluid terug"].waitForExistence(timeout: 5))
        keep("6-lowered-\(look)")
        app.buttons["Stop"].tap()
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
