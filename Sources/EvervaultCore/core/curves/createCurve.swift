import Foundation

internal func createCurve(curveValues: CurveConstants) -> (_ decompressedKey: Data) -> Data? {
    let asn1Encoder = buildEncoder(curveValues: curveValues)

    return { decompressedKeyData in
        let hexEncodedKey = dataToHexString(data: decompressedKeyData)
        return asn1Encoder(hexEncodedKey)
    }
}

private func dataToHexString(data: Data) -> String {
    let hexStrings = data.map { String(format: "%02x", $0) }
    return hexStrings.joined()
}
