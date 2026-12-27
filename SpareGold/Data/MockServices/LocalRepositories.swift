import CryptoKit
import Foundation
import Security

public enum AuthRepositoryError: Error, LocalizedError, Sendable, Equatable {
    case accountAlreadyExists
    case accountNotFound
    case invalidCredentials
    case invalidOTPCode
    case notAuthenticated

    public var errorDescription: String? {
        switch self {
        case .accountAlreadyExists:
            return "An account already exists on this device. Please sign in instead."
        case .accountNotFound:
            return "No SpareGold account found on this device."
        case .invalidCredentials:
            return "Incorrect email/mobile or password."
        case .invalidOTPCode:
            return "Verification code did not match. Use 123456 in simulation mode."
        case .notAuthenticated:
            return "Please sign in to continue."
        }
    }
}

public enum RepositoryError: Error, LocalizedError, Sendable, Equatable {
    case userNotFound
    case ruleNotFound
    case transactionNotFound
    case orderNotFound

    public var errorDescription: String? {
        switch self {
        case .userNotFound:
            return "User profile is not initialized."
        case .ruleNotFound:
            return "Allocation rule could not be found."
        case .transactionNotFound:
            return "Transaction could not be found."
        case .orderNotFound:
            return "Investment order could not be found."
        }
    }
}

public enum AuthPasswordHasher: Sendable {
    public static func generateSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status == errSecSuccess {
            return Data(bytes)
        }
        return Data(UUID().uuidString.utf8)
    }

    public static func hash(password: String, salt: Data) -> Data {
        var input = Data()
        input.append(salt)
        input.append(Data(password.utf8))
        let digest = SHA256.hash(data: input)
        return Data(digest)
    }
}

