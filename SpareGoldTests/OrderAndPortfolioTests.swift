import Foundation
import XCTest
@testable import SpareGold

final class OrderAndPortfolioTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpareGoldOrderTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory, FileManager.default.fileExists(atPath: tempDirectory.path) {
            try? FileManager.default.removeItem(at: tempDirectory)
        }
    }

    // MARK: - Helpers

    private func makeStack(
        storeName: String = "orders.json",
        launchMode: LaunchMode = .normal
    ) async throws -> (
        coordinator: AllocationCoordinator,
        store: LocalStore,
        prefsRepo: LocalUserPreferencesRepository,
        ruleRepo: LocalRuleRepository,
        txRepo: LocalTransactionRepository,
        ledgerRepo: LocalLedgerRepository,
        orderRepo: LocalOrderRepository,
        holdingRepo: LocalHoldingRepository,
        notificationRepo: LocalNotificationRepository,
        auditRepo: LocalAuditLogRepository,
        marketData: GoldBeESMockMarketDataProvider
    ) {
        let storeURL = tempDirectory.appendingPathComponent(storeName)
        let keychain = InMemoryKeychainService()
        let store = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: launchMode)
        try await store.bootstrap()

        let prefsRepo = LocalUserPreferencesRepository(store: store)
        let ruleRepo = LocalRuleRepository(store: store)
        let txRepo = LocalTransactionRepository(store: store)
        let ledgerRepo = LocalLedgerRepository(store: store)
        let orderRepo = LocalOrderRepository(store: store)
        let holdingRepo = LocalHoldingRepository(store: store)
        let notificationRepo = LocalNotificationRepository(store: store)
        let auditRepo = LocalAuditLogRepository(store: store)
        let marketData = GoldBeESMockMarketDataProvider()

        let coordinator = AllocationCoordinator(
            transactionRepository: txRepo,
            ruleRepository: ruleRepo,
            ledgerRepository: ledgerRepo,
            orderRepository: orderRepo,
            holdingRepository: holdingRepo,
            userPreferencesRepository: prefsRepo,
            notificationRepository: notificationRepo,
            auditLogRepository: auditRepo,
            marketDataProvider: marketData
        )
        return (
            coordinator,
            store,
            prefsRepo,
            ruleRepo,
            txRepo,
            ledgerRepo,
            orderRepo,
            holdingRepo,
            notificationRepo,
            auditRepo,
            marketData
        )
    }

    // MARK: - 1. Dynamic Whole-Unit Threshold & Market Data Unavailable

    func testDynamicWholeUnitThresholdAndMaxAffordableUnits() async throws {
        let engine = OrderExecutionEngine()
        let marketData = GoldBeESMockMarketDataProvider(initialPricePerUnit: Decimal(string: "68.50")!)
        let maybeQuote = try await marketData.currentGoldBeesQuote()
        let quote = try XCTUnwrap(maybeQuote)

        // 1 unit = 68.50 + 1.50 = 70.00
        XCTAssertEqual(engine.oneUnitThreshold(for: quote), Decimal(70))

        // Below threshold -> 0 affordable units and creation throws insufficientPendingGold
        XCTAssertEqual(
            engine.maxAffordableWholeUnits(
                pendingGold: Decimal(string: "69.99")!,
                availableFunding: Decimal(10000),
                quote: quote
            ),
            Decimal(0)
        )
        XCTAssertThrowsError(
            try engine.createOrder(
                userId: UUID(),
                idempotencyKey: "ORD-BELOW",
                requestedUnits: Decimal(1),
                quote: quote,
                estimatedCharges: Decimal(string: "1.50")!,
                pendingGoldBalance: Decimal(string: "69.99")!,
                availableFunding: Decimal(10000),
                existingOrders: []
            )
        ) { error in
            let orderError = error as? OrderExecutionError
            XCTAssertEqual(
                orderError,
                .insufficientPendingGold(required: Decimal(70), available: Decimal(string: "69.99")!)
            )
            XCTAssertTrue(orderError?.localizedDescription.contains("69.99") ?? false)
            XCTAssertTrue(orderError?.localizedDescription.contains("70") ?? false)
        }

        // Large budget binary-search path (> 200 units)
        let largeMax = engine.maxAffordableWholeUnits(
            pendingGold: Decimal(100_000),
            availableFunding: Decimal(100_000),
            quote: quote
        )
        // 1456 * 68.50 = 99736.00; 0.25% = 249.34 -> total = 99985.34 <= 100000
        // 1457 * 68.50 = 99804.50; 0.25% = 249.51 -> total = 100054.01 > 100000
        XCTAssertEqual(largeMax, Decimal(1456))

        // ₹165.00 Pending Gold -> 2 units (2 * 68.50 + 1.50 = ₹138.50 <= 165; 3 units = 207 > 165)
        XCTAssertEqual(
            engine.maxAffordableWholeUnits(
                pendingGold: Decimal(165),
                availableFunding: Decimal(15000),
                quote: quote
            ),
            Decimal(2)
        )

        // Larger Pending Gold crossing the 0.25% fee tier (>= 9 units where 9 * 68.50 * 0.0025 = 1.54)
        // 10 * 68.50 = 685.00, 0.25% = 1.71 -> total = 686.71
        let exact10Total = Decimal(string: "686.71")!
        XCTAssertEqual(
            engine.maxAffordableWholeUnits(
                pendingGold: Decimal(string: "686.70")!,
                availableFunding: Decimal(10000),
                quote: quote
            ),
            Decimal(9)
        )
        XCTAssertEqual(
            engine.maxAffordableWholeUnits(
                pendingGold: exact10Total,
                availableFunding: Decimal(10000),
                quote: quote
            ),
            Decimal(10)
        )

        // Non-whole unit count rejected
        XCTAssertThrowsError(
            try engine.createOrder(
                userId: UUID(),
                idempotencyKey: "ORD-FRAC",
                requestedUnits: Decimal(string: "1.5")!,
                quote: quote,
                estimatedCharges: Decimal(string: "1.50")!,
                pendingGoldBalance: Decimal(500),
                availableFunding: Decimal(5000),
                existingOrders: []
            )
        ) { error in
            XCTAssertEqual(error as? OrderExecutionError, .invalidRequestedUnits)
        }

        // Insufficient available funding rejected
        XCTAssertThrowsError(
            try engine.createOrder(
                userId: UUID(),
                idempotencyKey: "ORD-LOW-FUND",
                requestedUnits: Decimal(1),
                quote: quote,
                estimatedCharges: Decimal(string: "1.50")!,
                pendingGoldBalance: Decimal(500),
                availableFunding: Decimal(50),
                existingOrders: []
            )
        ) { error in
            XCTAssertEqual(
                error as? OrderExecutionError,
                .insufficientAvailableFunding(required: Decimal(70), available: Decimal(50))
            )
        }

        // Market data unavailable
        XCTAssertThrowsError(
            try engine.createOrder(
                userId: UUID(),
                idempotencyKey: "ORD-NO-QUOTE",
                requestedUnits: Decimal(1),
                quote: nil,
                estimatedCharges: Decimal(string: "1.50")!,
                pendingGoldBalance: Decimal(500),
                availableFunding: Decimal(5000),
                existingOrders: []
            )
        ) { error in
            XCTAssertEqual(error as? OrderExecutionError, .marketDataUnavailable)
        }
    }

    // MARK: - 2. Strict 8-Status Transition State Machine & Idempotency

    func testOrderStateMachineAllAllowedAndDisallowedTransitions() throws {
        let engine = OrderExecutionEngine()
        let userId = UUID()
        let quote = GoldBeesQuote(
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedChargesForOneUnit: Decimal(string: "1.50")!
        )

        // Happy path: Created -> Submitted -> Acknowledged -> Partially Filled (1/3) -> Partially Filled (2/3) -> Filled (3/3)
        var order = try engine.createOrder(
            userId: userId,
            idempotencyKey: "KEY-HAPPY",
            requestedUnits: Decimal(3),
            quote: quote,
            estimatedCharges: Decimal(string: "1.50")!,
            pendingGoldBalance: Decimal(500),
            availableFunding: Decimal(5000),
            existingOrders: []
        )
        XCTAssertEqual(order.status, .created)
        XCTAssertEqual(order.totalOrderAmount, Decimal(207))
        XCTAssertEqual(order.reservedPendingAmount, Decimal(207))

        // Idempotent retry returns existing order
        let duplicateAttempt = try engine.createOrder(
            userId: userId,
            idempotencyKey: "KEY-HAPPY",
            requestedUnits: Decimal(5),
            quote: quote,
            estimatedCharges: Decimal(string: "1.50")!,
            pendingGoldBalance: Decimal(0), // Even if remaining pending gold is now 0!
            availableFunding: Decimal(0),
            existingOrders: [order]
        )
        XCTAssertEqual(duplicateAttempt.id, order.id)

        order = try engine.transition(order: order, to: .submitted)
        order = try engine.transition(order: order, to: .acknowledged)
        order = try engine.transition(order: order, to: .partiallyFilled, filledUnits: Decimal(1))
        XCTAssertEqual(order.filledUnits, Decimal(1))
        XCTAssertEqual(order.filledAmount, Decimal(69)) // 68.50 + 0.50 proportional fee

        // Non-increasing partial fill fails
        XCTAssertThrowsError(try engine.transition(order: order, to: .partiallyFilled, filledUnits: Decimal(1)))
        XCTAssertThrowsError(try engine.transition(order: order, to: .partiallyFilled, filledUnits: Decimal(3)))

        order = try engine.transition(order: order, to: .partiallyFilled, filledUnits: Decimal(2))
        XCTAssertEqual(order.filledUnits, Decimal(2))
        XCTAssertEqual(order.filledAmount, Decimal(138))

        order = try engine.transition(order: order, to: .filled)
        XCTAssertEqual(order.status, .filled)
        XCTAssertEqual(order.filledUnits, Decimal(3))
        XCTAssertEqual(order.filledAmount, Decimal(207))
        XCTAssertEqual(order.reservedPendingAmount, Decimal(207))
        XCTAssertEqual(order.statusHistory.count, 6)

        // Filled cannot be cancelled or submitted, only reversed
        XCTAssertThrowsError(try engine.transition(order: order, to: .cancelled))
        XCTAssertThrowsError(try engine.transition(order: order, to: .submitted))

        let reversedOrder = try engine.transition(order: order, to: .reversed, reason: "Settlement reversed")
        XCTAssertEqual(reversedOrder.status, .reversed)
        XCTAssertEqual(reversedOrder.reservedPendingAmount, Decimal(0))
        XCTAssertEqual(reversedOrder.filledUnits, Decimal(0))
        XCTAssertEqual(reversedOrder.filledAmount, Decimal(0))

        // Terminal states reject all further transitions
        for target in OrderStatus.allCases {
            XCTAssertThrowsError(try engine.transition(order: reversedOrder, to: target))
        }

        // Rejected & Cancelled terminal flows
        let baseOrder = try engine.createOrder(
            userId: userId,
            idempotencyKey: "KEY-REJ",
            requestedUnits: Decimal(1),
            quote: quote,
            estimatedCharges: Decimal(string: "1.50")!,
            pendingGoldBalance: Decimal(500),
            availableFunding: Decimal(5000),
            existingOrders: []
        )
        let submitted = try engine.transition(order: baseOrder, to: .submitted)
        let rejected = try engine.transition(order: submitted, to: .rejected, reason: "Mock broker declined")
        XCTAssertEqual(rejected.reservedPendingAmount, Decimal(0))
        XCTAssertEqual(rejected.rejectionReason, "Mock broker declined")
        for target in OrderStatus.allCases {
            XCTAssertThrowsError(try engine.transition(order: rejected, to: target))
        }

        let cancelled = try engine.transition(order: baseOrder, to: .cancelled)
        XCTAssertEqual(cancelled.reservedPendingAmount, Decimal(0))
        for target in OrderStatus.allCases {
            XCTAssertThrowsError(try engine.transition(order: cancelled, to: target))
        }

        // Partially Filled -> Reversed releases full reservation & resets filled units/amount
        var partialRevOrder = try engine.createOrder(
            userId: userId,
            idempotencyKey: "KEY-PART-REV",
            requestedUnits: Decimal(3),
            quote: quote,
            estimatedCharges: Decimal(string: "1.50")!,
            pendingGoldBalance: Decimal(500),
            availableFunding: Decimal(5000),
            existingOrders: []
        )
        partialRevOrder = try engine.transition(order: partialRevOrder, to: .submitted)
        partialRevOrder = try engine.transition(order: partialRevOrder, to: .acknowledged)
        partialRevOrder = try engine.transition(order: partialRevOrder, to: .partiallyFilled, filledUnits: Decimal(1))
        partialRevOrder = try engine.transition(order: partialRevOrder, to: .reversed, reason: "Partial fill reversed")
        XCTAssertEqual(partialRevOrder.status, .reversed)
        XCTAssertEqual(partialRevOrder.reservedPendingAmount, Decimal(0))
        XCTAssertEqual(partialRevOrder.filledUnits, Decimal(0))
        XCTAssertEqual(partialRevOrder.filledAmount, Decimal(0))
        for target in OrderStatus.allCases {
            XCTAssertThrowsError(try engine.transition(order: partialRevOrder, to: target))
        }
    }

    // MARK: - 3. Portfolio & Holding Weighted-Average Reconciliation

    func testPortfolioAndHoldingWeightedAverageReconciliation() async throws {
        let env = try await makeStack(storeName: "portfolio_reconcile.json")
        let user = User(
            fullName: "Portfolio Tester",
            email: "portfolio@sparegold.in",
            mobileNumber: "9876543210",
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true
        )
        try await env.store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(10000)
            snapshot.ledgerEntries = [
                AllocationEntry(
                    sequenceNumber: 1,
                    userId: user.id,
                    transactionId: UUID(),
                    transactionReference: "SEED-BAL-1",
                    entryType: .allocation,
                    amount: Decimal(1000),
                    outcome: .allocated,
                    formulaDescription: "Initial allocation"
                )
            ]
            snapshot.nextLedgerSequence = 2
        }

        // Order 1: 2 units @ ₹65.00 + ₹1.50 charges = ₹131.50
        await env.marketData.setSimulatedPrice(Decimal(65))
        let order1 = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "ORD-1",
            requestedUnits: Decimal(2),
            autoCompleteSimulation: true
        )
        XCTAssertEqual(order1.totalOrderAmount, Decimal(string: "131.50")!)

        let fetchedHolding1 = try await env.holdingRepo.fetchHolding()
        let holding1 = try XCTUnwrap(fetchedHolding1)
        XCTAssertEqual(holding1.totalUnits, Decimal(2))
        XCTAssertEqual(holding1.averagePurchasePrice, Decimal(65))
        XCTAssertEqual(holding1.totalInvestedCost, Decimal(string: "131.50")!)

        // Order 2: 3 units @ ₹70.00 + ₹1.50 charges = ₹211.50 (via partial fill -> full fill)
        await env.marketData.setSimulatedPrice(Decimal(70))
        var order2 = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "ORD-2",
            requestedUnits: Decimal(3),
            autoCompleteSimulation: false
        )
        order2 = try await env.coordinator.transitionMockOrder(orderId: order2.id, to: .acknowledged)
        order2 = try await env.coordinator.transitionMockOrder(orderId: order2.id, to: .partiallyFilled, filledUnits: Decimal(1))

        let fetchedHoldingMid = try await env.holdingRepo.fetchHolding()
        let holdingMid = try XCTUnwrap(fetchedHoldingMid)
        XCTAssertEqual(holdingMid.totalUnits, Decimal(3)) // 2 + 1

        order2 = try await env.coordinator.transitionMockOrder(orderId: order2.id, to: .filled)
        let fetchedHolding2 = try await env.holdingRepo.fetchHolding()
        let holding2 = try XCTUnwrap(fetchedHolding2)
        XCTAssertEqual(holding2.totalUnits, Decimal(5))
        XCTAssertEqual(holding2.averagePurchasePrice, Decimal(68)) // (2*65 + 3*70) / 5 = 340/5 = 68
        XCTAssertEqual(holding2.totalInvestedCost, Decimal(343)) // 131.50 + 211.50

        // Reversing Order 2 restores Holding back to 2 units @ 65 and releases ₹211.50 to Pending Gold & Funding
        _ = try await env.coordinator.transitionMockOrder(orderId: order2.id, to: .reversed, reason: "Reversal test")
        let fetchedHoldingAfterReverse = try await env.holdingRepo.fetchHolding()
        let holdingAfterReverse = try XCTUnwrap(fetchedHoldingAfterReverse)
        XCTAssertEqual(holdingAfterReverse.totalUnits, Decimal(2))
        XCTAssertEqual(holdingAfterReverse.averagePurchasePrice, Decimal(65))
        XCTAssertEqual(holdingAfterReverse.totalInvestedCost, Decimal(string: "131.50")!)

        let summaryAfterReverse = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(summaryAfterReverse.calculatedAllocation, Decimal(string: "868.50")!) // 1000 - 131.50
        XCTAssertEqual(summaryAfterReverse.availableFunding, Decimal(string: "9868.50")!) // 10000 - 131.50

        // Order 3: 3 units partial fill (1 unit) then cancelled -> keeps 1 unit in Holding and releases unfilled 2 units' funds
        var order3 = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "ORD-3",
            requestedUnits: Decimal(3),
            autoCompleteSimulation: false
        )
        order3 = try await env.coordinator.transitionMockOrder(orderId: order3.id, to: .acknowledged)
        order3 = try await env.coordinator.transitionMockOrder(orderId: order3.id, to: .partiallyFilled, filledUnits: Decimal(1))
        order3 = try await env.coordinator.transitionMockOrder(orderId: order3.id, to: .cancelled)

        XCTAssertEqual(order3.reservedPendingAmount, order3.filledAmount)
        let fetchedHoldingAfterCancel = try await env.holdingRepo.fetchHolding()
        let holdingAfterPartialCancel = try XCTUnwrap(fetchedHoldingAfterCancel)
        XCTAssertEqual(holdingAfterPartialCancel.totalUnits, Decimal(3)) // 2 + 1
        let summaryAfterCancel = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(
            summaryAfterCancel.calculatedAllocation,
            Decimal(1000) - Decimal(string: "131.50")! - order3.filledAmount
        )
        XCTAssertEqual(
            summaryAfterCancel.availableFunding,
            Decimal(10000) - Decimal(string: "131.50")! - order3.filledAmount
        )

        // Order 4: 3 units partial fill (1 unit) then reversed -> Holding rolls back to 3 units, full ₹211.50 released
        var order4 = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "ORD-4",
            requestedUnits: Decimal(3),
            autoCompleteSimulation: false
        )
        order4 = try await env.coordinator.transitionMockOrder(orderId: order4.id, to: .acknowledged)
        order4 = try await env.coordinator.transitionMockOrder(orderId: order4.id, to: .partiallyFilled, filledUnits: Decimal(1))
        _ = try await env.coordinator.transitionMockOrder(orderId: order4.id, to: .reversed, reason: "Reverse partial fill")

        let fetchedHoldingAfterPartialRev = try await env.holdingRepo.fetchHolding()
        let holdingAfterPartialRev = try XCTUnwrap(fetchedHoldingAfterPartialRev)
        XCTAssertEqual(holdingAfterPartialRev.totalUnits, Decimal(3))
        let summaryAfterPartialRev = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(summaryAfterPartialRev.calculatedAllocation, summaryAfterCancel.calculatedAllocation)
        XCTAssertEqual(summaryAfterPartialRev.availableFunding, summaryAfterCancel.availableFunding)
    }

    // MARK: - 4. Strict 3-Bucket Separation & Seeder Reconciliation

    func testStrictThreeBucketSeparationAndSeederReconciliation() async throws {
        let env = try await makeStack(storeName: "seeded_buckets.json", launchMode: .uitestSeeded)
        let summary = try await env.coordinator.currentBalanceSummary()

        // Must reconcile exactly with SimulatedTransactionSeeder:
        // Pending Gold = 491.50 - 326.50 = ₹165.00
        // Available Funding = ₹15,000.00
        // Invested Holdings = 5 * 68.50 = ₹342.50 (invested cost ₹326.50, gain +₹16.00, +4.90%)
        XCTAssertEqual(summary.calculatedAllocation, Decimal(165))
        XCTAssertEqual(summary.rawPendingGold, Decimal(165))
        XCTAssertEqual(summary.availableFunding, Decimal(15000))
        XCTAssertEqual(summary.investedHoldings, Decimal(string: "342.50")!)
        XCTAssertEqual(summary.totalInvestedCost, Decimal(string: "326.50")!)
        XCTAssertEqual(summary.totalUnitsHeld, Decimal(5))
        XCTAssertEqual(summary.gainLoss, Decimal(16))
        XCTAssertEqual(summary.gainLossPercentage, Decimal(string: "4.90")!)
        XCTAssertEqual(summary.oneUnitThreshold, Decimal(70))
        XCTAssertTrue(summary.isThresholdReached)
        XCTAssertEqual(summary.maxAffordableUnits, Decimal(2))

        // Monthly activity summary works deterministically on seeded snapshot
        let activity = try await env.coordinator.currentMonthlyActivitySummary()
        XCTAssertGreaterThan(activity.totalSpending, Decimal(0))
        XCTAssertGreaterThan(activity.calculatedAllocations, Decimal(0))

        // Order creation reduces Pending Gold & Available Funding without changing Invested Holdings until filled
        let order = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "SEED-NEW-ORDER-1",
            requestedUnits: Decimal(2),
            autoCompleteSimulation: false
        )
        let midSummary = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(midSummary.calculatedAllocation, Decimal(string: "26.50")!) // 165 - 138.50
        XCTAssertEqual(midSummary.availableFunding, Decimal(string: "14861.50")!) // 15000 - 138.50
        XCTAssertEqual(midSummary.investedHoldings, Decimal(string: "342.50")!) // Unchanged until filled

        // Rejecting order restores both Pending Gold and Available Funding
        _ = try await env.coordinator.transitionMockOrder(orderId: order.id, to: .rejected, reason: "Test reject")
        let postRejectSummary = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(postRejectSummary.calculatedAllocation, Decimal(165))
        XCTAssertEqual(postRejectSummary.availableFunding, Decimal(15000))
        XCTAssertEqual(postRejectSummary.investedHoldings, Decimal(string: "342.50")!)

        // Post-fill ledger reversal floors display calculatedAllocation at 0 while preserving rawPendingGold < 0
        let service = BalanceSummaryService()
        let negativeSummary = service.summarize(
            ledgerEntries: [
                AllocationEntry(
                    userId: UUID(),
                    transactionId: UUID(),
                    transactionReference: "T1",
                    entryType: .allocation,
                    amount: Decimal(100),
                    outcome: .allocated,
                    formulaDescription: "Alloc"
                ),
                AllocationEntry(
                    userId: UUID(),
                    transactionId: UUID(),
                    transactionReference: "T1-REV",
                    entryType: .compensatingReversal,
                    amount: Decimal(-100),
                    outcome: .compensatingReversal,
                    formulaDescription: "Rev"
                )
            ],
            orders: [
                InvestmentOrder(
                    userId: UUID(),
                    idempotencyKey: "O1",
                    requestedUnits: Decimal(1),
                    filledUnits: Decimal(1),
                    pricePerUnit: Decimal(70),
                    estimatedCharges: Decimal(0),
                    totalOrderAmount: Decimal(70),
                    filledAmount: Decimal(70),
                    reservedPendingAmount: Decimal(70),
                    status: .filled
                )
            ],
            holding: nil,
            quote: nil,
            baseAvailableFunding: Decimal(5000)
        )
        XCTAssertEqual(negativeSummary.rawPendingGold, Decimal(-70))
        XCTAssertEqual(negativeSummary.calculatedAllocation, Decimal(0))
        XCTAssertTrue(negativeSummary.isMarketDataUnavailable)
    }

    // MARK: - 5. All 10 Notification Event Types, Preference Filtering & AppContainer Wiring

    func testAllTenNotificationEventTypesPreferencesAndAppContainerWiring() async throws {
        let env = try await makeStack(storeName: "all_notifications.json")
        let user = User(
            fullName: "Notif Tester",
            email: "notif@sparegold.in",
            mobileNumber: "9876543210",
            preferences: FinancialPreferences(
                monthlyInvestmentBudget: Decimal(500),
                minimumCashBuffer: Decimal(1000),
                dailyAllocationLimit: Decimal(400)
            ),
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true
        )
        try await env.store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(5000)
        }

        let foodRule = try await env.ruleRepo.saveRule(
            AllocationRule(
                userId: user.id,
                name: "100% Food",
                category: .foodAndDining,
                ruleType: .fixed,
                fixedAmount: Decimal(200)
            )
        )
        let pausedRule = try await env.ruleRepo.saveRule(
            AllocationRule(
                userId: user.id,
                name: "Paused Shop",
                category: .shopping,
                ruleType: .fixed,
                fixedAmount: Decimal(25),
                status: .paused
            )
        )

        // 1 & 2: .newAllocation + .investmentThresholdReached (₹200 >= ₹70 threshold)
        let tx1 = Transaction(userId: user.id, externalReference: "N-1", merchantName: "Cafe", amount: Decimal(500), category: .foodAndDining)
        _ = try await env.coordinator.ingestAndEvaluate(transaction: tx1)

        // 3 & 4: .budgetNearingLimit (200 -> 400 = 80% of 500) + .dailyLimitReached (200 + 200 = 400)
        let tx2 = Transaction(userId: user.id, externalReference: "N-2", merchantName: "Bistro", amount: Decimal(500), category: .foodAndDining)
        _ = try await env.coordinator.ingestAndEvaluate(transaction: tx2)

        // 5: .rulePaused (via paused rule evaluation AND explicit pauseRule)
        let txPaused = Transaction(userId: user.id, externalReference: "N-3", merchantName: "Mall", amount: Decimal(500), category: .shopping)
        _ = try await env.coordinator.ingestAndEvaluate(transaction: txPaused)
        _ = try await env.coordinator.pauseRule(id: foodRule.id)
        _ = pausedRule

        // 6: .refundDetected
        let txRefund = Transaction(
            userId: user.id,
            externalReference: "N-4",
            merchantName: "Cafe Refund",
            amount: Decimal(500),
            category: .foodAndDining,
            status: .refunded,
            relatedTransactionReference: "N-1"
        )
        _ = try await env.coordinator.ingestAndEvaluate(transaction: txRefund)

        // 7 & 8: .mockOrderSubmitted + .orderCompleted
        _ = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "N-ORD-1",
            requestedUnits: Decimal(1),
            autoCompleteSimulation: true
        )

        // 9: .orderRejected
        let order2 = try await env.coordinator.createAndSubmitMockOrder(
            idempotencyKey: "N-ORD-2",
            requestedUnits: Decimal(1),
            autoCompleteSimulation: false
        )
        _ = try await env.coordinator.transitionMockOrder(orderId: order2.id, to: .rejected, reason: "Simulated rejection")

        // 10: .marketDataUnavailable
        await env.marketData.setSimulatedUnavailable(true)
        let quoteResult = try await env.coordinator.refreshMarketQuoteAndReconcileHolding()
        XCTAssertNil(quoteResult)

        let notifications = try await env.notificationRepo.fetchNotifications()
        let emittedTypes = Set(notifications.map(\.eventType))
        XCTAssertEqual(emittedTypes, Set(NotificationEventType.allCases))

        // Preference filtering suppresses disabled notification event types
        try await env.notificationRepo.clearAll()
        var prefs = try await env.notificationRepo.fetchPreferences()
        prefs.enabledEvents.remove(.marketDataUnavailable)
        _ = try await env.notificationRepo.updatePreferences(prefs)

        _ = try await env.coordinator.refreshMarketQuoteAndReconcileHolding()
        let filteredNotifications = try await env.notificationRepo.fetchNotifications()
        XCTAssertTrue(filteredNotifications.isEmpty)

        // Verify AppContainer wires all M2 engines & coordinator cleanly
        await MainActor.run {
            let container = AppContainer(launchMode: .uitestSeeded)
            _ = container.allocationEngine
            _ = container.orderExecutionEngine
            _ = container.balanceSummaryService
            _ = container.allocationCoordinator
        }
        let containerSummary = await MainActor.run { AppContainer(launchMode: .uitestSeeded) }
            .allocationCoordinator
        let wiredSummary = try await containerSummary.currentBalanceSummary()
        XCTAssertEqual(wiredSummary.calculatedAllocation, Decimal(165))
        XCTAssertEqual(wiredSummary.availableFunding, Decimal(15000))
        XCTAssertEqual(wiredSummary.investedHoldings, Decimal(string: "342.50")!)
    }

    // MARK: - 6. Custom Market Data Provider Large-Budget Fee Consistency

    func testCustomMarketDataProviderLargeBudgetFeeConsistency() async throws {
        let storeURL = tempDirectory.appendingPathComponent("custom_fee_large.json")
        let store = LocalStore(storeURL: storeURL, keychain: InMemoryKeychainService(), launchMode: .normal)
        try await store.bootstrap()

        let user = User(
            fullName: "Custom Fee Tester",
            email: "customfee@sparegold.in",
            mobileNumber: "9876543210",
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true
        )
        try await store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(100_000)
            snapshot.ledgerEntries = [
                AllocationEntry(
                    sequenceNumber: 1,
                    userId: user.id,
                    transactionId: UUID(),
                    transactionReference: "LARGE-BAL-1",
                    entryType: .allocation,
                    amount: Decimal(50_165),
                    outcome: .allocated,
                    formulaDescription: "Large balance seed"
                )
            ]
            snapshot.nextLedgerSequence = 2
        }

        let customProvider = YieldingCustomFeeMarketDataProvider(
            pricePerUnit: Decimal(string: "68.50")!,
            feePerUnit: Decimal(20),
            delayNanoseconds: 0
        )
        let coordinator = AllocationCoordinator(
            transactionRepository: LocalTransactionRepository(store: store),
            ruleRepository: LocalRuleRepository(store: store),
            ledgerRepository: LocalLedgerRepository(store: store),
            orderRepository: LocalOrderRepository(store: store),
            holdingRepository: LocalHoldingRepository(store: store),
            userPreferencesRepository: LocalUserPreferencesRepository(store: store),
            notificationRepository: LocalNotificationRepository(store: store),
            auditLogRepository: LocalAuditLogRepository(store: store),
            marketDataProvider: customProvider
        )

        // 566 * (68.50 + 20) = 50,091 <= 50,165; 567 * 88.50 = 50,179.50 > 50,165
        let summary = try await coordinator.currentBalanceSummary()
        XCTAssertEqual(summary.maxAffordableUnits, Decimal(566))

        let preview = try await coordinator.prepareOrderPreview()
        XCTAssertEqual(preview.requestedUnits, Decimal(566))
        XCTAssertEqual(preview.maxAffordableUnits, Decimal(566))
        XCTAssertEqual(preview.totalOrderAmount, Decimal(50_091))

        let placedOrder = try await coordinator.createAndSubmitMockOrder(
            idempotencyKey: "CUSTOM-LARGE-MAX",
            requestedUnits: summary.maxAffordableUnits,
            autoCompleteSimulation: false
        )
        XCTAssertEqual(placedOrder.requestedUnits, Decimal(566))
        XCTAssertEqual(placedOrder.totalOrderAmount, Decimal(50_091))
        XCTAssertEqual(placedOrder.status, .submitted)
    }

    // MARK: - 7. Concurrent Ingestion & Order Serialization Mutex

    func testConcurrentIngestAndEvaluateSerializesLimitsAndDuplicateProtection() async throws {
        let storeURL = tempDirectory.appendingPathComponent("concurrent_ingest.json")
        let store = LocalStore(storeURL: storeURL, keychain: InMemoryKeychainService(), launchMode: .normal)
        try await store.bootstrap()

        let user = User(
            fullName: "Concurrency Tester",
            email: "concurrent@sparegold.in",
            mobileNumber: "9876543210",
            preferences: FinancialPreferences(
                monthlyInvestmentBudget: Decimal(5000),
                minimumCashBuffer: Decimal(1000),
                dailyAllocationLimit: Decimal(100)
            ),
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true
        )
        try await store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(10000)
        }

        let ruleRepo = LocalRuleRepository(store: store)
        _ = try await ruleRepo.saveRule(
            AllocationRule(
                userId: user.id,
                name: "10% Food",
                category: .foodAndDining,
                ruleType: .percentage,
                percentageValue: Decimal(10)
            )
        )
        let ledgerRepo = LocalLedgerRepository(store: store)
        let yieldingProvider = YieldingCustomFeeMarketDataProvider(
            pricePerUnit: Decimal(string: "68.50")!,
            feePerUnit: nil,
            delayNanoseconds: 5_000_000
        )
        let coordinator = AllocationCoordinator(
            transactionRepository: LocalTransactionRepository(store: store),
            ruleRepository: ruleRepo,
            ledgerRepository: ledgerRepo,
            orderRepository: LocalOrderRepository(store: store),
            holdingRepository: LocalHoldingRepository(store: store),
            userPreferencesRepository: LocalUserPreferencesRepository(store: store),
            notificationRepository: LocalNotificationRepository(store: store),
            auditLogRepository: LocalAuditLogRepository(store: store),
            marketDataProvider: yieldingProvider
        )

        // 10 concurrent distinct ₹500 transactions (₹50 each) against ₹100 daily limit
        try await withThrowingTaskGroup(of: EvaluationResult.self) { group in
            for idx in 0..<10 {
                let tx = Transaction(
                    userId: user.id,
                    externalReference: "CONC-LIM-\(idx)",
                    merchantName: "Cafe \(idx)",
                    amount: Decimal(500),
                    category: .foodAndDining
                )
                group.addTask {
                    try await coordinator.ingestAndEvaluate(transaction: tx)
                }
            }
            for try await _ in group {}
        }

        let entriesAfterLimits = try await ledgerRepo.fetchEntries()
        let totalAllocatedLimits = entriesAfterLimits.reduce(Decimal(0)) { $0 + $1.amount }
        XCTAssertEqual(totalAllocatedLimits, Decimal(100))

        // 5 concurrent identical externalReference submissions on a new day
        let nextDay = Date().addingTimeInterval(86_400)
        var results: [EvaluationResult] = []
        try await withThrowingTaskGroup(of: EvaluationResult.self) { group in
            for _ in 0..<5 {
                let dupTx = Transaction(
                    userId: user.id,
                    externalReference: "ASYNC-DUP-REF",
                    merchantName: "Same Cafe",
                    amount: Decimal(500),
                    timestamp: nextDay,
                    category: .foodAndDining
                )
                group.addTask {
                    try await coordinator.ingestAndEvaluate(transaction: dupTx)
                }
            }
            for try await res in group {
                results.append(res)
            }
        }

        let allocatedCount = results.filter { $0.entries.first?.outcome == .allocated }.count
        let duplicateCount = results.filter { $0.entries.first?.outcome == .blockedDuplicate }.count
        XCTAssertEqual(allocatedCount, 1)
        XCTAssertEqual(duplicateCount, 4)

        let dupEntries = try await ledgerRepo.fetchEntries().filter { $0.transactionReference == "ASYNC-DUP-REF" }
        XCTAssertEqual(dupEntries.reduce(Decimal(0)) { $0 + $1.amount }, Decimal(50))
    }

    func testConcurrentMockOrdersSerializePendingGoldAndIdempotency() async throws {
        let storeURL = tempDirectory.appendingPathComponent("concurrent_orders.json")
        let store = LocalStore(storeURL: storeURL, keychain: InMemoryKeychainService(), launchMode: .normal)
        try await store.bootstrap()

        let user = User(
            fullName: "Concurrent Orders Tester",
            email: "ordersconc@sparegold.in",
            mobileNumber: "9876543210",
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true
        )
        try await store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(10000)
            snapshot.ledgerEntries = [
                AllocationEntry(
                    sequenceNumber: 1,
                    userId: user.id,
                    transactionId: UUID(),
                    transactionReference: "ORD-CONC-SEED",
                    entryType: .allocation,
                    amount: Decimal(165),
                    outcome: .allocated,
                    formulaDescription: "Seed ₹165"
                )
            ]
            snapshot.nextLedgerSequence = 2
        }

        let orderRepo = LocalOrderRepository(store: store)
        let yieldingProvider = YieldingCustomFeeMarketDataProvider(
            pricePerUnit: Decimal(string: "68.50")!,
            feePerUnit: nil,
            delayNanoseconds: 5_000_000
        )
        let coordinator = AllocationCoordinator(
            transactionRepository: LocalTransactionRepository(store: store),
            ruleRepository: LocalRuleRepository(store: store),
            ledgerRepository: LocalLedgerRepository(store: store),
            orderRepository: orderRepo,
            holdingRepository: LocalHoldingRepository(store: store),
            userPreferencesRepository: LocalUserPreferencesRepository(store: store),
            notificationRepository: LocalNotificationRepository(store: store),
            auditLogRepository: LocalAuditLogRepository(store: store),
            marketDataProvider: yieldingProvider
        )

        // 5 concurrent distinct orders for 2 units (₹138.50 each) against ₹165 Pending Gold -> only 1 succeeds
        var distinctSuccessCount = 0
        var insufficientCount = 0
        try await withThrowingTaskGroup(of: Bool.self) { group in
            for idx in 0..<5 {
                group.addTask {
                    do {
                        _ = try await coordinator.createAndSubmitMockOrder(
                            idempotencyKey: "CONC-DISTINCT-\(idx)",
                            requestedUnits: Decimal(2),
                            autoCompleteSimulation: false
                        )
                        return true
                    } catch OrderExecutionError.insufficientPendingGold {
                        return false
                    }
                }
            }
            for try await succeeded in group {
                if succeeded {
                    distinctSuccessCount += 1
                } else {
                    insufficientCount += 1
                }
            }
        }
        XCTAssertEqual(distinctSuccessCount, 1)
        XCTAssertEqual(insufficientCount, 4)
        let summaryAfterDistinct = try await coordinator.currentBalanceSummary()
        XCTAssertEqual(summaryAfterDistinct.rawPendingGold, Decimal(string: "26.50")!)

        // Add ₹500 more Pending Gold and place 5 concurrent orders with the SAME idempotencyKey
        try await store.mutate { snapshot in
            snapshot.ledgerEntries.append(
                AllocationEntry(
                    sequenceNumber: 2,
                    userId: user.id,
                    transactionId: UUID(),
                    transactionReference: "ORD-CONC-SEED-2",
                    entryType: .allocation,
                    amount: Decimal(500),
                    outcome: .allocated,
                    formulaDescription: "Seed ₹500"
                )
            )
            snapshot.nextLedgerSequence = 3
        }

        let sameKeyOrders = try await withThrowingTaskGroup(of: InvestmentOrder.self) { group in
            for _ in 0..<5 {
                group.addTask {
                    try await coordinator.createAndSubmitMockOrder(
                        idempotencyKey: "CONC-SAME-KEY",
                        requestedUnits: Decimal(2),
                        autoCompleteSimulation: false
                    )
                }
            }
            var collected: [InvestmentOrder] = []
            for try await order in group {
                collected.append(order)
            }
            return collected
        }
        XCTAssertEqual(sameKeyOrders.count, 5)
        let uniqueOrderIds = Set(sameKeyOrders.map(\.id))
        XCTAssertEqual(uniqueOrderIds.count, 1)
        XCTAssertEqual(sameKeyOrders.first?.status, .submitted)

        let totalOrders = try await orderRepo.fetchOrders()
        XCTAssertEqual(totalOrders.filter { $0.idempotencyKey == "CONC-SAME-KEY" }.count, 1)
    }
}

