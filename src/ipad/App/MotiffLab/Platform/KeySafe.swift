import Foundation
import Security

/// Where one secret of the musician is kept.
protocol KeySafe {
    func read() -> String?
    /// Keeps `secret` in place of the one before, nil: takes it out; whether it did.
    func write(_ secret: String?) -> Bool
}

/// One secret in the iPad's keychain: read only while the iPad is unlocked, never on another device nor in a backup restored
/// on one. It outlives the app deleted and installed again.
struct KeychainItem: KeySafe {
    let name: String

    private var query: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: name, kSecAttrAccount: name]
    }

    func read() -> String? {
        var found: CFTypeRef?
        let asked = query.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 }
        guard SecItemCopyMatching(asked as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    func write(_ secret: String?) -> Bool {
        let removed = SecItemDelete(query as CFDictionary)
        guard removed == errSecSuccess || removed == errSecItemNotFound else { return false }
        guard let secret else { return true }
        let kept = query.merging([kSecValueData: Data(secret.utf8), kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]) { $1 }
        return SecItemAdd(kept as CFDictionary, nil) == errSecSuccess
    }
}
