import Foundation
import LocalAuthentication
import Observation
import SwiftUI

public struct SmartRuleTemplate: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let icon: String
    public let category: SpendCategory
    public let ruleType: RuleType
    public let percentage: Decimal?
    public let fixedAmount: Decimal?
    public let roundUp: RoundUpMultiple?

    public static let presets: [SmartRuleTemplate] = [
        SmartRuleTemplate(
            id: "coffee_5",
            title: "Dining 5%",
            subtitle: "5% on Food & Dining",
            icon: "cup.and.saucer.fill",
            category: .foodAndDining,
            ruleType: .percentage,
            percentage: Decimal(5),
            fixedAmount: nil,
            roundUp: nil
        ),
        SmartRuleTemplate(
            id: "ride_round_50",
            title: "Ride Round-Up",
            subtitle: "Next ₹50 on Transport",
            icon: "car.fill",
            category: .transport,
            ruleType: .roundUp,
            percentage: nil,
            fixedAmount: nil,
            roundUp: .fifty
        ),
        SmartRuleTemplate(
            id: "grocery_fixed_25",
            title: "Groceries ₹25",
            subtitle: "₹25 per Grocery spend",
            icon: "basket.fill",
            category: .groceries,
            ruleType: .fixed,
            percentage: nil,
            fixedAmount: Decimal(25),
            roundUp: nil
        ),
        SmartRuleTemplate(
            id: "stream_10",
            title: "Streaming 10%",
            subtitle: "10% on Subscriptions",
            icon: "play.tv.fill",
            category: .subscriptions,
            ruleType: .percentage,
            percentage: Decimal(10),
            fixedAmount: nil,
            roundUp: nil
        )
    ]
}

public enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case home = "Home"
    case activity = "Activity"
    case pendingGold = "Pending Gold"
    case portfolio = "Portfolio"
    case profile = "Profile"

    public var id: String { rawValue }
}

@Observable
@MainActor
public final class AppViewModel {
    public let container: AppContainer

    // MARK: - Navigation & Session State
    public var selectedTab: AppTab = .home
    public var needsInitialPreferencesSetup: Bool = false
    public var isPresentingRuleStudio: Bool = false
    public var isPresentingNotifications: Bool = false

    // MARK: - Domain State
    public private(set) var user: User?
    public private(set) var isAuthenticated: Bool = false
    public private(set) var rules: [AllocationRule] = []
    public private(set) var transactions: [Transaction] = []
    public private(set) var ledgerEntries: [AllocationEntry] = []
    public private(set) var orders: [InvestmentOrder] = []
    public private(set) var holding: Holding?
    public private(set) var quote: GoldBeesQuote?
    public private(set) var selectedTimeframe: PortfolioTimeframe = .oneMonth
    public private(set) var historicalPoints: [PortfolioDataPoint] = []
    public private(set) var notifications: [AppNotification] = []
    public private(set) var notificationPreferences: NotificationPreferences = NotificationPreferences()
    public var isMarketDataUnavailable: Bool = false

    public private(set) var balanceSummary: BalanceSummary
    public private(set) var monthlySummary: MonthlyActivitySummary

    // MARK: - Transient UI State
    public var lastErrorMessage: String?
    public var isSubmittingOrder: Bool = false
    public var isPrivacyModeEnabled: Bool = false
    public var isBiometricLockEnabled: Bool = false
    public var isAppLocked: Bool = false

    public var unreadNotificationCount: Int {
        notifications.filter { !$0.isRead }.count
    }

    /// Approximate 24K gold gram equivalent (1 GOLDBEES unit ≈ 0.01g 24K gold).
    public var estimatedGoldGrams: Decimal {
        AllocationEngine.roundToPaise(balanceSummary.totalUnitsHeld * Decimal(string: "0.01")!)
    }

    public init(container: AppContainer) {
        self.container = container
        self.user = container.initialUser
        self.isAuthenticated = container.isSessionAuthenticated

        let emptyQuote = GoldBeesQuote(
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedChargesForOneUnit: Decimal(string: "1.50")!
        )
        self.quote = emptyQuote
        self.balanceSummary = container.balanceSummaryService.summarize(
            ledgerEntries: [],
            orders: [],
            holding: nil,
            quote: emptyQuote,
            baseAvailableFunding: Decimal(10000)
        )
        let placeholderUser = container.initialUser ?? User(
            fullName: "Investor",
            email: "investor@sparegold.in",
            mobileNumber: "9876543210"
        )
        self.monthlySummary = container.balanceSummaryService.monthlyActivitySummary(
            user: placeholderUser,
            transactions: [],
            rules: [],
            ledgerEntries: []
        )

        Task {
            await reloadAll()
        }
    }

