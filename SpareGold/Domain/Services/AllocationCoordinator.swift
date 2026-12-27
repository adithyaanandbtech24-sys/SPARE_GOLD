import Foundation

public struct EvaluationResult: Sendable, Equatable {
    public let transaction: Transaction
    public let entries: [AllocationEntry]
    public let notifications: [AppNotification]
    public let balanceSummary: BalanceSummary

    public init(
        transaction: Transaction,
        entries: [AllocationEntry],
        notifications: [AppNotification],
        balanceSummary: BalanceSummary
    ) {
        self.transaction = transaction
        self.entries = entries
        self.notifications = notifications
        self.balanceSummary = balanceSummary
    }
}

public struct OrderPreview: Sendable, Equatable {
    public let quote: GoldBeesQuote
    public let requestedUnits: Decimal
    public let maxAffordableUnits: Decimal
    public let estimatedCharges: Decimal
    public let totalOrderAmount: Decimal
    public let balanceSummary: BalanceSummary

    public init(
        quote: GoldBeesQuote,
        requestedUnits: Decimal,
        maxAffordableUnits: Decimal,
        estimatedCharges: Decimal,
        totalOrderAmount: Decimal,
        balanceSummary: BalanceSummary
    ) {
        self.quote = quote
        self.requestedUnits = requestedUnits
        self.maxAffordableUnits = maxAffordableUnits
        self.estimatedCharges = estimatedCharges
        self.totalOrderAmount = totalOrderAmount
        self.balanceSummary = balanceSummary
    }
}

