import Foundation
import Security

// A key never syncs or migrates. Only the explicit background setting
// permits use after the first unlock when iOS subsequently locks again.
enum RingKey {
    private static func attributes(for id: Data) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.parasadhikary.RingScope.enrollment.v1",
         kSecAttrAccount as String: id.base64EncodedString(),
         kSecAttrSynchronizable as String: false]
    }

    // An ordinary check only asks the Keychain if an entry exists.
    static func contains(_ id: Data) throws -> Bool {
        let status = SecItemCopyMatching(attributes(for: id) as CFDictionary, nil)
        if status == errSecItemNotFound { return false }
        guard status == errSecSuccess else { throw RingSessionError.keychain }
        return true
    }

    static func existing(for id: Data) throws -> Data? {
        var query = attributes(for: id)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = item as? Data, data.count == 16 else {
            throw RingSessionError.keychain
        }
        return data
    }

    static func allowLockedSync(_ enabled: Bool, for id: Data) throws {
        let protection = enabled ? kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly : kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let update = [kSecAttrAccessible as String: protection] as CFDictionary
        guard SecItemUpdate(attributes(for: id) as CFDictionary, update) == errSecSuccess else {
            throw RingSessionError.keychain
        }
    }

    static func createOnce(for id: Data) throws -> Data {
        guard id.count == 32, try existing(for: id) == nil else { throw RingSessionError.keychain }
        var key = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, 16, &key) == errSecSuccess else {
            throw RingSessionError.keychain
        }
        let value = Data(key)
        var item = attributes(for: id)
        item[kSecValueData as String] = value
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess,
              try existing(for: id) == value else { throw RingSessionError.keychain }
        return value
    }
}
