import Foundation
import CommonCrypto

enum KProtocol {
    static let iv = Data([
        0x50, 0x51, 0x52, 0x53,
        0x54, 0x55, 0x56, 0x57,
        0x60, 0x61, 0x62, 0x63,
        0x64, 0x65, 0x66, 0x5A
    ])

    static let headerSize = 11
    static let magic: UInt8 = 0xF5

    static func makeHeader(
        length: UInt16,
        c1: UInt16 = 0xFFFF,
        c2: UInt16
    ) -> Data {
        var data = Data([magic])
        data.append(contentsOf: length.bigEndianBytes)
        data.append(contentsOf: c1.bigEndianBytes)
        data.append(contentsOf: [0x00, 0x01, 0x00, 0x01])
        data.append(contentsOf: c2.bigEndianBytes)
        return data
    }
}

private extension UInt16 {
    var bigEndianBytes: [UInt8] {
        [
            UInt8((self >> 8) & 0xFF),
            UInt8(self & 0xFF)
        ]
    }
}

extension KProtocol {
    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF

        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0xEDB88320
                } else {
                    crc >>= 1
                }
            }
        }
        return crc ^ 0xFFFFFFFF
    }

    static func appendCRC32(to data: Data) -> Data {
        var result = data
        let crc = crc32(data)

        result.append(UInt8(crc & 0xFF))
        result.append(UInt8((crc >> 8) & 0xFF))
        result.append(UInt8((crc >> 16) & 0xFF))
        result.append(UInt8((crc >> 24) & 0xFF))

        return result
    }
}

extension KProtocol {
    static func encryptAES(
        _ data: Data,
        key: Data
    ) -> Data? {
        guard key.count == kCCKeySizeAES128 else {
            return nil
        }

        var output = Data(
            count: data.count + kCCBlockSizeAES128
        )

        var bytesMoved = 0

        let status = key.withUnsafeBytes { keyBytes in
            iv.withUnsafeBytes { ivBytes in
                data.withUnsafeBytes { dataBytes in
                    output.withUnsafeMutableBytes { outputBytes in
                        CCCrypt(
                            CCOperation(kCCEncrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            kCCKeySizeAES128,
                            ivBytes.baseAddress,
                            dataBytes.baseAddress,
                            data.count,
                            outputBytes.baseAddress,
                            outputBytes.count,
                            &bytesMoved
                        )
                    }
                }
            }
        }

        guard status == kCCSuccess else {
            return nil
        }

        return output.prefix(bytesMoved)
    }
}

extension KProtocol {
    static func decryptAES(
        _ data: Data,
        key: Data
    ) -> Data? {
        guard key.count == kCCKeySizeAES128,
              !data.isEmpty,
              data.count % kCCBlockSizeAES128 == 0 else {
            return nil
        }

        var output = Data(
            count: data.count + kCCBlockSizeAES128
        )

        var bytesMoved = 0

        let status = key.withUnsafeBytes { keyBytes in
            iv.withUnsafeBytes { ivBytes in
                data.withUnsafeBytes { dataBytes in
                    output.withUnsafeMutableBytes { outputBytes in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            kCCKeySizeAES128,
                            ivBytes.baseAddress,
                            dataBytes.baseAddress,
                            data.count,
                            outputBytes.baseAddress,
                            outputBytes.count,
                            &bytesMoved
                        )
                    }
                }
            }
        }

        guard status == kCCSuccess else {
            return nil
        }

        return output.prefix(bytesMoved)
    }
}
extension KProtocol {
    static func makeEncryptedFrame(
        command: UInt16,
        payload: Data,
        key: Data
    ) -> Data? {
        let withCRC = appendCRC32(to: payload)

        guard let encrypted = encryptAES(
            withCRC,
            key: key
        ) else {
            return nil
        }

        let header = makeHeader(
            length: UInt16(encrypted.count),
            c2: command
        )

        return header + encrypted
    }
}

extension KProtocol {
    static func decryptAndVerify(_ encrypted: Data, key: Data) -> Data? {
        guard let decoded = decryptAES(encrypted, key: key),
              decoded.count >= 4 else {
            return nil
        }

        let payload = decoded.dropLast(4)
        let crcBytes = decoded.suffix(4)

        let receivedCRC =
            UInt32(crcBytes[crcBytes.startIndex]) |
            (UInt32(crcBytes[crcBytes.startIndex + 1]) << 8) |
            (UInt32(crcBytes[crcBytes.startIndex + 2]) << 16) |
            (UInt32(crcBytes[crcBytes.startIndex + 3]) << 24)

        guard crc32(Data(payload)) == receivedCRC else {
            return nil
        }

        return Data(payload)
    }
}
