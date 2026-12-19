import Foundation

struct R1StdEncryptionFormatter: EncryptionFormatter {

    let evVersion: String
    let publicKey: Data
    let isDebug: Bool
    var fileVersionNumber: UInt8 = 0x03

    func formatEncryptedData(dataType: DataType, keyIv: Data, encryptedData: String) -> String {
        return "ev:\(isDebug ? "debug:" : "")\(evVersion)\(dataType != .string ? ":\(dataType.rawValue)" : ""):\(keyIv.base64EncodedString().paddingRemoved):\(publicKey.base64EncodedString().paddingRemoved):\(encryptedData.paddingRemoved):$"
    }

    func formatFile(keyIv: Data, encryptedData: Data) -> Data {
        let evEncryptedFileIdentifier: [UInt8] = [0x25, 0x45, 0x56, 0x45, 0x4e, 0x43]
        let versionNumber: [UInt8] = [fileVersionNumber]
        let flags: [UInt8] = [0x00]
        // Little-endian. It is 55 for a P-256 key (33 bytes) and 71 for a P-384 key (49 bytes).
        let dataOffset = evEncryptedFileIdentifier.count + versionNumber.count + 2 + publicKey.count + keyIv.count + flags.count
        let offsetToData: [UInt8] = [UInt8(dataOffset & 0xFF), UInt8(dataOffset >> 8)]

        var fileContents = Data()
        fileContents.append(contentsOf: evEncryptedFileIdentifier)
        fileContents.append(contentsOf: versionNumber)
        fileContents.append(contentsOf: offsetToData)
        fileContents.append(contentsOf: publicKey)
        fileContents.append(keyIv)
        fileContents.append(contentsOf: flags)
        fileContents.append(encryptedData)

        let crc32Hash = crc32(buffer: fileContents)
        var crc32HashBytes = Data()

        crc32HashBytes.append(UInt8((crc32Hash >> 0) & 0xFF))
        crc32HashBytes.append(UInt8((crc32Hash >> 8) & 0xFF))
        crc32HashBytes.append(UInt8((crc32Hash >> 16) & 0xFF))
        crc32HashBytes.append(UInt8((crc32Hash >> 24) & 0xFF))

        return fileContents + crc32HashBytes
    }
}

extension String {
    fileprivate var paddingRemoved: String {
        var i = count - 1

        while i > 0 {
            if self[index(startIndex, offsetBy: i)] != "=" {
                break
            }
            i -= 1
        }

        return String(self[..<index(startIndex, offsetBy: i + 1)])
    }

}
