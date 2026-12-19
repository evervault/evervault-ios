import XCTest

@testable import EvervaultCore

final class HttpKeysLoaderTest: XCTestCase {

    func testLoadKeys() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard let teamId = environment["VITE_EV_TEAM_UUID"], let appId = environment["VITE_EV_APP_UUID"] else {
            throw XCTSkip("Set VITE_EV_TEAM_UUID and VITE_EV_APP_UUID to run the tests that load keys")
        }
        let http = Http(config: HttpConfig(
            keysUrl: ConfigUrls().keysUrl, apiUrl: ConfigUrls().apiUrl),
             teamId: teamId,
             appId: appId,
             context: "default"
        )
        let cageKey = try await http.loadKeys()

        XCTAssertEqual(cageKey, CageKey(publicKey: cageKey.ecdhP256KeyUncompressed, isDebugMode: cageKey.isDebugMode))
    }
}
