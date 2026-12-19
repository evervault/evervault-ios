import Foundation

import CryptoKit

internal struct CryptoSharedSecretDeriver: SharedSecretDeriver {
    func deriveSharedSecret(uncompressedAppKey: String, curve: Curve) throws -> GeneratedSharedKey {
        // Convert the public key from base64 string to Data
        guard let appKeyData = Data(base64Encoded: uncompressedAppKey) else {
            throw CryptoError.invalidPublicKey
        }

        let ephemeralPublicKey: Data
        let sharedSecret: SharedSecret
        switch curve {
        case .p256:
            let privateKey = P256.KeyAgreement.PrivateKey()
            ephemeralPublicKey = privateKey.publicKey.x963Representation
            sharedSecret = try privateKey.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(x963Representation: appKeyData))
        case .p384:
            let privateKey = P384.KeyAgreement.PrivateKey()
            ephemeralPublicKey = privateKey.publicKey.x963Representation
            sharedSecret = try privateKey.sharedSecretFromKeyAgreement(with: P384.KeyAgreement.PublicKey(x963Representation: appKeyData))
        }

        return GeneratedSharedKey(
            generatedEcdhKey: ecPointCompress(ecdhRawPublicKey: ephemeralPublicKey),
            sharedKey: try deriveAesKey(sharedSecret: sharedSecret, ephemeralPublicKey: ephemeralPublicKey, curve: curve)
        )
    }

    private func deriveAesKey(sharedSecret: SharedSecret, ephemeralPublicKey: Data, curve: Curve) throws -> Data {
        // Export the ephemeral public key with the explicit curve parameters, and the secret key, as Data
        guard let exportableEphemeralPublicKey = encodePublicKey(decompressedKeyData: ephemeralPublicKey, curve: curve) else {
            throw CryptoError.invalidPublicKey
        }

        let exportableSecret = sharedSecret.withUnsafeBytes { secretPtr in
            Data(secretPtr)
        }

        // Concatenate the secret key and the ephemeral public key
        var concatSecret = Data()
        concatSecret.append(exportableSecret)
        concatSecret.append(Data([0x00, 0x00, 0x00, 0x01]))
        concatSecret.append(exportableEphemeralPublicKey)

        // Hash the concatenated secret using SHA-256
        // TODO(P-384): The KDF uses SHA-256 for every curve. It must match the backend's KDF for P-384.
        let hashDigest = SHA256.hash(data: concatSecret)

        return Data(hashDigest)
    }
}