public actor LocalAuthRepository: AuthRepositoryProtocol {
    private static let simulatedOTPCode = "123456"

    private let store: LocalStore
    private let keychain: KeychainServiceProtocol

    public init(store: LocalStore, keychain: KeychainServiceProtocol) {
        self.store = store
        self.keychain = keychain
    }

    public func register(
        fullName: String,
        email: String,
        mobileNumber: String,
        password: String,
        acceptedTerms: Bool
    ) async throws -> User {
        let validName = try ValidationService.validateFullName(fullName)
        let validEmail = try ValidationService.validateEmail(email)
        let validMobile = try ValidationService.normalizeAndValidateIndianMobile(mobileNumber)
        try ValidationService.validatePassword(password)
        guard acceptedTerms else {
            throw ValidationError.termsNotAccepted
        }

        let now = Date()
        let user = User(
            id: UUID(),
            fullName: validName,
            email: validEmail,
            mobileNumber: validMobile,
            preferences: FinancialPreferences(),
            isOTPVerified: false,
            acceptedTermsAndPrivacy: true,
            acceptedTermsAt: now,
            riskAcknowledged: false,
            riskAcknowledgedAt: nil,
            dataSourceConnected: true,
            dataSourceConsentGranted: true,
            globalRulesPaused: false,
            createdAt: now,
            updatedAt: now
        )

        let salt = AuthPasswordHasher.generateSalt()
        let hash = AuthPasswordHasher.hash(password: password, salt: salt)
        let sessionToken = Data(UUID().uuidString.utf8)

        try await store.mutate { snapshot in
            guard snapshot.user == nil else {
                throw AuthRepositoryError.accountAlreadyExists
            }
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .accountRegistered,
                    detail: "Account registered for \(validEmail)",
                    entityId: user.id,
                    timestamp: now
                )
            )
        }

        do {
            try await keychain.save(data: salt, forKey: KeychainKeys.passwordSalt)
            try await keychain.save(data: hash, forKey: KeychainKeys.passwordHash)
            try await keychain.save(data: Data(user.id.uuidString.utf8), forKey: KeychainKeys.sessionUserId)
            try await keychain.save(data: sessionToken, forKey: KeychainKeys.sessionToken)
        } catch {
            try? await keychain.clearAll()
            _ = try? await store.mutate { snapshot in
                if snapshot.user?.id == user.id {
                    snapshot.user = nil
                    snapshot.auditLogs.removeAll { $0.entityId == user.id && $0.action == .accountRegistered }
                }
            }
            throw error
        }

        return user
    }

    public func login(emailOrMobile: String, password: String) async throws -> User {
        let identifier = emailOrMobile.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !identifier.isEmpty, !password.isEmpty else {
            throw AuthRepositoryError.invalidCredentials
        }

        guard let user = try await store.read({ $0.user }) else {
            throw AuthRepositoryError.accountNotFound
        }

        let normalizedEmail = identifier.lowercased()
        let normalizedMobile = try? ValidationService.normalizeAndValidateIndianMobile(identifier)
        let matchesEmail = user.email.lowercased() == normalizedEmail
        let matchesMobile = normalizedMobile != nil && user.mobileNumber == normalizedMobile
        guard matchesEmail || matchesMobile else {
            throw AuthRepositoryError.invalidCredentials
        }

        guard let salt = try await keychain.load(forKey: KeychainKeys.passwordSalt),
              let storedHash = try await keychain.load(forKey: KeychainKeys.passwordHash) else {
            throw AuthRepositoryError.invalidCredentials
        }

        let candidateHash = AuthPasswordHasher.hash(password: password, salt: salt)
        guard candidateHash == storedHash else {
            throw AuthRepositoryError.invalidCredentials
        }

        try await keychain.save(data: Data(user.id.uuidString.utf8), forKey: KeychainKeys.sessionUserId)
        try await keychain.save(data: Data(UUID().uuidString.utf8), forKey: KeychainKeys.sessionToken)

        let now = Date()
        try await store.mutate { snapshot in
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .userLoggedIn,
                    detail: "User signed in",
                    entityId: user.id,
                    timestamp: now
                )
            )
        }

        return user
    }

    public func verifyOTP(code: String) async throws -> User {
        let validCode = try ValidationService.validateOTP(code)
        guard validCode == Self.simulatedOTPCode else {
            throw AuthRepositoryError.invalidOTPCode
        }
        guard let sessionUserId = try await currentSessionUserId() else {
            throw AuthRepositoryError.notAuthenticated
        }

        let now = Date()
        return try await store.mutate { snapshot in
            guard var user = snapshot.user, user.id == sessionUserId else {
                throw AuthRepositoryError.accountNotFound
            }
            user.isOTPVerified = true
            user.updatedAt = now
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .otpVerified,
                    detail: "Simulated OTP verification completed",
                    entityId: user.id,
                    timestamp: now
                )
            )
            return user
        }
    }

    public func logout() async throws {
        let sessionUserId = try await currentSessionUserId()
        try await keychain.delete(forKey: KeychainKeys.sessionUserId)
        try await keychain.delete(forKey: KeychainKeys.sessionToken)

        let now = Date()
        try await store.mutate { snapshot in
            if snapshot.user != nil {
                snapshot.auditLogs.append(
                    AuditLogEntry(
                        userId: sessionUserId ?? snapshot.user?.id,
                        action: .userLoggedOut,
                        detail: "User logged out",
                        entityId: sessionUserId,
                        timestamp: now
                    )
                )
            }
        }
    }

    public func currentSessionUserId() async throws -> UUID? {
        guard let data = try await keychain.load(forKey: KeychainKeys.sessionUserId),
              let rawString = String(data: data, encoding: .utf8),
              let sessionId = UUID(uuidString: rawString) else {
            return nil
        }

        let storedUserId = try await store.read { $0.user?.id }
        guard storedUserId == sessionId else {
            return nil
        }
        return sessionId
    }

    public func deleteAccount() async throws {
        try await keychain.clearAll()
        try await store.mutate { snapshot in
            snapshot = .empty
        }
    }
}

