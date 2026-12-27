import Foundation

public enum LaunchMode: Sendable, Equatable {
    case normal
    case uitestReset
    case uitestSeeded

    public var displayTitle: String {
        switch self {
        case .normal:
            return "Persistent Mode"
        case .uitestReset:
            return "UI Test Reset Mode (--uitest-reset)"
        case .uitestSeeded:
            return "UI Test Seeded Mode (--uitest-seeded)"
        }
    }
}

public enum KeychainKeys {
    public static let sessionUserId = "auth.session_user_id"
    public static let sessionToken = "auth.session_token"
    public static let passwordHash = "auth.password_hash"
    public static let passwordSalt = "auth.password_salt"
}

public actor LocalStore {
    public static func resolveLaunchMode(arguments: [String] = ProcessInfo.processInfo.arguments) -> LaunchMode {
        if arguments.contains("--uitest-reset") {
            return .uitestReset
        }
        if arguments.contains("--uitest-seeded") {
            return .uitestSeeded
        }
        return .normal
    }

    public static func defaultStoreURL() -> URL {
        let baseURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL
            .appendingPathComponent("SpareGold", isDirectory: true)
            .appendingPathComponent("state.json", isDirectory: false)
    }

    private let storeURL: URL
    private let keychain: KeychainServiceProtocol
    private let launchMode: LaunchMode
    private var snapshot: AppDatabaseSnapshot
    private var isBootstrapped: Bool

    public init(
        storeURL: URL = LocalStore.defaultStoreURL(),
        keychain: KeychainServiceProtocol,
        launchMode: LaunchMode = LocalStore.resolveLaunchMode()
    ) {
        self.storeURL = storeURL
        self.keychain = keychain
        self.launchMode = launchMode
        self.snapshot = .empty
        self.isBootstrapped = false
    }

    public init(
        storeURL: URL = LocalStore.defaultStoreURL(),
        keychain: KeychainServiceProtocol,
        launchMode: LaunchMode = LocalStore.resolveLaunchMode(),
        prebootstrappedSnapshot: AppDatabaseSnapshot
    ) {
        self.storeURL = storeURL
        self.keychain = keychain
        self.launchMode = launchMode
        self.snapshot = prebootstrappedSnapshot
        self.isBootstrapped = true
    }

    public static func prepareSynchronously(
        storeURL: URL = defaultStoreURL(),
        keychain: KeychainService,
        launchMode: LaunchMode
    ) throws -> AppDatabaseSnapshot {
        switch launchMode {
        case .uitestReset:
            if FileManager.default.fileExists(atPath: storeURL.path) {
                try FileManager.default.removeItem(at: storeURL)
            }
            try keychain.clearAllSync()
            let empty = AppDatabaseSnapshot.empty
            try writeSnapshot(empty, to: storeURL)
            return empty

        case .uitestSeeded:
            try keychain.clearAllSync()
            let seeded = SimulatedTransactionSeeder.makeSeededSnapshot()
            if let user = seeded.user {
                let salt = AuthPasswordHasher.generateSalt()
                let hash = AuthPasswordHasher.hash(password: SimulatedTransactionSeeder.seededPassword, salt: salt)
                try keychain.saveSync(data: Data(user.id.uuidString.utf8), forKey: KeychainKeys.sessionUserId)
                try keychain.saveSync(data: Data(UUID().uuidString.utf8), forKey: KeychainKeys.sessionToken)
                try keychain.saveSync(data: salt, forKey: KeychainKeys.passwordSalt)
                try keychain.saveSync(data: hash, forKey: KeychainKeys.passwordHash)
            }
            try writeSnapshot(seeded, to: storeURL)
            return seeded

        case .normal:
            if FileManager.default.fileExists(atPath: storeURL.path) {
                let data = try Data(contentsOf: storeURL)
                let decoded = try makeDecoder().decode(AppDatabaseSnapshot.self, from: data)
                try decoded.validateAllDecimalsFinite()
                return decoded
            }
            return .empty
        }
    }

    public func bootstrap() async throws {
        if isBootstrapped {
            return
        }

        switch launchMode {
        case .uitestReset:
            if FileManager.default.fileExists(atPath: storeURL.path) {
                try FileManager.default.removeItem(at: storeURL)
            }
            try await keychain.clearAll()
            let empty = AppDatabaseSnapshot.empty
            try Self.writeSnapshot(empty, to: storeURL)
            self.snapshot = empty

        case .uitestSeeded:
            try await keychain.clearAll()
            let seeded = SimulatedTransactionSeeder.makeSeededSnapshot()
            if let user = seeded.user {
                let salt = AuthPasswordHasher.generateSalt()
                let hash = AuthPasswordHasher.hash(password: SimulatedTransactionSeeder.seededPassword, salt: salt)
                try await keychain.save(data: Data(user.id.uuidString.utf8), forKey: KeychainKeys.sessionUserId)
                try await keychain.save(data: Data(UUID().uuidString.utf8), forKey: KeychainKeys.sessionToken)
                try await keychain.save(data: salt, forKey: KeychainKeys.passwordSalt)
                try await keychain.save(data: hash, forKey: KeychainKeys.passwordHash)
            }
            try Self.writeSnapshot(seeded, to: storeURL)
            self.snapshot = seeded

        case .normal:
            if FileManager.default.fileExists(atPath: storeURL.path) {
                let data = try Data(contentsOf: storeURL)
                let decoded = try Self.makeDecoder().decode(AppDatabaseSnapshot.self, from: data)
                try decoded.validateAllDecimalsFinite()
                self.snapshot = decoded
            } else {
                self.snapshot = .empty
            }
        }

        isBootstrapped = true
    }

    public func read<T: Sendable>(_ body: @Sendable (AppDatabaseSnapshot) throws -> T) async throws -> T {
        try await ensureBootstrapped()
        return try body(snapshot)
    }

    public func mutate<T: Sendable>(_ body: @Sendable (inout AppDatabaseSnapshot) throws -> T) async throws -> T {
        try await ensureBootstrapped()
        var candidate = snapshot
        let result = try body(&candidate)
        candidate.lastUpdatedAt = Date()
        try candidate.validateAllDecimalsFinite()
        try Self.writeSnapshot(candidate, to: storeURL)
        snapshot = candidate
        return result
    }

    private func ensureBootstrapped() async throws {
        if !isBootstrapped {
            try await bootstrap()
        }
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        JSONDecoder()
    }

    private static func writeSnapshot(_ snapshot: AppDatabaseSnapshot, to url: URL) throws {
        try snapshot.validateAllDecimalsFinite()
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try makeEncoder().encode(snapshot)
        try data.write(to: url, options: [.atomic])
    }
}
