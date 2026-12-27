import Foundation
import Security

public enum KeychainError: Error, LocalizedError, Sendable, Equatable {
    case missingEntitlement
    case unexpectedStatus(OSStatus)
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .missingEntitlement:
            return "Keychain access requires an app host or valid entitlement (-34018)."
        case .unexpectedStatus(let status):
            return "Keychain operation failed with OSStatus \(status)."
        case .encodingFailed:
            return "Unable to encode or decode Keychain payload."
        }
    }
}

public final class KeychainService: KeychainServiceProtocol, Sendable {
    public static let defaultService = "com.sparegold.app.keychain"

    private let service: String

    public init(service: String = KeychainService.defaultService) {
        self.service = service
    }

    public func save(data: Data, forKey key: String) async throws {
        try saveSync(data: data, forKey: key)
    }

    public func load(forKey key: String) async throws -> Data? {
        try loadSync(forKey: key)
    }

    public func delete(forKey key: String) async throws {
        try deleteSync(forKey: key)
    }

    public func clearAll() async throws {
        try clearAllSync()
    }

    public func saveSync(data: Data, forKey key: String) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus == errSecDuplicateItem {
            let attributesToUpdate: [String: Any] = [
                kSecValueData as String: data
            ]
            let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
            try validateStatus(updateStatus)
        } else {
            try validateStatus(addStatus)
        }
    }

    public func loadSync(forKey key: String) throws -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        try validateStatus(status)
        guard let data = result as? Data else {
            throw KeychainError.encodingFailed
        }
        return data
    }

    public func deleteSync(forKey key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound {
            return
        }
        try validateStatus(status)
    }

    public func clearAllSync() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound {
            return
        }
        try validateStatus(status)
    }

    private func validateStatus(_ status: OSStatus) throws {
        guard status == errSecSuccess else {
            if status == errSecMissingEntitlement {
                throw KeychainError.missingEntitlement
            }
            throw KeychainError.unexpectedStatus(status)
        }
    }
}

public actor InMemoryKeychainService: KeychainServiceProtocol {
    private var storage: [String: Data] = [:]

    public init() {}

    public func save(data: Data, forKey key: String) async throws {
        storage[key] = data
    }

    public func load(forKey key: String) async throws -> Data? {
        storage[key]
    }

    public func delete(forKey key: String) async throws {
        storage.removeValue(forKey: key)
    }

    public func clearAll() async throws {
        storage.removeAll()
    }
}