public struct LocalUserPreferencesRepository: UserPreferencesRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func getUser() async throws -> User? {
        try await store.read { $0.user }
    }

    public func updatePreferences(_ preferences: FinancialPreferences) async throws -> User {
        try ValidationService.validateFinancialPreferences(preferences)
        let now = Date()
        return try await store.mutate { snapshot in
            guard var user = snapshot.user else {
                throw RepositoryError.userNotFound
            }
            user.preferences = preferences
            user.updatedAt = now
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .preferencesUpdated,
                    detail: "Updated budget \(preferences.monthlyInvestmentBudget), daily limit \(preferences.dailyAllocationLimit), buffer \(preferences.minimumCashBuffer)",
                    entityId: user.id,
                    timestamp: now
                )
            )
            return user
        }
    }

    public func acknowledgeRisk() async throws -> User {
        let now = Date()
        return try await store.mutate { snapshot in
            guard var user = snapshot.user else {
                throw RepositoryError.userNotFound
            }
            user.riskAcknowledged = true
            user.riskAcknowledgedAt = now
            user.updatedAt = now
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .riskAcknowledged,
                    detail: "Explicitly acknowledged Gold BeES market risk and non-ownership disclosures",
                    entityId: user.id,
                    timestamp: now
                )
            )
            return user
        }
    }

    public func setGlobalRulesPaused(_ paused: Bool) async throws -> User {
        let now = Date()
        return try await store.mutate { snapshot in
            guard var user = snapshot.user else {
                throw RepositoryError.userNotFound
            }
            user.globalRulesPaused = paused
            user.updatedAt = now
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: .globalRulesPausedToggled,
                    detail: paused ? "Paused all allocation rules globally" : "Resumed global allocation rules",
                    entityId: user.id,
                    timestamp: now
                )
            )
            return user
        }
    }

    public func setDataSourceConnected(_ connected: Bool, consentGranted: Bool) async throws -> User {
        let now = Date()
        return try await store.mutate { snapshot in
            guard var user = snapshot.user else {
                throw RepositoryError.userNotFound
            }
            user.dataSourceConnected = connected
            user.dataSourceConsentGranted = consentGranted
            user.updatedAt = now
            snapshot.user = user
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: user.id,
                    action: connected ? .dataSourceConnected : .dataSourceDisconnected,
                    detail: connected ? "Data source connected" : "Data source disconnected",
                    entityId: user.id,
                    timestamp: now
                )
            )
            return user
        }
    }

    public func fetchAvailableFunding() async throws -> Decimal {
        try await store.read { $0.simulatedFundingBalance }
    }

    public func updateAvailableFunding(_ amount: Decimal) async throws {
        try ValidationService.validateFiniteDecimal(amount, field: "availableFunding")
        try await store.mutate { snapshot in
            snapshot.simulatedFundingBalance = amount
        }
    }

    public func deleteSimulatedData() async throws {
        let now = Date()
        try await store.mutate { snapshot in
            let simulatedTxIds = Set(snapshot.transactions.filter { $0.source == .simulated }.map(\.id))
            let simulatedOrderIds = Set(snapshot.orders.filter { $0.isSimulated }.map(\.id))

            var removedEntryIds = Set(
                snapshot.ledgerEntries
                    .filter { simulatedTxIds.contains($0.transactionId) }
                    .map(\.id)
            )
            var addedLinkedEntry = true
            while addedLinkedEntry {
                addedLinkedEntry = false
                for entry in snapshot.ledgerEntries where !removedEntryIds.contains(entry.id) {
                    if let linkedId = entry.linkedEntryId, removedEntryIds.contains(linkedId) {
                        removedEntryIds.insert(entry.id)
                        addedLinkedEntry = true
                    }
                }
            }

            snapshot.transactions.removeAll { simulatedTxIds.contains($0.id) }
            snapshot.ledgerEntries.removeAll { removedEntryIds.contains($0.id) }
            for index in snapshot.ledgerEntries.indices {
                if let reservedOrderId = snapshot.ledgerEntries[index].reservedOrderId,
                   simulatedOrderIds.contains(reservedOrderId) {
                    snapshot.ledgerEntries[index].reservedOrderId = nil
                }
            }
            snapshot.orders.removeAll { simulatedOrderIds.contains($0.id) }
            if snapshot.holding?.isSimulated == true {
                snapshot.holding = nil
            }

            let deletedEntityIds = simulatedTxIds.union(removedEntryIds).union(simulatedOrderIds)
            snapshot.notifications.removeAll { notification in
                guard let relatedEntityId = notification.relatedEntityId else {
                    return false
                }
                return deletedEntityIds.contains(relatedEntityId)
            }

            snapshot.simulatedFundingBalance = Decimal(10000)
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: snapshot.user?.id,
                    action: .simulatedDataDeleted,
                    detail: "Deleted simulated transactions, ledger entries, orders, and holdings while preserving account and rules",
                    entityId: snapshot.user?.id,
                    timestamp: now
                )
            )
        }
    }
}

