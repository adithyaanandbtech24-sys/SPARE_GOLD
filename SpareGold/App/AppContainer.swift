import Foundation
import Observation

@Observable
@MainActor
public final class AppContainer {
    public let launchMode: LaunchMode
    public let keychain: any KeychainServiceProtocol
    public let localStore: LocalStore

    public let authRepository: any AuthRepositoryProtocol
    public let userPreferencesRepository: any UserPreferencesRepositoryProtocol
    public let ruleRepository: any RuleRepositoryProtocol
    public let transactionRepository: any TransactionRepositoryProtocol
    public let ledgerRepository: any LedgerRepositoryProtocol
    public let orderRepository: any OrderRepositoryProtocol
    public let holdingRepository: any HoldingRepositoryProtocol
    public let notificationRepository: any NotificationRepositoryProtocol
    public let marketDataProvider: any MarketDataProviderProtocol
    public let auditLogRepository: any AuditLogRepositoryProtocol

    public let allocationEngine: AllocationEngine
    public let orderExecutionEngine: OrderExecutionEngine
    public let balanceSummaryService: BalanceSummaryService
    public let allocationCoordinator: AllocationCoordinator

    public private(set) var initialUser: User?
    public private(set) var isSessionAuthenticated: Bool

    public init(launchMode: LaunchMode = LocalStore.resolveLaunchMode()) {
        self.launchMode = launchMode
        let systemKeychain = KeychainService()
        self.keychain = systemKeychain

        let storeURL = LocalStore.defaultStoreURL()
        let initialSnapshot = (try? LocalStore.prepareSynchronously(
            storeURL: storeURL,
            keychain: systemKeychain,
            launchMode: launchMode
        )) ?? .empty

        let store = LocalStore(
            storeURL: storeURL,
            keychain: systemKeychain,
            launchMode: launchMode,
            prebootstrappedSnapshot: initialSnapshot
        )
        self.localStore = store

        let userPrefsRepo = LocalUserPreferencesRepository(store: store)
        let ruleRepo = LocalRuleRepository(store: store)
        let txRepo = LocalTransactionRepository(store: store)
        let ledgerRepo = LocalLedgerRepository(store: store)
        let orderRepo = LocalOrderRepository(store: store)
        let holdingRepo = LocalHoldingRepository(store: store)
        let notificationRepo = LocalNotificationRepository(store: store)
        let marketProvider = GoldBeESMockMarketDataProvider()
        let auditRepo = LocalAuditLogRepository(store: store)

        self.authRepository = LocalAuthRepository(store: store, keychain: systemKeychain)
        self.userPreferencesRepository = userPrefsRepo
        self.ruleRepository = ruleRepo
        self.transactionRepository = txRepo
        self.ledgerRepository = ledgerRepo
        self.orderRepository = orderRepo
        self.holdingRepository = holdingRepo
        self.notificationRepository = notificationRepo
        self.marketDataProvider = marketProvider
        self.auditLogRepository = auditRepo

        let allocEngine = AllocationEngine()
        let orderEngine = OrderExecutionEngine()
        let balanceService = BalanceSummaryService(
            orderExecutionEngine: orderEngine,
            allocationEngine: allocEngine
        )
        self.allocationEngine = allocEngine
        self.orderExecutionEngine = orderEngine
        self.balanceSummaryService = balanceService
        self.allocationCoordinator = AllocationCoordinator(
            transactionRepository: txRepo,
            ruleRepository: ruleRepo,
            ledgerRepository: ledgerRepo,
            orderRepository: orderRepo,
            holdingRepository: holdingRepo,
            userPreferencesRepository: userPrefsRepo,
            notificationRepository: notificationRepo,
            auditLogRepository: auditRepo,
            marketDataProvider: marketProvider,
            allocationEngine: allocEngine,
            orderExecutionEngine: orderEngine,
            balanceSummaryService: balanceService
        )

        self.initialUser = initialSnapshot.user
        if let user = initialSnapshot.user,
           let sessionData = try? systemKeychain.loadSync(forKey: KeychainKeys.sessionUserId),
           let sessionString = String(data: sessionData, encoding: .utf8),
           UUID(uuidString: sessionString) == user.id {
            self.isSessionAuthenticated = true
        } else {
            self.isSessionAuthenticated = false
        }
    }
}
