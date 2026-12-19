import CryptoKit
import XCTest

@testable import EvervaultCore

/// Decrypts the SDK's output without the SDK's KDF or format code. The KDF input is the ephemeral key in a
/// SubjectPublicKeyInfo with explicit curve parameters. These prefixes are from
/// `openssl ec -pubout -param_enc explicit -outform DER`, not from the SDK's curve constants.
private let p256ExplicitSpkiPrefix =
        "3082014b3082010306072a8648ce3d02013081f7020101302c06072a8648ce3d0101022100ffffffff00000001000000" +
        "000000000000000000ffffffffffffffffffffffff305b0420ffffffff00000001000000000000000000000000ffffff" +
        "fffffffffffffffffc04205ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b031500c49d" +
        "360886e704936a6678e1139d26b7819f7e900441046b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a139" +
        "45d898c2964fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5022100ffffffff00000000" +
        "ffffffffffffffffbce6faada7179e84f3b9cac2fc632551020101034200"
private let p384ExplicitSpkiPrefix =
        "308201cc3082016406072a8648ce3d020130820157020101303c06072a8648ce3d0101023100ffffffffffffffffffff" +
        "fffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000ffffffff307b0430ffffffffffff" +
        "fffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000fffffffc0430b3312fa7" +
        "e23ee7e4988e056be3f82d19181d9c6efe8141120314088f5013875ac656398d8a2ed19d2a85c8edd3ec2aef031500a3" +
        "35926aa319a27a1d00896a6773a4827acdac73046104aa87ca22be8b05378eb1c71ef320ad746e1d3b628ba79b9859f7" +
        "41e082542a385502f25dbf55296c3a545e3872760ab73617de4a96262c6f5d9e98bf9292dc29f8f41dbd289a147ce9da" +
        "3113b5f0b8c00a60b1ce1d7e819d7a431d7c90ea0e5f023100ffffffffffffffffffffffffffffffffffffffffffffff" +
        "ffc7634d81f4372ddf581a0db248b0a77aecec196accc52973020101036200"

@available(iOS 16.0, macOS 13.0, *)
final class CurveTest: XCTestCase {

    private struct AppKey {
        let curve: Curve
        let uncompressed: Data
        let compressed: Data
        let sharedSecret: (Data) throws -> Data

        static func p256() -> AppKey {
            let key = P256.KeyAgreement.PrivateKey()
            return AppKey(curve: .p256, uncompressed: key.publicKey.x963Representation, compressed: key.publicKey.compressedRepresentation) { ephemeral in
                let secret = try key.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(compressedRepresentation: ephemeral))
                return secret.withUnsafeBytes { Data($0) }
            }
        }

        static func p384() -> AppKey {
            let key = P384.KeyAgreement.PrivateKey()
            return AppKey(curve: .p384, uncompressed: key.publicKey.x963Representation, compressed: key.publicKey.compressedRepresentation) { ephemeral in
                let secret = try key.sharedSecretFromKeyAgreement(with: P384.KeyAgreement.PublicKey(compressedRepresentation: ephemeral))
                return secret.withUnsafeBytes { Data($0) }
            }
        }

        func uncompressedEphemeral(_ ephemeral: Data) throws -> Data {
            switch curve {
            case .p256: return try P256.KeyAgreement.PublicKey(compressedRepresentation: ephemeral).x963Representation
            case .p384: return try P384.KeyAgreement.PublicKey(compressedRepresentation: ephemeral).x963Representation
            }
        }

