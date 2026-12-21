import CommonCrypto
import CryptoKit
import Foundation

enum RingSessionError: Error {
    case invalidKey, invalidChallenge, encryption, keychain
}

// Normal client-side authentication for a locally provisioned Ring 4.
// No defaults or fallback keys. Only the nonce for this session is processed.
enum RingSession {
    enum Reply: Equatable {
        case registered(UInt8)
        case challenge(Data)
        case authenticated(UInt8)
        case denied(UInt8)
    }

    static func reply(_ data: Data) -> Reply? {
        let b = [UInt8](data)
        guard b.count >= 3, Int(b[1]) == b.count - 2 else { return nil }
        if b[0] == 0x25, b[1] == 1 { return .registered(b[2]) }
        guard b[0] == 0x2f else { return nil }
        switch (b[2], b[1]) {
        case (0x2c, 16): return .challenge(Data(b[3...]))
        case (0x2e, 2): return .authenticated(b[3])
        case (0x2f, 2): return .denied(b[3])
        default: return nil
        }
    }

    // The firmware reply carries a hardware identifier. Keep only a local
    // fingerprint for Keychain lookup. Never use the advertised name as an ID.
    static func fingerprint(_ data: Data) -> Data? {
        let b = [UInt8](data)
        guard b.count == 20, b[0] == 9, b[1] == 18 else { return nil }
        let id = Data(b.suffix(6))
        guard Set(id).count > 1 else { return nil }
        return Data(SHA256.hash(data: id))
    }

    static let challengeRequest = Data([0x2f, 1, 0x2b])

    static func registration(key: Data) throws -> Data {
        guard key.count == kCCKeySizeAES128 else { throw RingSessionError.invalidKey }
        return Data([0x24, 16]) + key
    }

    static func answer(challenge: Data, key: Data) throws -> Data {
        guard challenge.count == 15 else { throw RingSessionError.invalidChallenge }
        guard key.count == kCCKeySizeAES128 else { throw RingSessionError.invalidKey }
        // The ring's protocol calls for a single AES block with PKCS#7 padding.
        var output = [UInt8](repeating: 0, count: kCCBlockSizeAES128)
        var count = 0
        let status = key.withUnsafeBytes { keyBytes in
            challenge.withUnsafeBytes { input in
                CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionECBMode | kCCOptionPKCS7Padding),
                        keyBytes.baseAddress, key.count, nil, input.baseAddress, input.count,
                        &output, kCCBlockSizeAES128, &count)
            }
        }
        guard status == kCCSuccess, count == kCCBlockSizeAES128 else { throw RingSessionError.encryption }
        return Data([0x2f, 17, 0x2d]) + Data(output)
    }
}
