import Foundation

public protocol KeychainServiceProtocol: Sendable {
    func save(data: Data, forKey key: String) async throws
    func load(forKey key: String) async throws -> Data?
    func delete(forKey key: String) async throws
    func clearAll() async throws
}

public protocol AuthRepositoryProtocol: Sendable {
    func register(
        fullName: String,
        email: String,
        mobileNumber: String,
        password: String,
        acceptedTerms: Bool
    ) async throws -> User
    func login(emailOrMobile: String, password: String) async throws -> User
    func verifyOTP(code: String) async throws -> User
    func logout() async throws
    func currentSessionUserId() async throws -> UUID?
    func deleteAccount() async throws
}

public protocol UserPreferencesRepositoryProtocol: Sendable {
    func getUser() async throws -> User?
    func updatePreferences(_ preferences: FinancialPreferences) async throws -> User
    func acknowledgeRisk() async throws -> User
    func setGlobalRulesPaused(_ paused: Bool) async throws -> User
    func setDataSourceConnected(_ connected: Bool, consentGranted: Bool) async throws -> User
    func fetchAvailableFunding() async throws -> Decimal
    func updateAvailableFunding(_ amount: Decimal) async throws
    func deleteSimulatedData() async throws
}

public protocol RuleRepositoryProtocol: Sendable {
    func fetchRules() async throws -> [AllocationRule]
    func saveRule(_ rule: AllocationRule) async throws -> AllocationRule
    func deleteRule(id: UUID) async throws
    func setRuleStatus(id: UUID, status: RuleStatus) async throws -> AllocationRule
}

public protocol TransactionRepositoryProtocol: Sendable {
    func fetchTransactions() async throws -> [Transaction]
    func upsertTransaction(_ transaction: Transaction) async throws -> Transaction
    func updateCategory(transactionId: UUID, category: SpendCategory, confirmed: Bool) async throws -> Transaction
    func reportIncorrect(transactionId: UUID, reason: String) async throws -> Transaction
}

public protocol LedgerRepositoryProtocol: Sendable {
    func fetchEntries() async throws -> [AllocationEntry]
    func appendEntries(_ entries: [AllocationEntry]) async throws -> [AllocationEntry]
    func hasProcessedReference(_ externalReference: String) async throws -> Bool
}

public protocol OrderRepositoryProtocol: Sendable {
    func fetchOrders() async throws -> [InvestmentOrder]
    func createOrGetByIdempotencyKey(_ order: InvestmentOrder) async throws -> InvestmentOrder
    func updateOrder(_ order: InvestmentOrder) async throws -> InvestmentOrder
}

public protocol HoldingRepositoryProtocol: Sendable {
    func fetchHolding() async throws -> Holding?
    func saveHolding(_ holding: Holding) async throws -> Holding
}

public protocol NotificationRepositoryProtocol: Sendable {
    func fetchNotifications() async throws -> [AppNotification]
    func append(_ notification: AppNotification) async throws
    func markRead(id: UUID) async throws
    func clearAll() async throws
    func fetchPreferences() async throws -> NotificationPreferences
    func updatePreferences(_ preferences: NotificationPreferences) async throws -> NotificationPreferences
}

public protocol MarketDataProviderProtocol: Sendable {
    func currentGoldBeesQuote() async throws -> GoldBeesQuote?
    func estimatedCharges(forUnits units: Decimal, pricePerUnit: Decimal) async -> Decimal
    func historicalSeries(timeframe: PortfolioTimeframe) async throws -> [PortfolioDataPoint]
    func setSimulatedUnavailable(_ unavailable: Bool) async
}

public protocol AuditLogRepositoryProtocol: Sendable {
    func fetchLogs() async throws -> [AuditLogEntry]
    func append(_ entry: AuditLogEntry) async throws
}