        var spkiPrefix: String {
            curve == .p256 ? p256ExplicitSpkiPrefix : p384ExplicitSpkiPrefix
        }
    }

    private struct Opened {
        let metadata: Data
        let value: Data
    }

    private func loader(_ config: Config, debug: Bool = false) -> CryptoLoader {
        CryptoLoader(
            config: config,
            http: Http(config: config.httpConfig, teamId: config.teamId, appId: config.appId, context: "default"),
            sharedSecretDeriver: CryptoSharedSecretDeriver(),
            dataCipherFactory: CryptoDataCipherFactory(),
            isInDebugMode: debug
        )
    }

    private func crypto(for appKey: AppKey, curve: Curve) async throws -> EncryptionService {
        let config = Config(teamId: "team", appId: "app", configUrls: ConfigUrls(), publicKey: appKey.uncompressed.base64EncodedString(), curve: curve)
        return try await loader(config).loadCipher()
    }

    private func open(_ appKey: AppKey, iv: Data, ephemeral: Data, payload: Data, aad: Data, withMetadata: Bool = true) throws -> Opened {
        var kdfInput = try appKey.sharedSecret(ephemeral)
        kdfInput.append(contentsOf: [0, 0, 0, 1])
        kdfInput.append(hexToData(appKey.spkiPrefix))
        kdfInput.append(try appKey.uncompressedEphemeral(ephemeral))
        let aesKey = SymmetricKey(data: Data(SHA256.hash(data: kdfInput)))

        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: payload.dropLast(16), tag: payload.suffix(16))
        let plaintext = try AES.GCM.open(box, using: aesKey, authenticating: aad)
        guard withMetadata else {
            return Opened(metadata: Data(), value: plaintext)
        }
        let metadataLength = Int(plaintext[plaintext.startIndex]) | Int(plaintext[plaintext.startIndex + 1]) << 8
        let body = plaintext.dropFirst(2)
        return Opened(metadata: Data(body.prefix(metadataLength)), value: Data(body.dropFirst(metadataLength)))
    }

    private func openString(_ appKey: AppKey, _ encrypted: String, dataTypeNumber: UInt8) throws -> Opened {
        let parts = encrypted.split(separator: ":").map(String.init)
        let offset = parts.count - 4
        let ephemeral = base64(parts[offset + 1])
        var aad = Data([(dataTypeNumber << 4) | UInt8(appKey.curve == .p256 ? 1 : 2)])
        aad.append(ephemeral)
        aad.append(appKey.compressed)
        return try open(appKey, iv: base64(parts[offset]), ephemeral: ephemeral, payload: base64(parts[offset + 2]), aad: aad)
    }

    func testTheDefaultCurveIsP384() {
        XCTAssertEqual(Curve.defaultCurve, .p384)
        XCTAssertEqual(CustomConfig().curve, .p384)
    }

    func testEncryptsStringsWithP384() async throws {
        let appKey = AppKey.p384()
        let encrypted = try await crypto(for: appKey, curve: .p384).encryptString(string: "Big Secret", role: nil, dataType: .string)

        let parts = encrypted.split(separator: ":").map(String.init)
        // TODO(P-384): "TODOP384" and the AAD version number 2 are placeholders. Keep them the same as in the SDK.
        XCTAssertEqual(Array(parts.prefix(2)), ["ev", "TODOP384"])
        XCTAssertEqual(parts.count, 6)
        XCTAssertEqual(base64(parts[3]).count, 49)
        let opened = try openString(appKey, encrypted, dataTypeNumber: 0)
        XCTAssertEqual(String(data: opened.value, encoding: .utf8), "Big Secret")
        // A map with 2 items, and "eo" => 13 (the iOS SDK) first.
        XCTAssertEqual(Array(opened.metadata.prefix(5)), [0x82, 0xA2, 0x65, 0x6F, 13])
    }

    func testEncryptsNumbersWithP384() async throws {
        let appKey = AppKey.p384()
        let encrypted = try await crypto(for: appKey, curve: .p384).encryptString(string: "123", role: nil, dataType: .number)
        XCTAssertTrue(encrypted.hasPrefix("ev:TODOP384:number:"), encrypted)
        XCTAssertEqual(String(data: try openString(appKey, encrypted, dataTypeNumber: 1).value, encoding: .utf8), "123")
    }

    func testEncryptsFilesWithP384() async throws {
        let appKey = AppKey.p384()
        let file = try await crypto(for: appKey, curve: .p384).encryptData(data: Data("file contents".utf8), role: nil)

        XCTAssertEqual(file.prefix(6), Data("%EVENC".utf8))
        // TODO(P-384): The file version number 0x04 is a placeholder.
        XCTAssertEqual(file[6], 0x04)
        let dataOffset = Int(file[7]) | Int(file[8]) << 8
        XCTAssertEqual(dataOffset, 6 + 1 + 2 + 49 + 12 + 1)
        let ephemeral = file.subdata(in: 9..<58)
        let iv = file.subdata(in: 58..<70)
        let payload = file.subdata(in: dataOffset..<(file.count - 4))
        let opened = try open(appKey, iv: iv, ephemeral: ephemeral, payload: payload, aad: appKey.compressed, withMetadata: false)
        XCTAssertEqual(String(data: opened.value, encoding: .utf8), "file contents")
    }

    func testEncryptsWithP256AsBefore() async throws {
        let appKey = AppKey.p256()
        let crypto = try await crypto(for: appKey, curve: .p256)

        let encrypted = try crypto.encryptString(string: "Big Secret", role: nil, dataType: .string)
        XCTAssertTrue(encrypted.hasPrefix("ev:QkTC:"), encrypted)
        XCTAssertEqual(String(data: try openString(appKey, encrypted, dataTypeNumber: 0).value, encoding: .utf8), "Big Secret")

        let file = try crypto.encryptData(data: Data("file contents".utf8), role: nil)
        XCTAssertEqual(file[6], 0x03)
        XCTAssertEqual(Int(file[7]) | Int(file[8]) << 8, 55)
    }

    func testFailsWhenThePublicKeyIsOnAnotherCurve() async {
        do {
            _ = try await crypto(for: AppKey.p256(), curve: .p384)
            XCTFail("expected an error")
        } catch CryptoError.missingCurveKey(let curve) {
            XCTAssertEqual(curve, .p384)
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }

    func testFailsWhenTheAppHasNoKeyForTheCurve() async throws {
        var config = Config(teamId: "team", appId: "app", configUrls: ConfigUrls(), publicKey: nil, curve: .p384)
        config.debugKey = try CageKey(publicKey: AppKey.p256().uncompressed.base64EncodedString(), isDebugMode: true)
        do {
            _ = try await loader(config, debug: true).loadCipher()
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("do not include a P-384 key"), error.localizedDescription)
        }
    }

    func testDebugModeEncryptsWithTheDefaultCurve() async throws {
        let config = Config(teamId: "team", appId: "app", configUrls: ConfigUrls(), publicKey: nil)
        let encrypted = try await loader(config, debug: true).loadCipher().encryptString(string: "Big Secret", role: nil, dataType: .string)
        XCTAssertTrue(encrypted.hasPrefix("ev:debug:TODOP384:"), encrypted)
    }

    func testAPublicKeyGivesItsCurveByItsLength() throws {
        let p384 = try CageKey(publicKey: AppKey.p384().uncompressed.base64EncodedString())
        XCTAssertNil(p384.keys(for: .p256))
        XCTAssertEqual(p384.keys(for: .p384)?.uncompressed, p384.ecdhP384KeyUncompressed)

        let p256 = try CageKey(publicKey: AppKey.p256().uncompressed.base64EncodedString())
        XCTAssertNil(p256.keys(for: .p384))

        XCTAssertThrowsError(try CageKey(publicKey: Data(count: 33).base64EncodedString()))
    }
}

private func base64(_ unpadded: String) -> Data {
    let padded = unpadded + String(repeating: "=", count: (4 - unpadded.count % 4) % 4)
    return Data(base64Encoded: padded)!
}

private func hexToData(_ hex: String) -> Data {
    var data = Data()
    var index = hex.startIndex
    while index < hex.endIndex {
        let next = hex.index(index, offsetBy: 2)
        data.append(UInt8(hex[index..<next], radix: 16)!)
        index = next
    }
    return data
}