public struct LocalRuleRepository: RuleRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchRules() async throws -> [AllocationRule] {
        try await store.read { snapshot in
            snapshot.rules.sorted { lhs, rhs in
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.id.uuidString < rhs.id.uuidString
            }
        }
    }

    public func saveRule(_ rule: AllocationRule) async throws -> AllocationRule {
        try ValidationService.validateRule(rule)
        let now = Date()
        return try await store.mutate { snapshot in
            if let existingIndex = snapshot.rules.firstIndex(where: { $0.id == rule.id }) {
                let existing = snapshot.rules[existingIndex]
                var updated = rule
                if rule.hasParameterChanges(comparedTo: existing) {
                    updated.version = existing.version + 1
                } else {
                    updated.version = existing.version
                }
                updated.updatedAt = now
                snapshot.rules[existingIndex] = updated
                snapshot.auditLogs.append(
                    AuditLogEntry(
                        userId: updated.userId,
                        action: .ruleUpdated,
                        detail: "Updated rule '\(updated.name)' (v\(updated.version))",
                        entityId: updated.id,
                        timestamp: now
                    )
                )
                return updated
            } else {
                var inserted = rule
                inserted.version = max(1, rule.version)
                inserted.updatedAt = now
                snapshot.rules.append(inserted)
                snapshot.auditLogs.append(
                    AuditLogEntry(
                        userId: inserted.userId,
                        action: .ruleCreated,
                        detail: "Created rule '\(inserted.name)' (v\(inserted.version))",
                        entityId: inserted.id,
                        timestamp: now
                    )
                )
                return inserted
            }
        }
    }

    public func deleteRule(id: UUID) async throws {
        let now = Date()
        try await store.mutate { snapshot in
            guard let index = snapshot.rules.firstIndex(where: { $0.id == id }) else {
                throw RepositoryError.ruleNotFound
            }
            let removed = snapshot.rules.remove(at: index)
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: removed.userId,
                    action: .ruleDeleted,
                    detail: "Deleted rule '\(removed.name)'",
                    entityId: removed.id,
                    timestamp: now
                )
            )
        }
    }

    public func setRuleStatus(id: UUID, status: RuleStatus) async throws -> AllocationRule {
        let now = Date()
        return try await store.mutate { snapshot in
            guard let index = snapshot.rules.firstIndex(where: { $0.id == id }) else {
                throw RepositoryError.ruleNotFound
            }
            var updated = snapshot.rules[index]
            updated.status = status
            updated.updatedAt = now
            snapshot.rules[index] = updated
            let action: AuditAction = (status == .paused) ? .rulePaused : .ruleResumed
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: updated.userId,
                    action: action,
                    detail: "Rule '\(updated.name)' status changed to \(status.rawValue)",
                    entityId: updated.id,
                    timestamp: now
                )
            )
            return updated
        }
    }
}

