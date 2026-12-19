import Foundation

private let KEYS_URL = "https://keys.evervault.com"
private let API_URL = "https://api.evervault.com"

private let DEBUG_KEY = CageKey(
    ecdhP256Key: "Al1/Mo85D7t/XvC3I+YYpJvP+OsSyxIbSrhtDhg1SClQ",
    ecdhP256KeyUncompressed: "BF1/Mo85D7t/XvC3I+YYpJvP+OsSyxIbSrhtDhg1SClQ2xdoyGpXYrplO/f8AZ+7cGkUnMF3tzSfLC5Io8BuNyw=",
    isDebugMode: true,
    // TODO(P-384): A placeholder debug key. Nobody has its private key. Replace it with the backend's P-384 debug key
    // if debug values must be decryptable.
    ecdhP384Key: "AqNmYlO6AHK85mJdtUjnCAK/R1o2TlrhdV7TgcfNHRziOFaAle1rr6UR9io9ietfHw==",
    ecdhP384KeyUncompressed: "BKNmYlO6AHK85mJdtUjnCAK/R1o2TlrhdV7TgcfNHRziOFaAle1rr6UR9io9ietfHz3ZGBjURak8YHwqtct4xUq/WGOg+iJEXPd33g/6ij2oItiGBQukwg44vUUc36Aw0A=="
)

private let MAX_FILE_SIZE_IN_MB = 25

internal struct Config {
    var teamId: String
    var appId: String
    var encryption: EncryptionConfig
    var httpConfig: HttpConfig
    var debugKey: CageKey = DEBUG_KEY

    init(teamId: String, appId: String, configUrls: ConfigUrls, publicKey: String?, curve: Curve = .defaultCurve) {
        self.teamId = teamId
        self.appId = appId
        self.encryption = EncryptionConfig(publicKey: publicKey, curve: curve)
        self.httpConfig = HttpConfig(keysUrl: configUrls.keysUrl, apiUrl: configUrls.apiUrl)
    }

}

/// A struct that represents custom URLs for the Evervault iOS SDK configuration.
///
/// The `ConfigUrls` struct allows you to specify custom URLs for specific configuration options in the Evervault iOS SDK.
public struct ConfigUrls {
    /// The URL for the custom keys endpoint. Default is the Evervault keys URL.
    public var keysUrl: String = KEYS_URL
    public var apiUrl: String = API_URL
}

/// The elliptic curve that the SDK encrypts with. Set it with `CustomConfig.curve`. The default is ``p384``.
public enum Curve: String {
    /// NIST P-256 (secp256r1). Values have the version segment `QkTC`.
    case p256 = "P-256"
    /// NIST P-384 (secp384r1).
    case p384 = "P-384"

    /// The curve that the SDK uses when `CustomConfig.curve` is not set.
    public static let defaultCurve: Curve = .p384
}

// TODO(P-384): "TODOP384", the AAD version number 2 and the file version number 0x04 are placeholders until the
// backend defines the P-384 ciphertext format.
extension Curve {
    var evVersion: String {
        switch self {
        case .p256: return "QkTC" // NIST-P256 KDF with metadata and AADv2
        case .p384: return "TODOP384"
        }
    }

    var aadVersionNumber: Int {
        switch self {
        case .p256: return 1
        case .p384: return 2
        }
    }

    var fileVersionNumber: UInt8 {
        switch self {
        case .p256: return 0x03
        case .p384: return 0x04
        }
    }

    var constants: CurveConstants {
        switch self {
        case .p256: return p256CurveConstants
        case .p384: return p384CurveConstants
        }
    }
}

internal struct EncryptionConfig {
    var publicKey: String?
    var curve: Curve = .defaultCurve

    let cipherAlgorithm: String = "aes-256-gcm"
    let keyLength: Int = 32 // bytes
    let ivLength: Int = 12 // bytes
    let authTagLength: Int = 128 // bits
    let publicHash: String = "sha256"
    let maxFileSizeInMB: Int = MAX_FILE_SIZE_IN_MB
    let maxFileSizeInBytes: Int = MAX_FILE_SIZE_IN_MB * 1024 * 1024

    struct Header {
        let iss: String
        let version: Int
    }
}

internal struct HttpConfig {
    var keysUrl: String
    var apiUrl: String
}
