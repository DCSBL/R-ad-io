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
        let app = TestApp.launched()
        keep("1-start-\(look)")

        app.buttons["Voeg zender toe"].tap()
        XCTAssertTrue(app.buttons["Bewaar"].waitForExistence(timeout: 5))
        keep("2-add-station-\(look)")
        app.closeSheet("Voeg zender toe")

        app.turnOnSpotify()
        keep("3-detection-\(look)")
        app.closeSheet("Detectie")

        // The real station, so what the status says in these pictures depends on the network. That is not checked.
        app.buttons["Speel"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        let connecting = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Verbinden'"))
        _ = connecting.firstMatch.waitForNonExistence(timeout: 20)
        keep("4-playing-\(look)")
        app.buttons["Zet zachter"].tap()
        XCTAssertTrue(app.buttons["Zet geluid terug"].waitForExistence(timeout: 5))
        keep("5-lowered-\(look)")
        app.buttons["Stop"].tap()

        let withPlaylist = TestApp.launched(talkAction: "playlist", spotify: true)
        keep("6-playlist-\(look)")
        withPlaylist.openPlaylists()
        XCTAssertTrue(withPlaylist.buttons["Spotify"].waitForExistence(timeout: 5))
        withPlaylist.buttons["Spotify"].tap()
        XCTAssertTrue(withPlaylist.buttons["Kopieer"].waitForExistence(timeout: 5))
        keep("7-spotify-\(look)")
    }

    private func keep(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }
}