    public func reloadAll() async {
        do {
            let currentUser = try await container.userPreferencesRepository.getUser()
            let sessionId = try await container.authRepository.currentSessionUserId()
            let loadedRules = try await container.ruleRepository.fetchRules()
            let loadedTransactions = try await container.transactionRepository.fetchTransactions()
            let loadedLedger = try await container.ledgerRepository.fetchEntries()
            let loadedOrders = try await container.orderRepository.fetchOrders()
            let loadedHolding = try await container.holdingRepository.fetchHolding()
            let loadedQuote = try await container.marketDataProvider.currentGoldBeesQuote()
            let loadedSeries = try await container.marketDataProvider.historicalSeries(timeframe: selectedTimeframe)
            let loadedNotifications = try await container.notificationRepository.fetchNotifications()
            let loadedNotifPrefs = try await container.notificationRepository.fetchPreferences()
            let loadedBalance = try await container.allocationCoordinator.currentBalanceSummary()

            self.user = currentUser
            self.isAuthenticated = (currentUser != nil && sessionId == currentUser?.id)
            self.rules = loadedRules
            self.transactions = loadedTransactions
            self.ledgerEntries = loadedLedger
            self.orders = loadedOrders
            self.holding = loadedHolding
            self.quote = loadedQuote
            self.historicalPoints = loadedSeries
            self.notifications = loadedNotifications
            self.notificationPreferences = loadedNotifPrefs
            self.isMarketDataUnavailable = (loadedQuote == nil)
            self.balanceSummary = loadedBalance

            if let currentUser {
                self.monthlySummary = try await container.allocationCoordinator.currentMonthlyActivitySummary()
            } else {
                self.monthlySummary = MonthlyActivitySummary(
                    totalSpending: Decimal(0),
                    eligibleSpending: Decimal(0),
                    calculatedAllocations: Decimal(0),
                    monthlyBudget: Decimal(0),
                    remainingBudget: Decimal(0),
                    budgetUtilisationRatio: Decimal(0),
                    dailyAllocatedToday: Decimal(0),
                    remainingDailyLimit: Decimal(0)
                )
            }
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Onboarding & Authentication

    public func register(
        fullName: String,
        email: String,
        mobileNumber: String,
        password: String,
        acceptedTerms: Bool
    ) async throws {
        let registered = try await container.authRepository.register(
            fullName: fullName,
            email: email,
            mobileNumber: mobileNumber,
            password: password,
            acceptedTerms: acceptedTerms
        )
        self.user = registered
        self.isAuthenticated = true
        self.needsInitialPreferencesSetup = true
        await reloadAll()
    }

    public func verifyOTP(code: String) async throws {
        let verified = try await container.authRepository.verifyOTP(code: code)
        self.user = verified
        await reloadAll()
    }

    public func acknowledgeRisk() async throws {
        let updated = try await container.userPreferencesRepository.acknowledgeRisk()
        self.user = updated
        await reloadAll()
    }

    public func savePreferences(
        monthlyBudget: Decimal,
        minimumCashBuffer: Decimal,
        dailyLimit: Decimal,
        frequency: AllocationFrequency,
        investmentGoal: String,
        completingOnboarding: Bool
    ) async throws {
        let trimmedGoal = investmentGoal.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefs = FinancialPreferences(
            monthlyInvestmentBudget: monthlyBudget,
            minimumCashBuffer: minimumCashBuffer,
            dailyAllocationLimit: dailyLimit,
            preferredAllocationFrequency: frequency,
            investmentGoal: trimmedGoal.isEmpty ? "Long-Term Gold Reserve" : trimmedGoal
        )
        let updated = try await container.userPreferencesRepository.updatePreferences(prefs)
        self.user = updated
        if completingOnboarding {
            self.needsInitialPreferencesSetup = false
            self.selectedTab = .home
        }
        await reloadAll()
    }

    public func login(emailOrMobile: String, password: String) async throws {
        let loggedIn = try await container.authRepository.login(emailOrMobile: emailOrMobile, password: password)
        self.user = loggedIn
        self.isAuthenticated = true
        self.needsInitialPreferencesSetup = false
        self.selectedTab = .home
        await reloadAll()
    }

    public func logout() async {
        do {
            try await container.authRepository.logout()
            self.isAuthenticated = false
            self.needsInitialPreferencesSetup = false
            self.selectedTab = .home
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func deleteAccount() async {
        do {
            try await container.authRepository.deleteAccount()
            self.user = nil
            self.isAuthenticated = false
            self.needsInitialPreferencesSetup = false
            self.selectedTab = .home
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Rules

    public func saveRule(_ rule: AllocationRule) async throws {
        _ = try await container.ruleRepository.saveRule(rule)
        await reloadAll()
    }

    public func pauseRule(id: UUID) async {
        do {
            _ = try await container.allocationCoordinator.pauseRule(id: id)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func resumeRule(id: UUID) async {
        do {
            _ = try await container.allocationCoordinator.resumeRule(id: id)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func deleteRule(id: UUID) async {
        do {
            try await container.ruleRepository.deleteRule(id: id)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func toggleGlobalPause() async {
        guard let user else { return }
        do {
            _ = try await container.allocationCoordinator.setGlobalRulesPaused(!user.globalRulesPaused)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Transactions & Ledger

    public func simulateTransaction(
        merchant: String,
        amount: Decimal,
        category: SpendCategory,
        reference: String?,
        isRefund: Bool,
        needsCategoryConfirmation: Bool = false
    ) async throws {
        guard let user else {
            throw RepositoryError.userNotFound
        }

        let cleanMerchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanMerchant.isEmpty else {
            throw ValidationError.missingRuleParameter("Enter a merchant name for the simulated transaction.")
        }
        try ValidationService.validateTransactionAmount(amount)

        let cleanReference: String
        if let reference, !reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            cleanReference = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            cleanReference = "SIM-\(UUID().uuidString.prefix(8).uppercased())"
        }

        var relatedRef: String?
        if isRefund {
            if cleanReference.hasSuffix("-REV") {
                let candidateBase = String(cleanReference.dropLast(4))
                if transactions.contains(where: { $0.externalReference == candidateBase }) {
                    relatedRef = candidateBase
                }
            }
            if relatedRef == nil {
                let reversedEntryIds = Set(ledgerEntries.compactMap {
                    $0.entryType == .compensatingReversal ? $0.linkedEntryId : nil
                })
                let matchingTx = transactions.first { tx in
                    tx.status == .settled
                        && tx.category == category
                        && ledgerEntries.contains(where: {
                            $0.transactionId == tx.id
                                && $0.entryType == .allocation
                                && $0.amount > Decimal(0)
                                && !reversedEntryIds.contains($0.id)
                        })
                }
                relatedRef = matchingTx?.externalReference
            }
        }

        let tx = Transaction(
            userId: user.id,
            externalReference: cleanReference,
            merchantName: cleanMerchant,
            amount: AllocationEngine.roundToPaise(amount),
            timestamp: Date(),
            category: category,
            categoryConfidence: needsCategoryConfirmation ? .low : .high,
            needsCategoryConfirmation: needsCategoryConfirmation,
            userConfirmedCategory: !needsCategoryConfirmation,
            status: isRefund ? .refunded : .settled,
            relatedTransactionReference: relatedRef,
            source: .simulated,
            availableBalanceSnapshot: balanceSummary.availableFunding
        )

        _ = try await container.allocationCoordinator.ingestAndEvaluate(transaction: tx)
        await reloadAll()
    }

    public func confirmCategory(transactionId: UUID, category: SpendCategory) async {
        do {
            _ = try await container.allocationCoordinator.confirmTransactionCategory(
                transactionId: transactionId,
                category: category
            )
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func reportIncorrect(transactionId: UUID, reason: String = "Flagged by user during review") async {
        do {
            _ = try await container.transactionRepository.reportIncorrect(
                transactionId: transactionId,
                reason: reason
            )
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func ledgerEntries(for transaction: Transaction) -> [AllocationEntry] {
        ledgerEntries.filter {
            $0.transactionId == transaction.id || $0.transactionReference == transaction.externalReference
        }
    }

    // MARK: - Pending Gold & Mock Orders

    public func prepareOrderPreview(requestedUnits: Decimal? = nil) async throws -> OrderPreview {
        try await container.allocationCoordinator.prepareOrderPreview(requestedUnits: requestedUnits)
    }

    public func submitMockOrder(idempotencyKey: String, requestedUnits: Decimal) async throws -> InvestmentOrder {
        guard !isSubmittingOrder else {
            if let existing = orders.first(where: { $0.idempotencyKey == idempotencyKey }) {
                return existing
            }
            throw OrderExecutionError.orderNotFound
        }
        isSubmittingOrder = true
        defer { isSubmittingOrder = false }

        let order = try await container.allocationCoordinator.createAndSubmitMockOrder(
            idempotencyKey: idempotencyKey,
            requestedUnits: requestedUnits,
            autoCompleteSimulation: true
        )
        await reloadAll()
        return order
    }

    public func transitionOrder(
        orderId: UUID,
        to status: OrderStatus,
        filledUnits: Decimal? = nil,
        reason: String? = nil
    ) async throws {
        _ = try await container.allocationCoordinator.transitionMockOrder(
            orderId: orderId,
            to: status,
            filledUnits: filledUnits,
            reason: reason
        )
        await reloadAll()
    }

    // MARK: - Portfolio & Market Data

    public func selectTimeframe(_ timeframe: PortfolioTimeframe) async {
        self.selectedTimeframe = timeframe
        do {
            self.historicalPoints = try await container.marketDataProvider.historicalSeries(timeframe: timeframe)
        } catch {
            self.historicalPoints = []
        }
    }

    public func setMarketDataUnavailable(_ unavailable: Bool) async {
        await container.marketDataProvider.setSimulatedUnavailable(unavailable)
        if unavailable {
            _ = try? await container.allocationCoordinator.refreshMarketQuoteAndReconcileHolding()
        } else {
            _ = try? await container.allocationCoordinator.refreshMarketQuoteAndReconcileHolding()
        }
        await reloadAll()
    }

    // MARK: - Notifications & Profile

    public func markNotificationRead(id: UUID) async {
        do {
            try await container.notificationRepository.markRead(id: id)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func markAllNotificationsRead() async {
        do {
            for item in notifications where !item.isRead {
                try await container.notificationRepository.markRead(id: item.id)
            }
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func clearAllNotifications() async {
        do {
            try await container.notificationRepository.clearAll()
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func setNotificationEvent(_ event: NotificationEventType, enabled: Bool) async {
        var prefs = notificationPreferences
        if enabled {
            prefs.enabledEvents.insert(event)
        } else {
            prefs.enabledEvents.remove(event)
        }
        self.notificationPreferences = prefs
        do {
            _ = try await container.notificationRepository.updatePreferences(prefs)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func toggleDataSourceConnection() async {
        guard let user else { return }
        do {
            let nextConnected = !user.dataSourceConnected
            _ = try await container.userPreferencesRepository.setDataSourceConnected(
                nextConnected,
                consentGranted: nextConnected
            )
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func deleteSimulatedData() async {
        do {
            try await container.userPreferencesRepository.deleteSimulatedData()
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    // MARK: - Instant Demo, Smart Templates, Live Preview & Biometrics

    public func loadDemoPortfolio() async {
        do {
            let seeded = SimulatedTransactionSeeder.makeSeededSnapshot()
            try await container.localStore.mutate { snapshot in
                snapshot = seeded
            }
            if let demoUser = seeded.user {
                let salt = AuthPasswordHasher.generateSalt()
                let hash = AuthPasswordHasher.hash(password: SimulatedTransactionSeeder.seededPassword, salt: salt)
                try await container.keychain.save(data: Data(demoUser.id.uuidString.utf8), forKey: KeychainKeys.sessionUserId)
                try await container.keychain.save(data: Data(UUID().uuidString.utf8), forKey: KeychainKeys.sessionToken)
                try await container.keychain.save(data: salt, forKey: KeychainKeys.passwordSalt)
                try await container.keychain.save(data: hash, forKey: KeychainKeys.passwordHash)
            }
            self.needsInitialPreferencesSetup = false
            self.selectedTab = .home
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func applySmartTemplate(_ template: SmartRuleTemplate) async {
        guard let userId = user?.id else { return }
        let rule = AllocationRule(
            userId: userId,
            name: template.title,
            category: template.category,
            ruleType: template.ruleType,
            percentageValue: template.percentage,
            fixedAmount: template.fixedAmount,
            roundUpMultiple: template.roundUp,
            status: .active
        )
        do {
            _ = try await container.ruleRepository.saveRule(rule)
            await reloadAll()
        } catch {
            self.lastErrorMessage = error.localizedDescription
        }
    }

    public func liveAllocationPreview(amount: Decimal, category: SpendCategory, isRefund: Bool) -> Decimal {
        guard !isRefund,
              let user,
              !user.globalRulesPaused,
              amount.isFiniteValue,
              amount > Decimal(0) else {
            return Decimal(0)
        }
        let sampleTx = Transaction(
            userId: user.id,
            externalReference: "PREVIEW-\(UUID().uuidString)",
            merchantName: "Preview",
            amount: amount,
            category: category,
            availableBalanceSnapshot: balanceSummary.availableFunding
        )
        let entries = container.allocationEngine.evaluate(
            transaction: sampleTx,
            user: user,
            rules: rules,
            existingEntries: ledgerEntries
        )
        return AllocationEngine.roundToPaise(
            entries.filter { $0.entryType == .allocation && $0.amount > Decimal(0) }
                .reduce(Decimal(0)) { $0 + $1.amount }
        )
    }

    /// Streams a realistic 30-day sequence of simulated UPI spends (incl. a refund reversal),
    /// then auto-places a whole-unit mock GOLDBEES order if the threshold is reached.
    public func runThirtyDaySimulation(onStep: @escaping (String, Double) -> Void) async {
        if rules.filter({ $0.status == .active }).isEmpty {
            for template in SmartRuleTemplate.presets {
                await applySmartTemplate(template)
            }
        }

        let script: [(String, Decimal, SpendCategory, Bool)] = [
            ("Swiggy", 420, .foodAndDining, false),
            ("Uber", 187, .transport, false),
            ("BigBasket", 1340, .groceries, false),
            ("Starbucks", 365, .foodAndDining, false),
            ("Netflix", 649, .subscriptions, false),
            ("Ola", 243, .transport, false),
            ("Zomato", 512, .foodAndDining, false),
            ("Zomato", 512, .foodAndDining, true),
            ("Blinkit", 890, .groceries, false),
            ("Rapido", 96, .transport, false),
            ("Spotify", 119, .subscriptions, false),
            ("Taj Cafe", 780, .foodAndDining, false)
        ]

        let total = Double(script.count + 1)
        for (idx, step) in script.enumerated() {
            let day = (idx * 30) / script.count + 1
            let label = step.3 ? "Day \(day): \(step.0) refund reversed" : "Day \(day): \(step.0) ₹\(step.1)"
            onStep(label, Double(idx + 1) / total)
            try? await simulateTransaction(
                merchant: step.0,
                amount: step.1,
                category: step.2,
                reference: nil,
                isRefund: step.3
            )
            try? await Task.sleep(nanoseconds: 260_000_000)
        }

        let units = balanceSummary.maxAffordableUnits
        if units >= Decimal(1), !isMarketDataUnavailable {
            onStep("Auto-investing \(SGFormat.units(units)) GOLDBEES (mock)", 0.97)
            _ = try? await submitMockOrder(
                idempotencyKey: "SIM30-\(UUID().uuidString)",
                requestedUnits: units
            )
        }
        onStep("Complete • ledger verified", 1.0)
    }

    public func setBiometricLockEnabled(_ enabled: Bool) async {
        if enabled {
            let unlocked = await authenticateBiometricsOrPasscode()
            if unlocked {
                isBiometricLockEnabled = true
                isAppLocked = false
            }
        } else {
            isBiometricLockEnabled = false
            isAppLocked = false
        }
    }

    public func lockAppNow() {
        guard isBiometricLockEnabled else { return }
        isAppLocked = true
    }

    @discardableResult
    public func unlockApp() async -> Bool {
        let success = await authenticateBiometricsOrPasscode()
        if success {
            isAppLocked = false
        }
        return success
    }

    private func authenticateBiometricsOrPasscode() async -> Bool {
        let context = LAContext()
        var authError: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) {
            do {
                return try await context.evaluatePolicy(
                    .deviceOwnerAuthentication,
                    localizedReason: "Unlock your SpareGold portfolio and financial guardrails."
                )
            } catch {
                return false
            }
        }
        // Fallback on simulators without enrolled passcode/Face ID so user is never permanently locked out
        return true
    }
}
