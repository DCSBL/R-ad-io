import Foundation
@testable import RadioCore
import XCTest

final class SpotifyTests: XCTestCase {
    private let id = "0123456789abcdef0123456789abcdef"

    func testChallengeMatchesTheExampleOfTheStandard() {
        // RFC 7636, appendix B.
        let login = SpotifyLogin(clientID: id, verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk", state: "s")
        XCTAssertEqual(login.challenge, "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    func testEveryLoginIsDifferent() {
        let (first, second) = (SpotifyLogin(clientID: id), SpotifyLogin(clientID: id))
        XCTAssertNotEqual(first.verifier, second.verifier)
        XCTAssertNotEqual(first.state, second.state)
        XCTAssertEqual(first.verifier.count, 64)
    }

    func testTakesTheCodeOnlyFromItsOwnLogin() throws {
        let login = SpotifyLogin(clientID: id, verifier: "v", state: "mine")
        let good = URL(string: "radio-mixup-login://callback?code=abc&state=mine")!
        XCTAssertEqual(try login.code(from: good), "abc")
        for bad in ["code=abc&state=other", "code=abc", "error=access_denied&state=mine"] {
            XCTAssertThrowsError(try login.code(from: URL(string: "radio-mixup-login://callback?\(bad)")!))
        }
    }

    func testCleansAPastedClientID() throws {
        XCTAssertEqual(try SpotifyLogin.cleaned(clientID: " Client ID: \(id.uppercased())\n"), id)
        XCTAssertThrowsError(try SpotifyLogin.cleaned(clientID: "0123"))
        XCTAssertThrowsError(try SpotifyLogin.cleaned(clientID: String(id.dropLast()) + "z"))
    }

    func testPlaysOnThePhoneAndNotOnASpeaker() throws {
        let json = """
        [{"id":"speaker","is_active":true,"is_restricted":false,"type":"Speaker"},
         {"id":null,"is_active":true,"is_restricted":false,"type":"Smartphone"},
         {"id":"locked","is_active":true,"is_restricted":true,"type":"Smartphone"},
         {"id":"old","is_active":false,"is_restricted":false,"type":"Smartphone"},
         {"id":"mine","is_active":true,"is_restricted":false,"type":"smartphone"}]
        """
        let devices = try JSONDecoder().decode([SpotifyDevice].self, from: Data(json.utf8))
        XCTAssertEqual(SpotifyDevice.phone(in: devices)?.id, "mine")
        XCTAssertNil(SpotifyDevice.phone(in: Array(devices.prefix(3))))
    }
}
