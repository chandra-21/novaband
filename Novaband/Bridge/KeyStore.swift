import Foundation
import Security

/// Kunci band hanya disimpan di Keychain iPhone ini, tidak ikut cadangan ke perangkat lain.
enum KeyStore {
    private static let item: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "id.bandnav.bandkey", kSecAttrAccount as String: "band",
    ]

    static func load() -> AuthKey? {
        var q = item
        q[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return try? AuthKey(bytes: d)
    }
    static func save(_ key: AuthKey) -> Bool {
        delete()
        var q = item
        q[kSecValueData as String] = key.bytes
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    static func delete() { SecItemDelete(item as CFDictionary) }
}
