import Foundation

internal protocol SharedSecretDeriver {
    /// Generates an ephemeral key on `curve`, and derives the AES key from it and the app's uncompressed public key.
    func deriveSharedSecret(uncompressedAppKey: String, curve: Curve) throws -> GeneratedSharedKey
}
