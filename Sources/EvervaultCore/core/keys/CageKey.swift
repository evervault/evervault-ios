import Foundation

internal struct CageKey: Equatable {
    let ecdhP256Key: String?
    let ecdhP256KeyUncompressed: String?
    let isDebugMode: Bool
    let ecdhP384Key: String?
    let ecdhP384KeyUncompressed: String?

    init(ecdhP256Key: String?, ecdhP256KeyUncompressed: String?, isDebugMode: Bool = false, ecdhP384Key: String? = nil, ecdhP384KeyUncompressed: String? = nil) {
        self.ecdhP256Key = ecdhP256Key
        self.ecdhP256KeyUncompressed = ecdhP256KeyUncompressed
        self.isDebugMode = isDebugMode
        self.ecdhP384Key = ecdhP384Key
        self.ecdhP384KeyUncompressed = ecdhP384KeyUncompressed
    }

    /// Makes a key from an uncompressed public key. The length of the key gives its curve: 65 bytes for P-256, and
    /// 97 bytes for P-384.
    init(publicKey: String, isDebugMode: Bool = false) throws {
        guard let keyData = Data(base64Encoded: publicKey) else {
            throw CryptoError.invalidPublicKey
        }
        let compressedKeyString = ecPointCompress(ecdhRawPublicKey: keyData).base64EncodedString()

        switch keyData.count {
        case 65:
            self.init(ecdhP256Key: compressedKeyString, ecdhP256KeyUncompressed: publicKey, isDebugMode: isDebugMode)
        case 97:
            self.init(ecdhP256Key: nil, ecdhP256KeyUncompressed: nil, isDebugMode: isDebugMode, ecdhP384Key: compressedKeyString, ecdhP384KeyUncompressed: publicKey)
        default:
            throw CryptoError.invalidPublicKey
        }
    }

    /// The compressed and uncompressed keys for `curve`, or nil if this key does not include them.
    func keys(for curve: Curve) -> (compressed: String, uncompressed: String)? {
        let compressed: String?
        let uncompressed: String?
        switch curve {
        case .p256:
            compressed = ecdhP256Key
            uncompressed = ecdhP256KeyUncompressed
        case .p384:
            compressed = ecdhP384Key
            uncompressed = ecdhP384KeyUncompressed
        }
        guard let compressed, !compressed.isEmpty, let uncompressed, !uncompressed.isEmpty else {
            return nil
        }
        return (compressed, uncompressed)
    }
}