private actor YieldingCustomFeeMarketDataProvider: MarketDataProviderProtocol {
    private let pricePerUnit: Decimal
    private let feePerUnit: Decimal?
    private let delayNanoseconds: UInt64
    private var isUnavailable: Bool = false

    init(pricePerUnit: Decimal, feePerUnit: Decimal?, delayNanoseconds: UInt64) {
        self.pricePerUnit = pricePerUnit
        self.feePerUnit = feePerUnit
        self.delayNanoseconds = delayNanoseconds
    }

    func currentGoldBeesQuote() async throws -> GoldBeesQuote? {
        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
        }
        guard !isUnavailable else { return nil }
        let oneUnitCharges = await estimatedCharges(forUnits: Decimal(1), pricePerUnit: pricePerUnit)
        return GoldBeesQuote(
            symbol: "GOLDBEES",
            name: "Nippon India ETF Gold BeES",
            pricePerUnit: pricePerUnit,
            estimatedChargesForOneUnit: oneUnitCharges,
            timestamp: Date(),
            isSimulated: true
        )
    }

    func estimatedCharges(forUnits units: Decimal, pricePerUnit: Decimal) async -> Decimal {
        if let feePerUnit {
            return AllocationEngine.roundToPaise(units * feePerUnit)
        }
        return OrderExecutionEngine.defaultEstimatedCharges(forUnits: units, pricePerUnit: pricePerUnit)
    }

    func historicalSeries(timeframe: PortfolioTimeframe) async throws -> [PortfolioDataPoint] {
        []
    }

    func setSimulatedUnavailable(_ unavailable: Bool) async {
        isUnavailable = unavailable
    }
}
