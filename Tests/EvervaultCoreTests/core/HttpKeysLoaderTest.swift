import XCTest

@testable import EvervaultCore

final class HttpKeysLoaderTest: XCTestCase {

    func testLoadKeys() async throws {
        let http = Http(config: HttpConfig(
            keysUrl: ConfigUrls().keysUrl, apiUrl: ConfigUrls().apiUrl),
             teamId: ProcessInfo.processInfo.environment["VITE_EV_TEAM_UUID"]!,
             appId: ProcessInfo.processInfo.environment["VITE_EV_APP_UUID"]!,
             context: "default"
        )
        let cageKey = try await http.loadKeys()

        let p256Key = try CageKey(publicKey: XCTUnwrap(cageKey.ecdhP256KeyUncompressed), isDebugMode: cageKey.isDebugMode)
        XCTAssertEqual(cageKey.ecdhP256Key, p256Key.ecdhP256Key)

        let p384Key = try CageKey(publicKey: XCTUnwrap(cageKey.ecdhP384KeyUncompressed), isDebugMode: cageKey.isDebugMode)
        XCTAssertEqual(cageKey.ecdhP384Key, p384Key.ecdhP384Key)
    }
}
