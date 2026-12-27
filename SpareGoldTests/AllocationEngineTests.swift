import Foundation
import XCTest
@testable import SpareGold

final class AllocationEngineTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpareGoldAllocationTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory, FileManager.default.fileExists(atPath: tempDirectory.path) {
            try? FileManager.default.removeItem(at: tempDirectory)
        }
    }

    // MARK: - Helpers

    private func makeUser(
        id: UUID = UUID(),
        monthlyBudget: Decimal = Decimal(5000),
        dailyLimit: Decimal = Decimal(500),
        cashBuffer: Decimal = Decimal(2000),
        globalPaused: Bool = false,
        dataSourceConnected: Bool = true,
        dataSourceConsentGranted: Bool = true
    ) -> User {
        User(
            id: id,
            fullName: "Test Investor",
            email: "investor@sparegold.in",
            mobileNumber: "9876543210",
            preferences: FinancialPreferences(
                monthlyInvestmentBudget: monthlyBudget,
                minimumCashBuffer: cashBuffer,
                dailyAllocationLimit: dailyLimit
            ),
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            riskAcknowledged: true,
            dataSourceConnected: dataSourceConnected,
            dataSourceConsentGranted: dataSourceConsentGranted,
            globalRulesPaused: globalPaused
        )
    }

    private func makeTransaction(
        id: UUID = UUID(),
        userId: UUID,
        reference: String = "UPI-\(UUID().uuidString.prefix(8))",
        merchant: String = "Test Merchant",
        amount: Decimal,
        currency: String = "INR",
        timestamp: Date = Date(),
        category: SpendCategory = .foodAndDining,
        confidence: CategoryConfidence = .high,
        needsConfirmation: Bool = false,
        userConfirmed: Bool = true,
        status: TransactionStatus = .settled,
        relatedReference: String? = nil,
        source: DataSourceType = .simulated,
        availableBalanceSnapshot: Decimal? = nil,
        reportedIncorrect: Bool = false
    ) -> Transaction {
        Transaction(
            id: id,
            userId: userId,
            externalReference: reference,
            merchantName: merchant,
            amount: amount,
            currency: currency,
            timestamp: timestamp,
            category: category,
            categoryConfidence: confidence,
            needsCategoryConfirmation: needsConfirmation,
            userConfirmedCategory: userConfirmed,
            status: status,
            relatedTransactionReference: relatedReference,
            source: source,
            availableBalanceSnapshot: availableBalanceSnapshot,
            reportedIncorrect: reportedIncorrect
        )
    }

    private func istDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.calendar = AllocationEngine.istCalendar
        components.timeZone = AllocationEngine.istTimeZone
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = 0
        return AllocationEngine.istCalendar.date(from: components)!
    }

    private func makeCoordinator(
        storeName: String = "coordinator.json",
        launchMode: LaunchMode = .normal
    ) async throws -> (
        coordinator: AllocationCoordinator,
        store: LocalStore,
        prefsRepo: LocalUserPreferencesRepository,
        ruleRepo: LocalRuleRepository,
        txRepo: LocalTransactionRepository,
        ledgerRepo: LocalLedgerRepository,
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
        return (coordinator, store, prefsRepo, ruleRepo, txRepo, ledgerRepo, notificationRepo, auditRepo, marketData)
    }

    // MARK: - 1. Percentage Allocations & Decimal Paise Rounding

    func testPercentageAllocationAndPaiseRounding() {
        let engine = AllocationEngine()
        let user = makeUser()

        let tenPercentRule = AllocationRule(
            userId: user.id,
            name: "10% Dining",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10)
        )
        let twelveHalfRule = AllocationRule(
            userId: user.id,
            name: "12.5% Groceries",
            category: .groceries,
            ruleType: .percentage,
            percentageValue: Decimal(string: "12.5")!
        )

        let tx1 = makeTransaction(userId: user.id, amount: Decimal(string: "123.45")!, category: .foodAndDining)
        let entries1 = engine.evaluate(transaction: tx1, user: user, rules: [tenPercentRule], existingEntries: [])
        XCTAssertEqual(entries1.count, 1)
        XCTAssertEqual(entries1[0].outcome, .allocated)
        XCTAssertEqual(entries1[0].amount, Decimal(string: "12.35")!) // 12.345 -> .plain 12.35

        let tx2 = makeTransaction(userId: user.id, amount: Decimal(string: "123.45")!, category: .groceries)
        let entries2 = engine.evaluate(transaction: tx2, user: user, rules: [twelveHalfRule], existingEntries: [])
        XCTAssertEqual(entries2.count, 1)
        XCTAssertEqual(entries2[0].outcome, .allocated)
        XCTAssertEqual(entries2[0].amount, Decimal(string: "15.43")!) // 15.43125 -> .plain 15.43

        // Verify Decimal exact base-10 arithmetic (no binary float drift)
        let tx3 = makeTransaction(userId: user.id, amount: Decimal(string: "0.10")! + Decimal(string: "0.20")!, category: .foodAndDining)
        let preview = engine.previewAllocation(forTransactionAmount: tx3.amount, rule: tenPercentRule)
        XCTAssertEqual(preview.amount, Decimal(string: "0.03")!)
    }

    // MARK: - 2. Fixed Allocations

    func testFixedAllocation() {
        let engine = AllocationEngine()
        let user = makeUser()
        let fixedRule = AllocationRule(
            userId: user.id,
            name: "Fixed ₹25",
            category: .shopping,
            ruleType: .fixed,
            fixedAmount: Decimal(25)
        )

        let txLarge = makeTransaction(userId: user.id, amount: Decimal(1500), category: .shopping)
        let entriesLarge = engine.evaluate(transaction: txLarge, user: user, rules: [fixedRule], existingEntries: [])
        XCTAssertEqual(entriesLarge.count, 1)
        XCTAssertEqual(entriesLarge[0].outcome, .allocated)
        XCTAssertEqual(entriesLarge[0].amount, Decimal(25))

        let txSmall = makeTransaction(userId: user.id, amount: Decimal(10), category: .shopping)
        let entriesSmall = engine.evaluate(transaction: txSmall, user: user, rules: [fixedRule], existingEntries: [])
        XCTAssertEqual(entriesSmall.count, 1)
        XCTAssertEqual(entriesSmall[0].outcome, .allocated)
        XCTAssertEqual(entriesSmall[0].amount, Decimal(25))
    }

    // MARK: - 3. Round-Up Calculations (₹10, ₹50, ₹100 & Exact Multiples)

    func testRoundUpCalculationsTenFiftyHundredAndExactMultiples() {
        let engine = AllocationEngine()
        let user = makeUser()

        let round10 = AllocationRule(userId: user.id, name: "R10", category: .foodAndDining, ruleType: .roundUp, roundUpMultiple: .ten)
        let round50 = AllocationRule(userId: user.id, name: "R50", category: .groceries, ruleType: .roundUp, roundUpMultiple: .fifty)
        let round100 = AllocationRule(userId: user.id, name: "R100", category: .shopping, ruleType: .roundUp, roundUpMultiple: .hundred)

        // Exact multiples emit ₹0 with .zeroExactMultiple
        for (cat, rule) in [(SpendCategory.foodAndDining, round10), (.groceries, round50), (.shopping, round100)] {
            let exactTx = makeTransaction(userId: user.id, amount: Decimal(100), category: cat)
            let entries = engine.evaluate(transaction: exactTx, user: user, rules: [rule], existingEntries: [])
            XCTAssertEqual(entries.count, 1)
            XCTAssertEqual(entries[0].entryType, .allocation)
            XCTAssertEqual(entries[0].outcome, .zeroExactMultiple)
            XCTAssertEqual(entries[0].amount, Decimal(0))
        }

        // Fractional paise round-ups
        let tx10050Food = makeTransaction(userId: user.id, amount: Decimal(string: "100.50")!, category: .foodAndDining)
        XCTAssertEqual(
            engine.evaluate(transaction: tx10050Food, user: user, rules: [round10], existingEntries: []).first?.amount,
            Decimal(string: "9.50")!
        )

        let tx10050Groceries = makeTransaction(userId: user.id, amount: Decimal(string: "100.50")!, category: .groceries)
        XCTAssertEqual(
            engine.evaluate(transaction: tx10050Groceries, user: user, rules: [round50], existingEntries: []).first?.amount,
            Decimal(string: "49.50")!
        )

        let tx10050Shopping = makeTransaction(userId: user.id, amount: Decimal(string: "100.50")!, category: .shopping)
        XCTAssertEqual(
            engine.evaluate(transaction: tx10050Shopping, user: user, rules: [round100], existingEntries: []).first?.amount,
            Decimal(string: "99.50")!
        )

        // ₹0.01 -> ₹9.99 under ₹10 round-up; ₹1275 -> ₹25 under ₹50 round-up
        let txOnePaisa = makeTransaction(userId: user.id, amount: Decimal(string: "0.01")!, category: .foodAndDining)
        XCTAssertEqual(
            engine.evaluate(transaction: txOnePaisa, user: user, rules: [round10], existingEntries: []).first?.amount,
            Decimal(string: "9.99")!
        )
        let tx1275 = makeTransaction(userId: user.id, amount: Decimal(1275), category: .groceries)
        XCTAssertEqual(
            engine.evaluate(transaction: tx1275, user: user, rules: [round50], existingEntries: []).first?.amount,
            Decimal(25)
        )
    }

    // MARK: - 4. Daily Limit Enforcement & Asia/Kolkata Boundary

    func testDailyLimitEnforcementAndISTDayBoundary() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(200))
        let rule = AllocationRule(
            userId: user.id,
            name: "10% Food",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10),
            dailyCap: Decimal(150)
        )

        let mar15LateIST = istDate(year: 2026, month: 3, day: 15, hour: 23, minute: 59)
        let mar16MidnightIST = istDate(year: 2026, month: 3, day: 16, hour: 0, minute: 0)

        // Tx1: 10% of 1000 = 100 (within 150 rule cap and 200 user daily limit)
        let tx1 = makeTransaction(userId: user.id, reference: "DAY-1", amount: Decimal(1000), timestamp: mar15LateIST)
        let e1 = engine.evaluate(transaction: tx1, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(e1[0].amount, Decimal(100))
        XCTAssertEqual(e1[0].outcome, .allocated)

        // Tx2 same IST day: raw 100, clamped by rule dailyCap (150 - 100 = 50)
        let tx2 = makeTransaction(userId: user.id, reference: "DAY-2", amount: Decimal(1000), timestamp: mar15LateIST)
        let e2 = engine.evaluate(transaction: tx2, user: user, rules: [rule], existingEntries: e1)
        XCTAssertEqual(e2[0].amount, Decimal(50))
        XCTAssertEqual(e2[0].outcome, .cappedPartial)

        // Tx3 same IST day: rule dailyCap exhausted -> blockedDailyLimit
        let tx3 = makeTransaction(userId: user.id, reference: "DAY-3", amount: Decimal(500), timestamp: mar15LateIST)
        let e3 = engine.evaluate(transaction: tx3, user: user, rules: [rule], existingEntries: e1 + e2)
        XCTAssertEqual(e3[0].amount, Decimal(0))
        XCTAssertEqual(e3[0].outcome, .blockedDailyLimit)

        // Tx4 at 00:00 IST next day -> daily cap resets cleanly!
        let tx4 = makeTransaction(userId: user.id, reference: "DAY-4", amount: Decimal(1000), timestamp: mar16MidnightIST)
        let e4 = engine.evaluate(transaction: tx4, user: user, rules: [rule], existingEntries: e1 + e2 + e3)
        XCTAssertEqual(e4[0].amount, Decimal(100))
        XCTAssertEqual(e4[0].outcome, .allocated)
    }

    // MARK: - 5. Monthly Rule Limit Enforcement & Asia/Kolkata Month Boundary

    func testMonthlyRuleCapEnforcementAndISTMonthBoundary() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(500))
        let rule = AllocationRule(
            userId: user.id,
            name: "10% Food Monthly Capped",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10),
            dailyCap: Decimal(300),
            monthlyCap: Decimal(400)
        )

        let jan30 = istDate(year: 2026, month: 1, day: 30, hour: 12, minute: 0)
        let jan31End = istDate(year: 2026, month: 1, day: 31, hour: 23, minute: 59)
        let feb1Start = istDate(year: 2026, month: 2, day: 1, hour: 0, minute: 0)

        let tx1 = makeTransaction(userId: user.id, reference: "JAN-1", amount: Decimal(3000), timestamp: jan30)
        let e1 = engine.evaluate(transaction: tx1, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(e1[0].amount, Decimal(300))

        // Jan 31: raw 200, monthlyCap remaining = 400 - 300 = 100 -> cappedPartial
        let tx2 = makeTransaction(userId: user.id, reference: "JAN-2", amount: Decimal(2000), timestamp: jan31End)
        let e2 = engine.evaluate(transaction: tx2, user: user, rules: [rule], existingEntries: e1)
        XCTAssertEqual(e2[0].amount, Decimal(100))
        XCTAssertEqual(e2[0].outcome, .cappedPartial)

        // Jan 31 again: monthlyCap exhausted -> blockedMonthlyLimit
        let tx3 = makeTransaction(userId: user.id, reference: "JAN-3", amount: Decimal(500), timestamp: jan31End)
        let e3 = engine.evaluate(transaction: tx3, user: user, rules: [rule], existingEntries: e1 + e2)
        XCTAssertEqual(e3[0].amount, Decimal(0))
        XCTAssertEqual(e3[0].outcome, .blockedMonthlyLimit)

        // Feb 1 00:00 IST: monthlyCap resets!
        let tx4 = makeTransaction(userId: user.id, reference: "FEB-1", amount: Decimal(2000), timestamp: feb1Start)
        let e4 = engine.evaluate(transaction: tx4, user: user, rules: [rule], existingEntries: e1 + e2 + e3)
        XCTAssertEqual(e4[0].amount, Decimal(200))
        XCTAssertEqual(e4[0].outcome, .allocated)
    }

    // MARK: - 6. Monthly Budget Exhaustion & Reversal Headroom Restoration

    func testMonthlyBudgetExhaustionAndReversalRestore() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(300), dailyLimit: Decimal(300))
        let rule = AllocationRule(
            userId: user.id,
            name: "10% Food",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10)
        )

        let day1 = istDate(year: 2026, month: 4, day: 1, hour: 10, minute: 0)
        let day2 = istDate(year: 2026, month: 4, day: 2, hour: 10, minute: 0)
        let day3 = istDate(year: 2026, month: 4, day: 3, hour: 10, minute: 0)

        let tx1 = makeTransaction(userId: user.id, reference: "BUD-1", amount: Decimal(2500), timestamp: day1)
        let e1 = engine.evaluate(transaction: tx1, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(e1[0].amount, Decimal(250))

        // Day 2: raw 100, remaining monthly budget = 50 -> cappedPartial
        let tx2 = makeTransaction(userId: user.id, reference: "BUD-2", amount: Decimal(1000), timestamp: day2)
        let e2 = engine.evaluate(transaction: tx2, user: user, rules: [rule], existingEntries: e1)
        XCTAssertEqual(e2[0].amount, Decimal(50))
        XCTAssertEqual(e2[0].outcome, .cappedPartial)

        // Day 3: monthly budget exhausted -> blockedMonthlyBudgetExhausted
        let tx3 = makeTransaction(userId: user.id, reference: "BUD-3", amount: Decimal(500), timestamp: day3)
        let e3 = engine.evaluate(transaction: tx3, user: user, rules: [rule], existingEntries: e1 + e2)
        XCTAssertEqual(e3[0].amount, Decimal(0))
        XCTAssertEqual(e3[0].outcome, .blockedMonthlyBudgetExhausted)

        // Refund tx2 (-₹50) restores ₹50 monthly budget headroom in April
        let refundTx2 = makeTransaction(
            userId: user.id,
            reference: "BUD-2-REF",
            amount: Decimal(1000),
            timestamp: day3,
            status: .refunded,
            relatedReference: "BUD-2"
        )
        let e4 = engine.evaluate(transaction: refundTx2, user: user, rules: [rule], existingEntries: e1 + e2 + e3)
        XCTAssertEqual(e4[0].amount, Decimal(-50))

        let tx4 = makeTransaction(userId: user.id, reference: "BUD-4", amount: Decimal(500), timestamp: day3)
        let e5 = engine.evaluate(transaction: tx4, user: user, rules: [rule], existingEntries: e1 + e2 + e3 + e4)
        XCTAssertEqual(e5[0].amount, Decimal(50))
        XCTAssertEqual(e5[0].outcome, .allocated)

        // Cross-month refund in May for April's tx1 (-₹250) must NOT inflate May's budget above ₹300
        let mayDay1 = istDate(year: 2026, month: 5, day: 1, hour: 10, minute: 0)
        let crossMonthRefund = makeTransaction(
            userId: user.id,
            reference: "BUD-1-MAY-REF",
            amount: Decimal(2500),
            timestamp: mayDay1,
            status: .refunded,
            relatedReference: "BUD-1"
        )
        let e6 = engine.evaluate(transaction: crossMonthRefund, user: user, rules: [rule], existingEntries: e1 + e2 + e3 + e4 + e5)
        XCTAssertEqual(e6[0].amount, Decimal(-250))

        // May allocation is still bounded by ₹300 (dailyLimit & monthlyBudget), not 300 + 250 = 550
        let mayTx = makeTransaction(userId: user.id, reference: "MAY-1", amount: Decimal(4000), timestamp: mayDay1)
        let e7 = engine.evaluate(transaction: mayTx, user: user, rules: [rule], existingEntries: e1 + e2 + e3 + e4 + e5 + e6)
        XCTAssertEqual(e7[0].amount, Decimal(300))
        XCTAssertEqual(e7[0].outcome, .cappedPartial)
    }

    // MARK: - 7. Duplicate Transactions & Invalid Transactions

    func testDuplicateTransactionProtectionAndInvalidTransactions() async throws {
        let engine = AllocationEngine()
        let user = makeUser(dataSourceConnected: false, dataSourceConsentGranted: false)
        let rule = AllocationRule(userId: user.id, name: "10% Food", category: .foodAndDining, ruleType: .percentage, percentageValue: Decimal(10))

        // Invalid transactions: failed, cancelled, amount <= 0, non-INR, disconnected connected-source
        let invalidTxs: [Transaction] = [
            makeTransaction(userId: user.id, reference: "INV-1", amount: Decimal(500), status: .failed),
            makeTransaction(userId: user.id, reference: "INV-2", amount: Decimal(500), status: .cancelled),
            makeTransaction(userId: user.id, reference: "INV-3", amount: Decimal(0)),
            makeTransaction(userId: user.id, reference: "INV-4", amount: Decimal(500), currency: "USD"),
            makeTransaction(userId: user.id, reference: "INV-5", amount: Decimal(500), source: .connected)
        ]
        for tx in invalidTxs {
            let entries = engine.evaluate(transaction: tx, user: user, rules: [rule], existingEntries: [])
            XCTAssertEqual(entries.first?.outcome, .blockedInvalidTransaction)
            XCTAssertEqual(entries.first?.amount, Decimal(0))
        }

        // Coordinator duplicate protection (including tx4 from seeder which has NO ledger entry)
        let env = try await makeCoordinator(storeName: "dup_seeded.json", launchMode: .uitestSeeded)
        let seededUser = try await env.prefsRepo.getUser()!
        let beforeSummary = try await env.coordinator.currentBalanceSummary()

        // Duplicate of tx1 (already has ledger entry)
        let dupTx1 = makeTransaction(userId: seededUser.id, reference: "UPI-SEED-1001", merchant: "Swiggy Dup", amount: Decimal(450))
        let res1 = try await env.coordinator.ingestAndEvaluate(transaction: dupTx1)
        XCTAssertEqual(res1.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(res1.entries.first?.amount, Decimal(0))

        // Duplicate of tx4 ("UPI-SEED-1004" Uber India, .transport — exists in transactions WITHOUT ledger entry!)
        let dupTx4 = makeTransaction(userId: seededUser.id, reference: "UPI-SEED-1004", merchant: "Fake Overwrite", amount: Decimal(999), category: .foodAndDining)
        let res4 = try await env.coordinator.ingestAndEvaluate(transaction: dupTx4)
        XCTAssertEqual(res4.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(res4.entries.first?.amount, Decimal(0))

        // Verify original tx4 was NOT overwritten
        let allTxs = try await env.txRepo.fetchTransactions()
        let storedTx4 = allTxs.first { $0.externalReference == "UPI-SEED-1004" }
        XCTAssertEqual(storedTx4?.merchantName, "Uber India")
        XCTAssertEqual(storedTx4?.amount, Decimal(320))

        let afterSummary = try await env.coordinator.currentBalanceSummary()
        XCTAssertEqual(afterSummary.calculatedAllocation, beforeSummary.calculatedAllocation)

        let logs = try await env.auditRepo.fetchLogs()
        XCTAssertTrue(logs.contains { $0.action == .transactionDuplicateBlocked })
    }

    // MARK: - 8. Refund Handling (Single & Multi-Rule, Preserves Originals)

    func testRefundHandlingSingleAndMultiRuleNoDuplicateReversal() {
        let engine = AllocationEngine()
        let user = makeUser()
        let t0 = istDate(year: 2026, month: 5, day: 1, hour: 10, minute: 0)
        let ruleA = AllocationRule(userId: user.id, name: "Rule A", category: .foodAndDining, ruleType: .percentage, percentageValue: Decimal(10), createdAt: t0)
        let ruleB = AllocationRule(userId: user.id, name: "Rule B", category: .foodAndDining, ruleType: .fixed, fixedAmount: Decimal(20), createdAt: t0.addingTimeInterval(60))

        let originalTx = makeTransaction(userId: user.id, reference: "MULTI-ORIG-1", amount: Decimal(500), timestamp: t0)
        let origEntries = engine.evaluate(transaction: originalTx, user: user, rules: [ruleA, ruleB], existingEntries: [])
        XCTAssertEqual(origEntries.count, 2)
        XCTAssertEqual(origEntries[0].amount, Decimal(50))
        XCTAssertEqual(origEntries[1].amount, Decimal(20))

        let refundTx = makeTransaction(
            userId: user.id,
            reference: "MULTI-REFUND-1",
            amount: Decimal(500),
            timestamp: t0.addingTimeInterval(3600),
            status: .refunded,
            relatedReference: "MULTI-ORIG-1"
        )
        let revEntries = engine.evaluate(transaction: refundTx, user: user, rules: [ruleA, ruleB], existingEntries: origEntries)
        XCTAssertEqual(revEntries.count, 2)
        XCTAssertEqual(revEntries[0].entryType, .compensatingReversal)
        XCTAssertEqual(revEntries[0].outcome, .compensatingReversal)
        XCTAssertEqual(revEntries[0].amount, Decimal(-50))
        XCTAssertEqual(revEntries[0].linkedEntryId, origEntries[0].id)
        XCTAssertEqual(revEntries[1].amount, Decimal(-20))
        XCTAssertEqual(revEntries[1].linkedEntryId, origEntries[1].id)

        // Original entries remain unmutated in combined ledger; net = 0
        let combined = origEntries + revEntries
        XCTAssertEqual(combined.reduce(Decimal(0)) { $0 + $1.amount }, Decimal(0))

        // Second distinct refund referencing same original cannot double-reverse
        let secondRefund = makeTransaction(
            userId: user.id,
            reference: "MULTI-REFUND-2",
            amount: Decimal(500),
            timestamp: t0.addingTimeInterval(7200),
            status: .refunded,
            relatedReference: "MULTI-ORIG-1"
        )
        let blockedSecond = engine.evaluate(transaction: secondRefund, user: user, rules: [ruleA, ruleB], existingEntries: combined)
        XCTAssertEqual(blockedSecond.count, 1)
        XCTAssertEqual(blockedSecond[0].outcome, .blockedRefundNoPriorAllocation)
    }

    // MARK: - 9. Reversed Transactions (Standalone, Linked, In-Place)

    func testReversedTransactionsStandaloneLinkedAndInPlace() {
        let engine = AllocationEngine()
        let user = makeUser()
        let rule = AllocationRule(userId: user.id, name: "10% Food", category: .foodAndDining, ruleType: .percentage, percentageValue: Decimal(10))

        // Standalone reversed tx with no prior allocation
        let standaloneRev = makeTransaction(userId: user.id, reference: "REV-NONE", amount: Decimal(400), status: .reversed)
        let standaloneEntries = engine.evaluate(transaction: standaloneRev, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(standaloneEntries.count, 1)
        XCTAssertEqual(standaloneEntries[0].outcome, .blockedRefundNoPriorAllocation)
        XCTAssertEqual(standaloneEntries[0].amount, Decimal(0))

        // In-place reversal (same transaction updated to .reversed with relatedReference == nil)
        var tx = makeTransaction(userId: user.id, reference: "INPLACE-1", amount: Decimal(400))
        let allocEntries = engine.evaluate(transaction: tx, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(allocEntries[0].amount, Decimal(40))

        tx.status = .reversed
        let inPlaceReversal = engine.evaluate(transaction: tx, user: user, rules: [rule], existingEntries: allocEntries)
        XCTAssertEqual(inPlaceReversal.count, 1)
        XCTAssertEqual(inPlaceReversal[0].outcome, .compensatingReversal)
        XCTAssertEqual(inPlaceReversal[0].amount, Decimal(-40))
        XCTAssertEqual(inPlaceReversal[0].linkedEntryId, allocEntries[0].id)

        // Repeating the same in-place reversed tx is blocked as duplicate
        let duplicateInPlace = engine.evaluate(transaction: tx, user: user, rules: [rule], existingEntries: allocEntries + inPlaceReversal)
        XCTAssertEqual(duplicateInPlace[0].outcome, .blockedDuplicate)
    }

    // MARK: - 10. Paused Rules, Draft Rules, Excluded Categories & Global Pause

    func testPausedDraftExcludedAndGlobalPauseRules() {
        let engine = AllocationEngine()
        let user = makeUser()

        let pausedRule = AllocationRule(userId: user.id, name: "Paused", category: .shopping, ruleType: .fixed, fixedAmount: Decimal(25), status: .paused)
        let draftRule = AllocationRule(userId: user.id, name: "Draft", category: .travel, ruleType: .fixed, fixedAmount: Decimal(50), status: .draft)
        let excludedRule = AllocationRule(userId: user.id, name: "Excluded", category: .groceries, ruleType: .fixed, fixedAmount: Decimal(20), excludedCategories: [.groceries], status: .active)
        let activeRule = AllocationRule(userId: user.id, name: "Active", category: .foodAndDining, ruleType: .fixed, fixedAmount: Decimal(30), status: .active)

        let pausedEntries = engine.evaluate(
            transaction: makeTransaction(userId: user.id, amount: Decimal(500), category: .shopping),
            user: user,
            rules: [pausedRule],
            existingEntries: []
        )
        XCTAssertEqual(pausedEntries[0].outcome, .blockedRulePaused)
        XCTAssertEqual(pausedEntries[0].ruleId, pausedRule.id)

        let draftEntries = engine.evaluate(
            transaction: makeTransaction(userId: user.id, amount: Decimal(500), category: .travel),
            user: user,
            rules: [draftRule],
            existingEntries: []
        )
        XCTAssertEqual(draftEntries[0].outcome, .blockedRulePaused)

        let excludedEntries = engine.evaluate(
            transaction: makeTransaction(userId: user.id, amount: Decimal(500), category: .groceries),
            user: user,
            rules: [excludedRule],
            existingEntries: []
        )
        XCTAssertEqual(excludedEntries[0].outcome, .blockedCategoryIneligible)

        let globalPausedUser = makeUser(id: user.id, globalPaused: true)
        let globalPausedEntries = engine.evaluate(
            transaction: makeTransaction(userId: user.id, amount: Decimal(500), category: .foodAndDining),
            user: globalPausedUser,
            rules: [activeRule],
            existingEntries: []
        )
        XCTAssertEqual(globalPausedEntries[0].outcome, .blockedRulePaused)
        XCTAssertEqual(globalPausedEntries[0].amount, Decimal(0))
    }

    // MARK: - 11. Multiple Rules Deterministic Ordering & Shared Limits

    func testMultipleRulesDeterministicOrderingAndSharedLimits() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(100))
        let baseDate = istDate(year: 2026, month: 6, day: 10, hour: 12, minute: 0)

        let earlierRule = AllocationRule(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            userId: user.id,
            name: "First Rule ₹60",
            category: .foodAndDining,
            ruleType: .fixed,
            fixedAmount: Decimal(60),
            createdAt: baseDate
        )
        let laterRule = AllocationRule(
            id: UUID(uuidString: "22222222-2222-2222-2222-222222222222")!,
            userId: user.id,
            name: "Second Rule ₹60",
            category: .foodAndDining,
            ruleType: .fixed,
            fixedAmount: Decimal(60),
            createdAt: baseDate.addingTimeInterval(60)
        )

        let tx = makeTransaction(userId: user.id, amount: Decimal(500), timestamp: baseDate, category: .foodAndDining)
        // Pass rules in reverse order; engine must sort by (createdAt, id.uuidString)
        let entries = engine.evaluate(transaction: tx, user: user, rules: [laterRule, earlierRule], existingEntries: [])
        XCTAssertEqual(entries.count, 2)
        XCTAssertEqual(entries[0].ruleId, earlierRule.id)
        XCTAssertEqual(entries[0].amount, Decimal(60))
        XCTAssertEqual(entries[0].outcome, .allocated)

        XCTAssertEqual(entries[1].ruleId, laterRule.id)
        XCTAssertEqual(entries[1].amount, Decimal(40)) // 100 daily limit - 60 = 40
        XCTAssertEqual(entries[1].outcome, .cappedPartial)
    }

    // MARK: - 12. Rule Version Changes Recorded in Ledger

    func testRuleVersionChangesRecordedInLedger() async throws {
        let env = try await makeCoordinator(storeName: "rule_versions.json")
        let user = makeUser()
        try await env.store.mutate { snapshot in
            snapshot.user = user
        }

        var rule = AllocationRule(
            userId: user.id,
            name: "Dining Rule",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(5)
        )
        rule = try await env.ruleRepo.saveRule(rule)
        XCTAssertEqual(rule.version, 1)

        let tx1 = makeTransaction(userId: user.id, reference: "VER-1", amount: Decimal(1000))
        let res1 = try await env.coordinator.ingestAndEvaluate(transaction: tx1)
        XCTAssertEqual(res1.entries.first?.ruleVersion, 1)
        XCTAssertEqual(res1.entries.first?.amount, Decimal(50))

        // Pause/resume does not increment version
        rule = try await env.coordinator.pauseRule(id: rule.id)
        XCTAssertEqual(rule.version, 1)
        rule = try await env.coordinator.resumeRule(id: rule.id)
        XCTAssertEqual(rule.version, 1)

        // Parameter change increments version to 2
        rule.percentageValue = Decimal(10)
        rule = try await env.ruleRepo.saveRule(rule)
        XCTAssertEqual(rule.version, 2)

        let tx2 = makeTransaction(userId: user.id, reference: "VER-2", amount: Decimal(1000))
        let res2 = try await env.coordinator.ingestAndEvaluate(transaction: tx2)
        XCTAssertEqual(res2.entries.first?.ruleVersion, 2)
        XCTAssertEqual(res2.entries.first?.amount, Decimal(100))

        let allEntries = try await env.ledgerRepo.fetchEntries()
        XCTAssertEqual(allEntries.first { $0.transactionReference == "VER-1" }?.ruleVersion, 1)
        XCTAssertEqual(allEntries.first { $0.transactionReference == "VER-2" }?.ruleVersion, 2)
    }

    // MARK: - 13. Cash Buffer Guardrail (#9) Clamping, Blocking & Nil Skip

    func testCashBufferGuardrailNineClampingBlockingAndNilSkip() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(500), cashBuffer: Decimal(2000))
        let rule1 = AllocationRule(userId: user.id, name: "Rule 1", category: .foodAndDining, ruleType: .fixed, fixedAmount: Decimal(30), createdAt: Date(timeIntervalSince1970: 100))
        let rule2 = AllocationRule(userId: user.id, name: "Rule 2", category: .foodAndDining, ruleType: .fixed, fixedAmount: Decimal(30), createdAt: Date(timeIntervalSince1970: 200))

        // nil balance snapshot skips Guardrail #9
        let txNil = makeTransaction(userId: user.id, reference: "BUF-NIL", amount: Decimal(500), availableBalanceSnapshot: nil)
        let eNil = engine.evaluate(transaction: txNil, user: user, rules: [rule1], existingEntries: [])
        XCTAssertEqual(eNil[0].amount, Decimal(30))
        XCTAssertEqual(eNil[0].outcome, .allocated)

        // Balance = 2040, buffer = 2000 -> total headroom = 40; Rule 1 takes 30, Rule 2 clamped to 10
        let txClamp = makeTransaction(userId: user.id, reference: "BUF-CLAMP", amount: Decimal(500), availableBalanceSnapshot: Decimal(2040))
        let eClamp = engine.evaluate(transaction: txClamp, user: user, rules: [rule1, rule2], existingEntries: [])
        XCTAssertEqual(eClamp.count, 2)
        XCTAssertEqual(eClamp[0].amount, Decimal(30))
        XCTAssertEqual(eClamp[0].outcome, .allocated)
        XCTAssertEqual(eClamp[1].amount, Decimal(10))
        XCTAssertEqual(eClamp[1].outcome, .cappedPartial)

        // Balance <= buffer -> blockedCashBuffer
        let txBlock = makeTransaction(userId: user.id, reference: "BUF-BLOCK", amount: Decimal(500), availableBalanceSnapshot: Decimal(2000))
        let eBlock = engine.evaluate(transaction: txBlock, user: user, rules: [rule1], existingEntries: [])
        XCTAssertEqual(eBlock[0].amount, Decimal(0))
        XCTAssertEqual(eBlock[0].outcome, .blockedCashBuffer)
    }

    // MARK: - 14. Uncertain Category Confirmation & Single Re-Evaluation

    func testUncertainCategoryDeferredThenConfirmedReevaluation() async throws {
        let env = try await makeCoordinator(storeName: "category_confirm.json", launchMode: .uitestSeeded)
        let user = try await env.prefsRepo.getUser()!

        // Seeded tx7 ("UPI-SEED-1007", Metro Mart, ₹240) is initially deferred
        let txs = try await env.txRepo.fetchTransactions()
        let tx7 = try XCTUnwrap(txs.first { $0.externalReference == "UPI-SEED-1007" })
        let initialEntries = try await env.ledgerRepo.fetchEntries()
        XCTAssertEqual(
            initialEntries.first { $0.transactionReference == "UPI-SEED-1007" }?.outcome,
            .blockedAwaitingCategoryConfirmation
        )

        // Confirming seeded tx7 as .foodAndDining re-evaluates once and allocates ₹24 (10% of ₹240)
        let tx7Confirmed = try await env.coordinator.confirmTransactionCategory(
            transactionId: tx7.id,
            category: .foodAndDining
        )
        XCTAssertEqual(tx7Confirmed.entries.count, 1)
        XCTAssertEqual(tx7Confirmed.entries[0].outcome, .allocated)
        XCTAssertEqual(tx7Confirmed.entries[0].amount, Decimal(24))

        // Verify a fresh deferred transaction rejects duplicate ingestion while unconfirmed
        let freshUncertain = makeTransaction(
            userId: user.id,
            reference: "UPI-UNCERTAIN-NEW",
            merchant: "Corner Store",
            amount: Decimal(300),
            category: .other,
            confidence: .low,
            needsConfirmation: true,
            userConfirmed: false
        )
        let deferredResult = try await env.coordinator.ingestAndEvaluate(transaction: freshUncertain)
        XCTAssertEqual(deferredResult.entries.count, 1)
        XCTAssertEqual(deferredResult.entries[0].outcome, .blockedAwaitingCategoryConfirmation)
        XCTAssertNil(deferredResult.entries[0].ruleId)
        XCTAssertEqual(deferredResult.entries[0].amount, Decimal(0))

        let dupUnconfirmed = makeTransaction(
            id: freshUncertain.id,
            userId: user.id,
            reference: freshUncertain.externalReference,
            merchant: freshUncertain.merchantName,
            amount: freshUncertain.amount,
            category: .foodAndDining,
            confidence: .high,
            needsConfirmation: false,
            userConfirmed: true
        )
        let dupResult = try await env.coordinator.ingestAndEvaluate(transaction: dupUnconfirmed)
        XCTAssertEqual(dupResult.entries.first?.outcome, .blockedDuplicate)

        // Verify fresh deferred transaction -> confirm -> allocates ₹30 -> subsequent confirm blocked
        let confirmableUncertain = makeTransaction(
            userId: user.id,
            reference: "UPI-UNCERTAIN-CONFIRM",
            merchant: "Confirmable Store",
            amount: Decimal(300),
            category: .other,
            confidence: .low,
            needsConfirmation: true,
            userConfirmed: false
        )
        _ = try await env.coordinator.ingestAndEvaluate(transaction: confirmableUncertain)
        let confirmedResult = try await env.coordinator.confirmTransactionCategory(
            transactionId: confirmableUncertain.id,
            category: .foodAndDining
        )
        XCTAssertEqual(confirmedResult.entries.count, 1)
        XCTAssertEqual(confirmedResult.entries[0].outcome, .allocated)
        XCTAssertEqual(confirmedResult.entries[0].amount, Decimal(30))

        let secondConfirm = try await env.coordinator.confirmTransactionCategory(
            transactionId: confirmableUncertain.id,
            category: .foodAndDining
        )
        XCTAssertEqual(secondConfirm.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(secondConfirm.entries.first?.amount, Decimal(0))

        // Low-confidence unconfirmed transaction (even with needsConfirmation=false) also defers until confirmed
        let lowConfidenceTx = makeTransaction(
            userId: user.id,
            reference: "UPI-LOW-CONF-ONLY",
            merchant: "Mystery Vendor",
            amount: Decimal(400),
            category: .other,
            confidence: .low,
            needsConfirmation: false,
            userConfirmed: false
        )
        let lowDeferred = try await env.coordinator.ingestAndEvaluate(transaction: lowConfidenceTx)
        XCTAssertEqual(lowDeferred.entries.first?.outcome, .blockedAwaitingCategoryConfirmation)
        let lowConfirmed = try await env.coordinator.confirmTransactionCategory(
            transactionId: lowConfidenceTx.id,
            category: .foodAndDining
        )
        XCTAssertEqual(lowConfirmed.entries.first?.outcome, .allocated)
        XCTAssertEqual(lowConfirmed.entries.first?.amount, Decimal(40))
    }

    // MARK: - 15. Cross-Day & Cross-Month Refund Non-Inflation

    func testCrossDayAndCrossMonthRefundsDoNotInflateGrossAllocations() {
        let engine = AllocationEngine()
        let user = makeUser(monthlyBudget: Decimal(300), dailyLimit: Decimal(500))
        let rule = AllocationRule(
            userId: user.id,
            name: "10% Food",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10)
        )

        // Cross-day within a larger monthly budget
        let dailyUser = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(500))
        let dailyRule = AllocationRule(
            userId: dailyUser.id,
            name: "10% Food",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10)
        )
        let day1 = istDate(year: 2026, month: 4, day: 10, hour: 11, minute: 0)
        let day2 = istDate(year: 2026, month: 4, day: 11, hour: 11, minute: 0)

        let d1Tx = makeTransaction(userId: dailyUser.id, reference: "CD-1", amount: Decimal(3000), timestamp: day1)
        let d1Entries = engine.evaluate(transaction: d1Tx, user: dailyUser, rules: [dailyRule], existingEntries: [])
        XCTAssertEqual(d1Entries[0].amount, Decimal(300))

        let d2Refund = makeTransaction(
            userId: dailyUser.id,
            reference: "CD-1-REF",
            amount: Decimal(3000),
            timestamp: day2,
            status: .refunded,
            relatedReference: "CD-1"
        )
        let d2RefundEntries = engine.evaluate(transaction: d2Refund, user: dailyUser, rules: [dailyRule], existingEntries: d1Entries)
        XCTAssertEqual(d2RefundEntries[0].amount, Decimal(-300))

        let d2Tx2 = makeTransaction(userId: dailyUser.id, reference: "CD-2", amount: Decimal(5000), timestamp: day2)
        let d2Entries2 = engine.evaluate(transaction: d2Tx2, user: dailyUser, rules: [dailyRule], existingEntries: d1Entries + d2RefundEntries)
        XCTAssertEqual(d2Entries2[0].amount, Decimal(500))
        XCTAssertEqual(d2Entries2[0].outcome, .allocated)

        // Day 2 gross allocation is already ₹500 == dailyLimit; Day 2 tx3 MUST be blocked (not inflated to ₹800)
        let d2Tx3 = makeTransaction(userId: dailyUser.id, reference: "CD-3", amount: Decimal(3000), timestamp: day2)
        let d2Entries3 = engine.evaluate(
            transaction: d2Tx3,
            user: dailyUser,
            rules: [dailyRule],
            existingEntries: d1Entries + d2RefundEntries + d2Entries2
        )
        XCTAssertEqual(d2Entries3[0].amount, Decimal(0))
        XCTAssertEqual(d2Entries3[0].outcome, .blockedDailyLimit)
        XCTAssertEqual(
            engine.dailyAllocatedAmount(on: day2, userId: dailyUser.id, in: d1Entries + d2RefundEntries + d2Entries2 + d2Entries3),
            Decimal(500)
        )

        // Cross-month refund in May for April's ₹300 must NOT inflate May gross allocations above ₹300
        let apr30 = istDate(year: 2026, month: 4, day: 30, hour: 15, minute: 0)
        let may1 = istDate(year: 2026, month: 5, day: 1, hour: 15, minute: 0)
        let may2 = istDate(year: 2026, month: 5, day: 2, hour: 15, minute: 0)
        let may3 = istDate(year: 2026, month: 5, day: 3, hour: 15, minute: 0)

        let aprTx = makeTransaction(userId: user.id, reference: "CM-APR", amount: Decimal(3000), timestamp: apr30)
        let aprEntries = engine.evaluate(transaction: aprTx, user: user, rules: [rule], existingEntries: [])
        XCTAssertEqual(aprEntries[0].amount, Decimal(300))

        let mayRefund = makeTransaction(
            userId: user.id,
            reference: "CM-MAY-REF",
            amount: Decimal(3000),
            timestamp: may1,
            status: .refunded,
            relatedReference: "CM-APR"
        )
        let mayRefundEntries = engine.evaluate(transaction: mayRefund, user: user, rules: [rule], existingEntries: aprEntries)
        XCTAssertEqual(mayRefundEntries[0].amount, Decimal(-300))

        let mayTx2 = makeTransaction(userId: user.id, reference: "CM-MAY-2", amount: Decimal(3000), timestamp: may2)
        let mayEntries2 = engine.evaluate(transaction: mayTx2, user: user, rules: [rule], existingEntries: aprEntries + mayRefundEntries)
        XCTAssertEqual(mayEntries2[0].amount, Decimal(300))

        // May 3 tx3 MUST be blocked by monthly budget exhaustion (not inflated to ₹600)
        let mayTx3 = makeTransaction(userId: user.id, reference: "CM-MAY-3", amount: Decimal(3000), timestamp: may3)
        let mayEntries3 = engine.evaluate(
            transaction: mayTx3,
            user: user,
            rules: [rule],
            existingEntries: aprEntries + mayRefundEntries + mayEntries2
        )
        XCTAssertEqual(mayEntries3[0].amount, Decimal(0))
        XCTAssertEqual(mayEntries3[0].outcome, .blockedMonthlyBudgetExhausted)
        XCTAssertEqual(
            engine.monthlyAllocatedAmount(inMonthOf: may3, userId: user.id, in: aprEntries + mayRefundEntries + mayEntries2 + mayEntries3),
            Decimal(300)
        )
    }

    // MARK: - 16. Duplicate Ingestion of Unconfirmed tx7 Does Not Brick Confirmation

    func testDuplicateIngestionOfUnconfirmedTransactionDoesNotBrickConfirmation() async throws {
        let env = try await makeCoordinator(storeName: "tx7_dup_confirm.json", launchMode: .uitestSeeded)
        let seededUser = try await env.prefsRepo.getUser()!
        let txs = try await env.txRepo.fetchTransactions()
        let tx7 = try XCTUnwrap(txs.first { $0.externalReference == "UPI-SEED-1007" })

        // Duplicate ingestion while tx7 is unconfirmed returns .blockedDuplicate (₹0) & logs audit entry
        let dupTx7 = makeTransaction(
            id: tx7.id,
            userId: seededUser.id,
            reference: tx7.externalReference,
            merchant: tx7.merchantName,
            amount: tx7.amount,
            category: .groceries,
            confidence: .high,
            needsConfirmation: false,
            userConfirmed: true
        )
        let dupRes = try await env.coordinator.ingestAndEvaluate(transaction: dupTx7)
        XCTAssertEqual(dupRes.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(dupRes.entries.first?.amount, Decimal(0))

        // Confirming tx7 afterwards MUST still succeed and allocate once (₹240 -> next ₹50 = ₹10)
        let confirmRes = try await env.coordinator.confirmTransactionCategory(
            transactionId: tx7.id,
            category: .groceries
        )
        XCTAssertEqual(confirmRes.entries.count, 1)
        XCTAssertEqual(confirmRes.entries[0].outcome, .allocated)
        XCTAssertEqual(confirmRes.entries[0].amount, Decimal(10))

        // Subsequent ingestion and confirmation of tx7 both hit .blockedDuplicate
        let postConfirmIngest = try await env.coordinator.ingestAndEvaluate(transaction: dupTx7)
        XCTAssertEqual(postConfirmIngest.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(postConfirmIngest.entries.first?.amount, Decimal(0))

        let postConfirmSecond = try await env.coordinator.confirmTransactionCategory(
            transactionId: tx7.id,
            category: .foodAndDining
        )
        XCTAssertEqual(postConfirmSecond.entries.first?.outcome, .blockedDuplicate)
        XCTAssertEqual(postConfirmSecond.entries.first?.amount, Decimal(0))
    }

    // MARK: - 17. In-Place Reversal via Coordinator

    func testInPlaceReversalViaCoordinatorUpdatesStatusAndEmitsRefundNotification() async throws {
        let env = try await makeCoordinator(storeName: "inplace_coord.json")
        let user = makeUser()
        try await env.store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(10000)
        }
        _ = try await env.ruleRepo.saveRule(
            AllocationRule(
                userId: user.id,
                name: "10% Food",
                category: .foodAndDining,
                ruleType: .percentage,
                percentageValue: Decimal(10)
            )
        )

        let settledTx = makeTransaction(
            userId: user.id,
            reference: "INPLACE-COORD-1",
            merchant: "Cafe Aroma",
            amount: Decimal(500),
            status: .settled
        )
        let firstRes = try await env.coordinator.ingestAndEvaluate(transaction: settledTx)
        XCTAssertEqual(firstRes.entries.first?.outcome, .allocated)
        XCTAssertEqual(firstRes.entries.first?.amount, Decimal(50))

        // Re-ingest same reference with .refunded and relatedTransactionReference == nil
        var inPlaceRefund = settledTx
        inPlaceRefund.status = .refunded
        inPlaceRefund.relatedTransactionReference = nil
        let reversalRes = try await env.coordinator.ingestAndEvaluate(transaction: inPlaceRefund)
        XCTAssertEqual(reversalRes.entries.count, 1)
        XCTAssertEqual(reversalRes.entries[0].entryType, .compensatingReversal)
        XCTAssertEqual(reversalRes.entries[0].outcome, .compensatingReversal)
        XCTAssertEqual(reversalRes.entries[0].amount, Decimal(-50))
        XCTAssertEqual(reversalRes.transaction.status, .refunded)
        XCTAssertTrue(reversalRes.notifications.contains { $0.eventType == .refundDetected })

        let storedTx = try await env.txRepo.fetchTransactions().first { $0.externalReference == "INPLACE-COORD-1" }
        XCTAssertEqual(storedTx?.status, .refunded)

        let auditLogsBeforeDup = try await env.auditRepo.fetchLogs()
        XCTAssertFalse(auditLogsBeforeDup.contains { $0.action == .transactionDuplicateBlocked })

        // Repeating the same in-place reversal now blocks as duplicate and logs .transactionDuplicateBlocked
        let dupReversalRes = try await env.coordinator.ingestAndEvaluate(transaction: inPlaceRefund)
        XCTAssertEqual(dupReversalRes.entries.first?.outcome, .blockedDuplicate)
        XCTAssertTrue(dupReversalRes.notifications.isEmpty)
        let auditLogsAfterDup = try await env.auditRepo.fetchLogs()
        XCTAssertTrue(auditLogsAfterDup.contains { $0.action == .transactionDuplicateBlocked })
    }

    // MARK: - 18. Rule Daily Cap Notification Copy

    func testDailyRuleCapNotificationDistinguishesFromUserDailyLimit() async throws {
        let env = try await makeCoordinator(storeName: "rule_cap_notif.json")
        let user = makeUser(monthlyBudget: Decimal(5000), dailyLimit: Decimal(500))
        try await env.store.mutate { snapshot in
            snapshot.user = user
            snapshot.simulatedFundingBalance = Decimal(10000)
        }
        _ = try await env.ruleRepo.saveRule(
            AllocationRule(
                userId: user.id,
                name: "Dining Cap 150",
                category: .foodAndDining,
                ruleType: .fixed,
                fixedAmount: Decimal(150),
                dailyCap: Decimal(150)
            )
        )

        let tx1 = makeTransaction(userId: user.id, reference: "RCAP-1", amount: Decimal(500))
        _ = try await env.coordinator.ingestAndEvaluate(transaction: tx1)

        let tx2 = makeTransaction(userId: user.id, reference: "RCAP-2", amount: Decimal(500))
        let res2 = try await env.coordinator.ingestAndEvaluate(transaction: tx2)
        XCTAssertEqual(res2.entries.first?.outcome, .blockedDailyLimit)

        let dailyNotif = try XCTUnwrap(res2.notifications.first { $0.eventType == .dailyLimitReached })
        XCTAssertTrue(dailyNotif.message.contains("150"))
        XCTAssertFalse(dailyNotif.message.contains("500"))
    }
}