public struct LocalTransactionRepository: TransactionRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchTransactions() async throws -> [Transaction] {
        try await store.read { snapshot in
            snapshot.transactions.sorted { $0.timestamp > $1.timestamp }
        }
    }

    public func upsertTransaction(_ transaction: Transaction) async throws -> Transaction {
        try ValidationService.validateTransactionAmount(transaction.amount)
        if let balance = transaction.availableBalanceSnapshot {
            try ValidationService.validateFiniteDecimal(balance, field: "availableBalanceSnapshot")
        }
        let now = Date()
        return try await store.mutate { snapshot in
            if let existingIndex = snapshot.transactions.firstIndex(where: {
                $0.id == transaction.id || $0.externalReference == transaction.externalReference
            }) {
                var updated = transaction
                updated.updatedAt = now
                snapshot.transactions[existingIndex] = updated
                return updated
            } else {
                snapshot.transactions.append(transaction)
                snapshot.auditLogs.append(
                    AuditLogEntry(
                        userId: transaction.userId,
                        action: .transactionIngested,
                        detail: "Ingested transaction \(transaction.externalReference) (\(transaction.merchantName))",
                        entityId: transaction.id,
                        timestamp: now
                    )
                )
                return transaction
            }
        }
    }

    public func updateCategory(transactionId: UUID, category: SpendCategory, confirmed: Bool) async throws -> Transaction {
        let now = Date()
        return try await store.mutate { snapshot in
            guard let index = snapshot.transactions.firstIndex(where: { $0.id == transactionId }) else {
                throw RepositoryError.transactionNotFound
            }
            var updated = snapshot.transactions[index]
            updated.category = category
            updated.userConfirmedCategory = confirmed
            updated.needsCategoryConfirmation = !confirmed
            updated.updatedAt = now
            snapshot.transactions[index] = updated
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: updated.userId,
                    action: .transactionCategoryCorrected,
                    detail: "Updated category for \(updated.externalReference) to \(category.rawValue)",
                    entityId: updated.id,
                    timestamp: now
                )
            )
            return updated
        }
    }

    public func reportIncorrect(transactionId: UUID, reason: String) async throws -> Transaction {
        let now = Date()
        return try await store.mutate { snapshot in
            guard let index = snapshot.transactions.firstIndex(where: { $0.id == transactionId }) else {
                throw RepositoryError.transactionNotFound
            }
            var updated = snapshot.transactions[index]
            updated.reportedIncorrect = true
            updated.incorrectReportReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            updated.updatedAt = now
            snapshot.transactions[index] = updated
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: updated.userId,
                    action: .transactionReportedIncorrect,
                    detail: "Reported transaction \(updated.externalReference): \(updated.incorrectReportReason ?? "")",
                    entityId: updated.id,
                    timestamp: now
                )
            )
            return updated
        }
    }
}

public struct LocalLedgerRepository: LedgerRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchEntries() async throws -> [AllocationEntry] {
        try await store.read { snapshot in
            snapshot.ledgerEntries.sorted { lhs, rhs in
                if lhs.timestamp != rhs.timestamp {
                    return lhs.timestamp < rhs.timestamp
                }
                return lhs.sequenceNumber < rhs.sequenceNumber
            }
        }
    }

    public func appendEntries(_ entries: [AllocationEntry]) async throws -> [AllocationEntry] {
        for entry in entries {
            try ValidationService.validateFiniteDecimal(entry.amount, field: "entry.amount")
        }
        return try await store.mutate { snapshot in
            var sequenced: [AllocationEntry] = []
            sequenced.reserveCapacity(entries.count)
            for entry in entries {
                let assignedSeq = snapshot.nextLedgerSequence
                snapshot.nextLedgerSequence += 1
                let item = entry.withSequenceNumber(assignedSeq)
                snapshot.ledgerEntries.append(item)
                sequenced.append(item)
            }
            return sequenced
        }
    }

    public func hasProcessedReference(_ externalReference: String) async throws -> Bool {
        try await store.read { snapshot in
            snapshot.ledgerEntries.contains { $0.transactionReference == externalReference }
        }
    }
}

