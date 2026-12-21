import Foundation
import Security

/// Secure iOS Keychain storage for optional GitHub Personal Access Token (never stored in UserDefaults).
enum KeychainTokenStore {
    private static let service = "com.wilmer.gitbook.discovery.auth"
    private static let account = "github_pat_v1"

    static func readToken() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let data = result as? Data,
              let token = String(data: data, encoding: .utf8),
              !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return token.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Validates token contains only safe printable ASCII characters (prevents CRLF HTTP header injection).
    static func isValidTokenFormat(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 10 && trimmed.count <= 256 else { return false }
        return trimmed.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 0x21 && scalar.value <= 0x7E
        }
    }

    @discardableResult
    static func saveToken(_ rawToken: String) -> Bool {
        let trimmed = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidTokenFormat(trimmed), let data = trimmed.data(using: .utf8) else {
            return false
        }
        deleteToken()
        let attrs: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        return SecItemAdd(attrs as CFDictionary, nil) == errSecSuccess
    }

    static func deleteToken() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
