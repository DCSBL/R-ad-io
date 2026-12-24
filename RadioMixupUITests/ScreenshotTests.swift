import XCTest

/// Keeps a picture of every screen, light and dark.
@MainActor
final class ScreenshotTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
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
        let app = RadioApp.launched()
        keep("1-start-\(look)")

        app.buttons["Voeg zender toe"].tap()
        XCTAssertTrue(app.buttons["Bewaar"].waitForExistence(timeout: 5))
        keep("2-add-station-\(look)")
        app.closeSheet("Voeg zender toe")

        app.turnOnSpotify()
        keep("3-detection-\(look)")
        app.closeSheet("Detectie")

        app.openPlaylists()
        XCTAssertTrue(app.buttons["Spotify"].waitForExistence(timeout: 5))
        app.buttons["Spotify"].tap()
        XCTAssertTrue(app.buttons["Kopieer"].waitForExistence(timeout: 5))
        keep("4-spotify-\(look)")
        app.closeSheet("Afspeellijsten")

        // The real station, so what the status says in this picture depends on the network. That is not checked.
        app.buttons["Speel"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        let connecting = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Verbinden'"))
        _ = connecting.firstMatch.waitForNonExistence(timeout: 20)
        keep("5-playing-\(look)")
        app.buttons["Stop"].tap()
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