public struct LocalOrderRepository: OrderRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchOrders() async throws -> [InvestmentOrder] {
        try await store.read { snapshot in
            snapshot.orders.sorted { $0.createdAt > $1.createdAt }
        }
    }

    public func createOrGetByIdempotencyKey(_ order: InvestmentOrder) async throws -> InvestmentOrder {
        try ValidationService.validateFiniteDecimal(order.requestedUnits, field: "requestedUnits")
        try ValidationService.validateFiniteDecimal(order.totalOrderAmount, field: "totalOrderAmount")
        let now = Date()
        return try await store.mutate { snapshot in
            if let existing = snapshot.orders.first(where: { $0.idempotencyKey == order.idempotencyKey }) {
                snapshot.auditLogs.append(
                    AuditLogEntry(
                        userId: order.userId,
                        action: .orderDuplicateBlocked,
                        detail: "Idempotent return for duplicate key \(order.idempotencyKey)",
                        entityId: existing.id,
                        timestamp: now
                    )
                )
                return existing
            }
            snapshot.orders.append(order)
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: order.userId,
                    action: .orderCreated,
                    detail: "Created mock order for \(order.requestedUnits) units of \(order.symbol)",
                    entityId: order.id,
                    timestamp: now
                )
            )
            return order
        }
    }

    public func updateOrder(_ order: InvestmentOrder) async throws -> InvestmentOrder {
        let now = Date()
        return try await store.mutate { snapshot in
            guard let index = snapshot.orders.firstIndex(where: { $0.id == order.id }) else {
                throw RepositoryError.orderNotFound
            }
            var updated = order
            updated.updatedAt = now
            snapshot.orders[index] = updated
            snapshot.auditLogs.append(
                AuditLogEntry(
                    userId: updated.userId,
                    action: .orderStatusChanged,
                    detail: "Order \(updated.idempotencyKey) transitioned to \(updated.status.rawValue)",
                    entityId: updated.id,
                    timestamp: now
                )
            )
            return updated
        }
    }
}

public struct LocalHoldingRepository: HoldingRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchHolding() async throws -> Holding? {
        try await store.read { $0.holding }
    }

    public func saveHolding(_ holding: Holding) async throws -> Holding {
        try ValidationService.validateFiniteDecimal(holding.totalUnits, field: "holding.totalUnits")
        try ValidationService.validateFiniteDecimal(holding.totalInvestedCost, field: "holding.totalInvestedCost")
        try ValidationService.validateFiniteDecimal(holding.currentMarketPrice, field: "holding.currentMarketPrice")
        return try await store.mutate { snapshot in
            snapshot.holding = holding
            return holding
        }
    }
}

public struct LocalNotificationRepository: NotificationRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchNotifications() async throws -> [AppNotification] {
        try await store.read { snapshot in
            snapshot.notifications.sorted { $0.timestamp > $1.timestamp }
        }
    }

    public func append(_ notification: AppNotification) async throws {
        try await store.mutate { snapshot in
            snapshot.notifications.append(notification)
        }
    }

    public func markRead(id: UUID) async throws {
        try await store.mutate { snapshot in
            guard let index = snapshot.notifications.firstIndex(where: { $0.id == id }) else {
                return
            }
            snapshot.notifications[index].isRead = true
        }
    }

    public func clearAll() async throws {
        try await store.mutate { snapshot in
            snapshot.notifications.removeAll()
        }
    }

    public func fetchPreferences() async throws -> NotificationPreferences {
        try await store.read { $0.notificationPreferences }
    }

    public func updatePreferences(_ preferences: NotificationPreferences) async throws -> NotificationPreferences {
        try await store.mutate { snapshot in
            snapshot.notificationPreferences = preferences
            return preferences
        }
    }
}

public struct LocalAuditLogRepository: AuditLogRepositoryProtocol, Sendable {
    private let store: LocalStore

    public init(store: LocalStore) {
        self.store = store
    }

    public func fetchLogs() async throws -> [AuditLogEntry] {
        try await store.read { snapshot in
            snapshot.auditLogs.sorted { $0.timestamp > $1.timestamp }
        }
    }

    public func append(_ entry: AuditLogEntry) async throws {
        try await store.mutate { snapshot in
            snapshot.auditLogs.append(entry)
        }
    }
}
