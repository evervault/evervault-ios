import XCTest

// Not `@testable`: these tests compile only if apps can use the API.
import EvervaultCore

final class CustomConfigTest: XCTestCase {

    func testAppsCanCreateACustomConfig() {
        let config = CustomConfig(
            isDebugMode: true,
            urls: ConfigUrls(keysUrl: "https://keys.example.com", apiUrl: "https://api.example.com"),
            publicKey: "PUBLIC_KEY"
        )
        XCTAssertEqual(config.isDebugMode, true)
        XCTAssertEqual(config.urls?.keysUrl, "https://keys.example.com")
        XCTAssertEqual(config.urls?.apiUrl, "https://api.example.com")
        XCTAssertEqual(config.publicKey, "PUBLIC_KEY")
    }

    func testOmittedValuesUseTheDefaults() {
        let config = CustomConfig()
        XCTAssertNil(config.isDebugMode)
        XCTAssertNil(config.urls)
        XCTAssertNil(config.publicKey)

        let urls = ConfigUrls(keysUrl: "https://keys.example.com")
        XCTAssertEqual(urls.keysUrl, "https://keys.example.com")
        XCTAssertEqual(urls.apiUrl, "https://api.evervault.com")
        XCTAssertEqual(ConfigUrls().keysUrl, "https://keys.evervault.com")
    }
}