public actor AllocationCoordinator {
    private let transactionRepository: any TransactionRepositoryProtocol
    private let ruleRepository: any RuleRepositoryProtocol
    private let ledgerRepository: any LedgerRepositoryProtocol
    private let orderRepository: any OrderRepositoryProtocol
    private let holdingRepository: any HoldingRepositoryProtocol
    private let userPreferencesRepository: any UserPreferencesRepositoryProtocol
    private let notificationRepository: any NotificationRepositoryProtocol
    private let auditLogRepository: any AuditLogRepositoryProtocol
    private let marketDataProvider: any MarketDataProviderProtocol

    private let allocationEngine: AllocationEngine
    private let orderExecutionEngine: OrderExecutionEngine
    private let balanceSummaryService: BalanceSummaryService

    private var isSerialLocked = false
    private var serialWaiters: [CheckedContinuation<Void, Never>] = []

    public init(
        transactionRepository: any TransactionRepositoryProtocol,
        ruleRepository: any RuleRepositoryProtocol,
        ledgerRepository: any LedgerRepositoryProtocol,
        orderRepository: any OrderRepositoryProtocol,
        holdingRepository: any HoldingRepositoryProtocol,
        userPreferencesRepository: any UserPreferencesRepositoryProtocol,
        notificationRepository: any NotificationRepositoryProtocol,
        auditLogRepository: any AuditLogRepositoryProtocol,
        marketDataProvider: any MarketDataProviderProtocol,
        allocationEngine: AllocationEngine = AllocationEngine(),
        orderExecutionEngine: OrderExecutionEngine = OrderExecutionEngine(),
        balanceSummaryService: BalanceSummaryService = BalanceSummaryService()
    ) {
        self.transactionRepository = transactionRepository
        self.ruleRepository = ruleRepository
        self.ledgerRepository = ledgerRepository
        self.orderRepository = orderRepository
        self.holdingRepository = holdingRepository
        self.userPreferencesRepository = userPreferencesRepository
        self.notificationRepository = notificationRepository
        self.auditLogRepository = auditLogRepository
        self.marketDataProvider = marketDataProvider
        self.allocationEngine = allocationEngine
        self.orderExecutionEngine = orderExecutionEngine
        self.balanceSummaryService = balanceSummaryService
    }

    public func ingestAndEvaluate(transaction: Transaction) async throws -> EvaluationResult {
        try await withSerialAccess {
            guard let user = try await userPreferencesRepository.getUser() else {
                throw RepositoryError.userNotFound
            }

            let existingTransactions = try await transactionRepository.fetchTransactions()
            let existingEntries = try await ledgerRepository.fetchEntries()

            let hasDuplicateReferenceInTransactions = existingTransactions.contains {
                $0.externalReference == transaction.externalReference || $0.id == transaction.id
            }
            let hasDuplicateReferenceInLedger = existingEntries.contains {
                $0.transactionReference == transaction.externalReference || $0.transactionId == transaction.id
            }

            let persistedTransaction: Transaction
            if hasDuplicateReferenceInTransactions || hasDuplicateReferenceInLedger {
                // Do NOT blindly call upsertTransaction on duplicate externalReference (which would
                // overwrite existing records like tx4 that have no ledger entry). Let AllocationEngine
                // decide between .blockedDuplicate and .compensatingReversal (in-place reversal).
                let existingMatch = existingTransactions.first(where: {
                    $0.externalReference == transaction.externalReference || $0.id == transaction.id
                })
                persistedTransaction = existingMatch ?? transaction

                let rules = try await ruleRepository.fetchRules()
                let evaluatedEntries = allocationEngine.evaluate(
                    transaction: transaction,
                    user: user,
                    rules: rules,
                    existingEntries: hasDuplicateReferenceInLedger ? existingEntries : (existingEntries + [
                        AllocationEntry(
                            userId: user.id,
                            transactionId: persistedTransaction.id,
                            transactionReference: persistedTransaction.externalReference,
                            entryType: .evaluationBlocked,
                            amount: Decimal(0),
                            timestamp: persistedTransaction.timestamp,
                            outcome: .blockedCategoryIneligible,
                            formulaDescription: "Prior transaction exists without ledger allocation"
                        )
                    ]),
                    allowReevaluationFromDeferred: false
                )
                let sequenced = try await ledgerRepository.appendEntries(evaluatedEntries)

                if sequenced.contains(where: { $0.entryType == .compensatingReversal && $0.amount < Decimal(0) }) {
                    var updatedTransaction = persistedTransaction
                    updatedTransaction.status = transaction.status
                    updatedTransaction.relatedTransactionReference = transaction.relatedTransactionReference
                    if let snapshot = transaction.availableBalanceSnapshot {
                        updatedTransaction.availableBalanceSnapshot = snapshot
                    }
                    let storedReversal = try await transactionRepository.upsertTransaction(updatedTransaction)

                    let reversedTotal = AllocationEngine.roundToPaise(
                        sequenced
                            .filter { $0.entryType == .compensatingReversal }
                            .reduce(Decimal(0)) { $0 + (-$1.amount) }
                    )
                    var emittedNotifications: [AppNotification] = []
                    if let notif = try await emitNotificationIfEnabled(
                        userId: user.id,
                        eventType: .refundDetected,
                        title: "Refund Reversal Recorded",
                        message: "\(storedReversal.merchantName) reversal created a linked compensating entry (-₹\(reversedTotal)).",
                        relatedEntityId: sequenced.first(where: { $0.entryType == .compensatingReversal })?.id
                    ) {
                        emittedNotifications.append(notif)
                    }

                    try await auditLogRepository.append(
                        AuditLogEntry(
                            userId: user.id,
                            action: .transactionIngested,
                            detail: "Recorded in-place \(transaction.status.rawValue.lowercased()) reversal for \(storedReversal.externalReference)",
                            entityId: storedReversal.id
                        )
                    )
                    let summary = try await summarizeCurrentBalances()
                    return EvaluationResult(
                        transaction: storedReversal,
                        entries: sequenced,
                        notifications: emittedNotifications,
                        balanceSummary: summary
                    )
                }

                if sequenced.contains(where: { $0.outcome == .blockedDuplicate }) {
                    try await auditLogRepository.append(
                        AuditLogEntry(
                            userId: user.id,
                            action: .transactionDuplicateBlocked,
                            detail: "Blocked duplicate transaction reference \(transaction.externalReference)",
                            entityId: persistedTransaction.id
                        )
                    )
                }
                let summary = try await summarizeCurrentBalances()
                return EvaluationResult(
                    transaction: persistedTransaction,
                    entries: sequenced,
                    notifications: [],
                    balanceSummary: summary
                )
            }

            persistedTransaction = try await transactionRepository.upsertTransaction(transaction)
            return try await evaluatePersistedTransaction(
                persistedTransaction,
                user: user,
                existingEntries: existingEntries,
                allowReevaluationFromDeferred: false
            )
        }
    }

    public func confirmTransactionCategory(
        transactionId: UUID,
        category: SpendCategory
    ) async throws -> EvaluationResult {
        try await withSerialAccess {
            guard let user = try await userPreferencesRepository.getUser() else {
                throw RepositoryError.userNotFound
            }

            let updatedTransaction = try await transactionRepository.updateCategory(
                transactionId: transactionId,
                category: category,
                confirmed: true
            )
            let existingEntries = try await ledgerRepository.fetchEntries()

            return try await evaluatePersistedTransaction(
                updatedTransaction,
                user: user,
                existingEntries: existingEntries,
                allowReevaluationFromDeferred: true
            )
        }
    }

    public func pauseRule(id: UUID) async throws -> AllocationRule {
        try await withSerialAccess {
            let updatedRule = try await ruleRepository.setRuleStatus(id: id, status: .paused)
            if let user = try await userPreferencesRepository.getUser() {
                _ = try await emitNotificationIfEnabled(
                    userId: user.id,
                    eventType: .rulePaused,
                    title: "Allocation Rule Paused",
                    message: "Rule '\(updatedRule.name)' has been paused.",
                    relatedEntityId: updatedRule.id
                )
            }
            return updatedRule
        }
    }

    public func resumeRule(id: UUID) async throws -> AllocationRule {
        try await withSerialAccess {
            try await ruleRepository.setRuleStatus(id: id, status: .active)
        }
    }

    public func setGlobalRulesPaused(_ paused: Bool) async throws -> User {
        try await withSerialAccess {
            let updatedUser = try await userPreferencesRepository.setGlobalRulesPaused(paused)
            if paused {
                _ = try await emitNotificationIfEnabled(
                    userId: updatedUser.id,
                    eventType: .rulePaused,
                    title: "All Rules Paused",
                    message: "Global allocation rules have been paused. No new allocations will occur until resumed.",
                    relatedEntityId: updatedUser.id
                )
            }
            return updatedUser
        }
    }

    public func currentBalanceSummary() async throws -> BalanceSummary {
        try await withSerialAccess {
            try await summarizeCurrentBalances()
        }
    }

    public func currentMonthlyActivitySummary(referenceDate: Date = Date()) async throws -> MonthlyActivitySummary {
        try await withSerialAccess {
            guard let user = try await userPreferencesRepository.getUser() else {
                throw RepositoryError.userNotFound
            }
            let transactions = try await transactionRepository.fetchTransactions()
            let rules = try await ruleRepository.fetchRules()
            let ledgerEntries = try await ledgerRepository.fetchEntries()
            return balanceSummaryService.monthlyActivitySummary(
                user: user,
                transactions: transactions,
                rules: rules,
                ledgerEntries: ledgerEntries,
                referenceDate: referenceDate
            )
        }
    }

    public func prepareOrderPreview(requestedUnits: Decimal? = nil) async throws -> OrderPreview {
        try await withSerialAccess {
            let user = try await userPreferencesRepository.getUser()
            let quote = try await marketDataProvider.currentGoldBeesQuote()
            guard let quote else {
                if let user {
                    _ = try await emitNotificationIfEnabled(
                        userId: user.id,
                        eventType: .marketDataUnavailable,
                        title: "Gold BeES Market Data Unavailable",
                        message: "Unable to fetch simulated GOLDBEES quote. Order preview is paused."
                    )
                }
                throw OrderExecutionError.marketDataUnavailable
            }

            let summary = try await summarizeCurrentBalances()
            let units = requestedUnits ?? max(Decimal(1), summary.maxAffordableUnits)
            let estimatedCharges = await marketDataProvider.estimatedCharges(
                forUnits: units,
                pricePerUnit: quote.pricePerUnit
            )
            let totalOrderAmount = AllocationEngine.roundToPaise((units * quote.pricePerUnit) + estimatedCharges)

            return OrderPreview(
                quote: quote,
                requestedUnits: units,
                maxAffordableUnits: summary.maxAffordableUnits,
                estimatedCharges: estimatedCharges,
                totalOrderAmount: totalOrderAmount,
                balanceSummary: summary
            )
        }
    }

    public func createAndSubmitMockOrder(
        idempotencyKey: String,
        requestedUnits: Decimal,
        autoCompleteSimulation: Bool = false
    ) async throws -> InvestmentOrder {
        try await withSerialAccess {
            guard let user = try await userPreferencesRepository.getUser() else {
                throw RepositoryError.userNotFound
            }

            let existingOrders = try await orderRepository.fetchOrders()
            if let existing = existingOrders.first(where: { $0.idempotencyKey == idempotencyKey }) {
                return try await orderRepository.createOrGetByIdempotencyKey(existing)
            }

            guard let quote = try await marketDataProvider.currentGoldBeesQuote() else {
                _ = try await emitNotificationIfEnabled(
                    userId: user.id,
                    eventType: .marketDataUnavailable,
                    title: "Gold BeES Market Data Unavailable",
                    message: "Mock order could not be placed because market data is unavailable."
                )
                throw OrderExecutionError.marketDataUnavailable
            }

            let summary = try await summarizeCurrentBalances()
            let estimatedCharges = await marketDataProvider.estimatedCharges(
                forUnits: requestedUnits,
                pricePerUnit: quote.pricePerUnit
            )

            let draftOrder = try orderExecutionEngine.createOrder(
                userId: user.id,
                idempotencyKey: idempotencyKey,
                requestedUnits: requestedUnits,
                quote: quote,
                estimatedCharges: estimatedCharges,
                pendingGoldBalance: summary.calculatedAllocation,
                availableFunding: summary.availableFunding,
                existingOrders: existingOrders
            )

            let createdOrder = try await orderRepository.createOrGetByIdempotencyKey(draftOrder)
            guard createdOrder.id == draftOrder.id else {
                return createdOrder
            }

            let currentFunding = try await userPreferencesRepository.fetchAvailableFunding()
            let updatedFunding = max(Decimal(0), AllocationEngine.roundToPaise(currentFunding - createdOrder.totalOrderAmount))
            try await userPreferencesRepository.updateAvailableFunding(updatedFunding)

            var currentOrder = try await transitionMockOrderInternal(
                orderId: createdOrder.id,
                to: .submitted,
                note: "Mock order submitted"
            )

            if autoCompleteSimulation {
                currentOrder = try await transitionMockOrderInternal(
                    orderId: currentOrder.id,
                    to: .acknowledged,
                    note: "Mock order acknowledged"
                )
                currentOrder = try await transitionMockOrderInternal(
                    orderId: currentOrder.id,
                    to: .filled,
                    note: "Simulated fill complete"
                )
            }

            return currentOrder
        }
    }

    public func transitionMockOrder(
        orderId: UUID,
        to targetStatus: OrderStatus,
        filledUnits: Decimal? = nil,
        reason: String? = nil,
        note: String? = nil
    ) async throws -> InvestmentOrder {
        try await withSerialAccess {
            try await transitionMockOrderInternal(
                orderId: orderId,
                to: targetStatus,
                filledUnits: filledUnits,
                reason: reason,
                note: note
            )
        }
    }

    public func refreshMarketQuoteAndReconcileHolding() async throws -> GoldBeesQuote? {
        try await withSerialAccess {
            let user = try await userPreferencesRepository.getUser()
            guard let quote = try await marketDataProvider.currentGoldBeesQuote() else {
                if let user {
                    _ = try await emitNotificationIfEnabled(
                        userId: user.id,
                        eventType: .marketDataUnavailable,
                        title: "Market Data Unavailable",
                        message: "Simulated Gold BeES market quote is currently unavailable."
                    )
                }
                return nil
            }

            if var holding = try await holdingRepository.fetchHolding() {
                holding.currentMarketPrice = AllocationEngine.roundToPaise(quote.pricePerUnit)
                holding.lastUpdatedAt = quote.timestamp
                _ = try await holdingRepository.saveHolding(holding)
            }

            return quote
        }
    }

    // MARK: - Internal Serial Mutex & Orchestration Helpers

    private func acquireSerialLock() async {
        if !isSerialLocked {
            isSerialLocked = true
            return
        }
        await withCheckedContinuation { continuation in
            serialWaiters.append(continuation)
        }
    }

    private func releaseSerialLock() {
        if !serialWaiters.isEmpty {
            let next = serialWaiters.removeFirst()
            next.resume()
        } else {
            isSerialLocked = false
        }
    }

    private func withSerialAccess<T: Sendable>(
        _ operation: () async throws -> T
    ) async rethrows -> T {
        await acquireSerialLock()
        defer { releaseSerialLock() }
        return try await operation()
    }

    private func summarizeCurrentBalances() async throws -> BalanceSummary {
        let ledgerEntries = try await ledgerRepository.fetchEntries()
        let orders = try await orderRepository.fetchOrders()
        let holding = try await holdingRepository.fetchHolding()
        let quote = try await marketDataProvider.currentGoldBeesQuote()
        let availableFunding = try await userPreferencesRepository.fetchAvailableFunding()

        return await summarizeWithProvider(
            ledgerEntries: ledgerEntries,
            orders: orders,
            holding: holding,
            quote: quote,
            baseAvailableFunding: availableFunding
        )
    }

    private func transitionMockOrderInternal(
        orderId: UUID,
        to targetStatus: OrderStatus,
        filledUnits: Decimal? = nil,
        reason: String? = nil,
        note: String? = nil
    ) async throws -> InvestmentOrder {
        let orders = try await orderRepository.fetchOrders()
        guard let previousOrder = orders.first(where: { $0.id == orderId }) else {
            throw OrderExecutionError.orderNotFound
        }

        let transitioned = try orderExecutionEngine.transition(
            order: previousOrder,
            to: targetStatus,
            filledUnits: filledUnits,
            reason: reason,
            note: note
        )

        let persistedOrder = try await orderRepository.updateOrder(transitioned)

        if persistedOrder.filledUnits != previousOrder.filledUnits
            || persistedOrder.filledAmount != previousOrder.filledAmount {
            let existingHolding = try await holdingRepository.fetchHolding()
            let quote = try? await marketDataProvider.currentGoldBeesQuote()
            let marketPrice = quote?.pricePerUnit
                ?? existingHolding?.currentMarketPrice
                ?? persistedOrder.pricePerUnit

            if let updatedHolding = orderExecutionEngine.reconcileHolding(
                existingHolding: existingHolding,
                previousOrder: previousOrder,
                updatedOrder: persistedOrder,
                currentMarketPrice: marketPrice
            ) {
                _ = try await holdingRepository.saveHolding(updatedHolding)
            }
        }

        if persistedOrder.reservedPendingAmount < previousOrder.reservedPendingAmount {
            let releasedAmount = AllocationEngine.roundToPaise(
                previousOrder.reservedPendingAmount - persistedOrder.reservedPendingAmount
            )
            let currentFunding = try await userPreferencesRepository.fetchAvailableFunding()
            try await userPreferencesRepository.updateAvailableFunding(
                AllocationEngine.roundToPaise(currentFunding + releasedAmount)
            )
        }

        switch targetStatus {
        case .submitted:
            _ = try await emitNotificationIfEnabled(
                userId: persistedOrder.userId,
                eventType: .mockOrderSubmitted,
                title: "Mock GOLDBEES Order Submitted",
                message: "Simulated order for \(persistedOrder.requestedUnits) unit(s) (₹\(persistedOrder.totalOrderAmount)) submitted.",
                relatedEntityId: persistedOrder.id
            )
        case .filled:
            _ = try await emitNotificationIfEnabled(
                userId: persistedOrder.userId,
                eventType: .orderCompleted,
                title: "Mock GOLDBEES Order Filled",
                message: "Simulated order for \(persistedOrder.filledUnits) unit(s) completed at ₹\(persistedOrder.pricePerUnit)/unit.",
                relatedEntityId: persistedOrder.id
            )
        case .rejected:
            _ = try await emitNotificationIfEnabled(
                userId: persistedOrder.userId,
                eventType: .orderRejected,
                title: "Mock GOLDBEES Order Rejected",
                message: persistedOrder.rejectionReason ?? "Mock order was rejected and reserved Pending Gold was released.",
                relatedEntityId: persistedOrder.id
            )
        default:
            break
        }

        return persistedOrder
    }

    // MARK: - Internal Orchestration Helpers

    private func evaluatePersistedTransaction(
        _ transaction: Transaction,
        user: User,
        existingEntries: [AllocationEntry],
        allowReevaluationFromDeferred: Bool
    ) async throws -> EvaluationResult {
        let rules = try await ruleRepository.fetchRules()
        let orders = try await orderRepository.fetchOrders()
        let holding = try await holdingRepository.fetchHolding()
        let quote = try await marketDataProvider.currentGoldBeesQuote()
        let availableFunding = try await userPreferencesRepository.fetchAvailableFunding()

        let summaryBefore = await summarizeWithProvider(
            ledgerEntries: existingEntries,
            orders: orders,
            holding: holding,
            quote: quote,
            baseAvailableFunding: availableFunding
        )

        let dailyBefore = allocationEngine.dailyAllocatedAmount(
            on: transaction.timestamp,
            userId: user.id,
            in: existingEntries
        )
        let monthlyBefore = allocationEngine.monthlyAllocatedAmount(
            inMonthOf: transaction.timestamp,
            userId: user.id,
            in: existingEntries
        )

        let rawEvaluatedEntries = allocationEngine.evaluate(
            transaction: transaction,
            user: user,
            rules: rules,
            existingEntries: existingEntries,
            allowReevaluationFromDeferred: allowReevaluationFromDeferred
        )

        let sequencedEntries = try await ledgerRepository.appendEntries(rawEvaluatedEntries)
        let combinedEntries = existingEntries + sequencedEntries

        let dailyAfter = allocationEngine.dailyAllocatedAmount(
            on: transaction.timestamp,
            userId: user.id,
            in: combinedEntries
        )
        let monthlyAfter = allocationEngine.monthlyAllocatedAmount(
            inMonthOf: transaction.timestamp,
            userId: user.id,
            in: combinedEntries
        )

        let summaryAfter = await summarizeWithProvider(
            ledgerEntries: combinedEntries,
            orders: orders,
            holding: holding,
            quote: quote,
            baseAvailableFunding: availableFunding
        )

        var emittedNotifications: [AppNotification] = []

        let positiveAllocated = sequencedEntries.filter {
            $0.entryType == .allocation && $0.amount > Decimal(0)
        }
        let totalAllocatedNow = AllocationEngine.roundToPaise(
            positiveAllocated.reduce(Decimal(0)) { $0 + $1.amount }
        )

        if totalAllocatedNow > Decimal(0) {
            if let notif = try await emitNotificationIfEnabled(
                userId: user.id,
                eventType: .newAllocation,
                title: "New Pending Gold Allocation",
                message: "Calculated ₹\(totalAllocatedNow) allocation from \(transaction.merchantName).",
                relatedEntityId: positiveAllocated.first?.id
            ) {
                emittedNotifications.append(notif)
            }
        }

        if sequencedEntries.contains(where: { $0.entryType == .compensatingReversal && $0.amount < Decimal(0) }) {
            let reversedTotal = AllocationEngine.roundToPaise(
                sequencedEntries
                    .filter { $0.entryType == .compensatingReversal }
                    .reduce(Decimal(0)) { $0 + (-$1.amount) }
            )
            if let notif = try await emitNotificationIfEnabled(
                userId: user.id,
                eventType: .refundDetected,
                title: "Refund Reversal Recorded",
                message: "\(transaction.merchantName) reversal created a linked compensating entry (-₹\(reversedTotal)).",
                relatedEntityId: sequencedEntries.first(where: { $0.entryType == .compensatingReversal })?.id
            ) {
                emittedNotifications.append(notif)
            }
        }

        if sequencedEntries.contains(where: { $0.outcome == .blockedRulePaused }) {
            if let notif = try await emitNotificationIfEnabled(
                userId: user.id,
                eventType: .rulePaused,
                title: "Allocation Skipped (Rule Paused)",
                message: "\(transaction.merchantName) was not allocated because the matching rule or global rules are paused.",
                relatedEntityId: transaction.id
            ) {
                emittedNotifications.append(notif)
            }
        }

        let blockedDailyEntry = sequencedEntries.first(where: { $0.outcome == .blockedDailyLimit })
        let hitDailyLimitBlock = blockedDailyEntry != nil
        let crossedDailyLimit = dailyBefore < user.preferences.dailyAllocationLimit
            && dailyAfter >= user.preferences.dailyAllocationLimit
        if hitDailyLimitBlock || crossedDailyLimit {
            let title: String
            let message: String
            if !crossedDailyLimit,
               let blockedDailyEntry,
               blockedDailyEntry.formulaDescription.contains("rule cap"),
               let ruleId = blockedDailyEntry.ruleId,
               let rule = rules.first(where: { $0.id == ruleId }),
               let ruleDailyCap = rule.dailyCap {
                title = "Daily Rule Cap Reached"
                message = "Rule '\(rule.name)' reached its ₹\(ruleDailyCap) daily allocation cap."
            } else {
                title = "Daily Allocation Limit Reached"
                message = "You reached your ₹\(user.preferences.dailyAllocationLimit) daily allocation limit."
            }
            if let notif = try await emitNotificationIfEnabled(
                userId: user.id,
                eventType: .dailyLimitReached,
                title: title,
                message: message,
                relatedEntityId: transaction.id
            ) {
                emittedNotifications.append(notif)
            }
        }

        let budget = user.preferences.monthlyInvestmentBudget
        if budget > Decimal(0) {
            let beforePct = (monthlyBefore * Decimal(100)) / budget
            let afterPct = (monthlyAfter * Decimal(100)) / budget
            if beforePct < Decimal(80) && afterPct >= Decimal(80) {
                if let notif = try await emitNotificationIfEnabled(
                    userId: user.id,
                    eventType: .budgetNearingLimit,
                    title: "Monthly Budget Nearing Limit",
                    message: "You have used ₹\(monthlyAfter) of your ₹\(budget) monthly investment budget.",
                    relatedEntityId: transaction.id
                ) {
                    emittedNotifications.append(notif)
                }
            }
        }

        if let quote {
            let threshold = orderExecutionEngine.oneUnitThreshold(for: quote)
            if summaryBefore.calculatedAllocation < threshold && summaryAfter.calculatedAllocation >= threshold {
                if let notif = try await emitNotificationIfEnabled(
                    userId: user.id,
                    eventType: .investmentThresholdReached,
                    title: "Pending Gold Reached 1-Unit Threshold",
                    message: "Your Pending Gold (₹\(summaryAfter.calculatedAllocation)) reached the ₹\(threshold) whole-unit Gold BeES threshold.",
                    relatedEntityId: transaction.id
                ) {
                    emittedNotifications.append(notif)
                }
            }
        }

        return EvaluationResult(
            transaction: transaction,
            entries: sequencedEntries,
            notifications: emittedNotifications,
            balanceSummary: summaryAfter
        )
    }

    private func summarizeWithProvider(
        ledgerEntries: [AllocationEntry],
        orders: [InvestmentOrder],
        holding: Holding?,
        quote: GoldBeesQuote?,
        baseAvailableFunding: Decimal
    ) async -> BalanceSummary {
        let provider = marketDataProvider
        return await balanceSummaryService.summarize(
            ledgerEntries: ledgerEntries,
            orders: orders,
            holding: holding,
            quote: quote,
            baseAvailableFunding: baseAvailableFunding,
            chargesForUnits: { units, price in
                await provider.estimatedCharges(forUnits: units, pricePerUnit: price)
            }
        )
    }

    @discardableResult
    private func emitNotificationIfEnabled(
        userId: UUID,
        eventType: NotificationEventType,
        title: String,
        message: String,
        relatedEntityId: UUID? = nil
    ) async throws -> AppNotification? {
        let prefs = try await notificationRepository.fetchPreferences()
        guard prefs.isEnabled(eventType) else {
            return nil
        }
        let notification = AppNotification(
            userId: userId,
            eventType: eventType,
            title: title,
            message: message,
            relatedEntityId: relatedEntityId
        )
        try await notificationRepository.append(notification)
        return notification
    }
}
