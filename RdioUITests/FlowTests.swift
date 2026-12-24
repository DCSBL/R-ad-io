import XCTest

/// What a person does in the app. None of these need the network.
@MainActor
final class FlowTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testAddsAndRemovesAStation() {
        let app = TestApp.launched()
        app.buttons["Voeg zender toe"].tap()
        let name = app.textFields["Hoe heet de zender?"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Testzender")
        let address = app.textFields["Adres van de stream"]
        address.tap()
        address.typeText("http://stream.example.nl/live.mp3")
        app.buttons["Bewaar"].tap()
        let onlySecure = app.staticTexts.containing(text: "alleen adressen die met https beginnen")
        XCTAssertTrue(onlySecure.waitForExistence(timeout: 5))

        address.tap()
        address.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40))
        address.typeText("stream.example.nl/live.mp3")
        app.buttons["Bewaar"].tap()
        let station = app.buttons["Testzender"]
        XCTAssertTrue(station.waitForExistence(timeout: 5))
        XCTAssertTrue(station.isSelected)

        station.swipeLeft()
        app.buttons["Haal weg"].tap()
        XCTAssertTrue(station.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["NPO Radio 2"].isSelected)
    }

    func testStartsAndStopsTheRadio() {
        let app = TestApp.launched()
        app.buttons["Speel"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.buttons["Speel"].waitForExistence(timeout: 5))
    }

    func testRemembersAfterHowMuchTalk() {
        var app = TestApp.launched(keepChoices: true)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Na'")).firstMatch.tap()
        XCTAssertTrue(app.buttons["45 seconden"].waitForExistence(timeout: 5))
        app.buttons["45 seconden"].tap()
        XCTAssertTrue(app.descendants(matching: .any).containing(text: "45 seconden").waitForExistence(timeout: 5))
        app.terminate()
        app = TestApp.launched(keepChoices: true)
        XCTAssertTrue(app.descendants(matching: .any).containing(text: "45 seconden").waitForExistence(timeout: 5))
    }

    func testTurnsTheRadioDownAndBack() {
        for (action, button) in [("lower", "Zet zachter"), ("mute", "Zet stil")] {
            let app = TestApp.launched(talkAction: action)
            XCTAssertFalse(app.buttons[button].exists)
            app.buttons["Speel"].tap()
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 5))
            app.buttons[button].tap()
            XCTAssertTrue(app.buttons["Zet geluid terug"].waitForExistence(timeout: 5))
            app.buttons["Zet geluid terug"].tap()
            XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 5))
        }
    }

    func testSpotifyIsHiddenUntilTheExperimentIsOn() {
        let app = TestApp.launched(talkAction: "playlist")
        app.openPlaylists()
        XCTAssertTrue(app.navigationBars["Afspeellijsten"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Spotify"].exists)
        app.closeSheet("Afspeellijsten")

        app.turnOnSpotify()
        app.closeSheet("Detectie")
        app.openPlaylists()
        XCTAssertTrue(app.buttons["Spotify"].waitForExistence(timeout: 5))
        app.buttons["Spotify"].tap()
        let connect = app.buttons["Koppel Spotify"]
        for _ in 0..<3 where !connect.isHittable { app.swipeUp() }
        connect.tap()
        XCTAssertTrue(app.staticTexts.containing(text: "Dit is geen Client ID").waitForExistence(timeout: 5))
    }
}

@MainActor
private extension XCUIElementQuery {
    /// The first element with this text somewhere in its label or value.
    func containing(text: String) -> XCUIElement {
        matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }
}
