import Foundation
import XCTest
@testable import SpareGold

final class PersistenceAndSecurityTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpareGoldTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let tempDirectory, FileManager.default.fileExists(atPath: tempDirectory.path) {
            try? FileManager.default.removeItem(at: tempDirectory)
        }
    }

    func testLocalStoreDecimalRoundTripAcrossReinstantiation() async throws {
        let storeURL = tempDirectory.appendingPathComponent("state.json")
        let keychain = InMemoryKeychainService()
        let store1 = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store1.bootstrap()

        let now = Date()
        let userId = UUID()
        let ruleId = UUID()
        let txId = UUID()
        let entryId = UUID()
        let orderId = UUID()
        let holdingId = UUID()

        let sumZeroPointThree = Decimal(string: "0.1")! + Decimal(string: "0.2")!
        let largePrecise = Decimal(string: "1234567890.123456")!

        let user = User(
            id: userId,
            fullName: "Priya Nair",
            email: "priya.nair@example.in",
            mobileNumber: "9812345678",
            preferences: FinancialPreferences(
                monthlyInvestmentBudget: Decimal(string: "100000.05")!,
                minimumCashBuffer: Decimal(string: "19.99")!,
                dailyAllocationLimit: Decimal(string: "123.45")!,
                preferredAllocationFrequency: .daily,
                investmentGoal: "Wealth Protection"
            ),
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            acceptedTermsAt: now,
            riskAcknowledged: true,
            riskAcknowledgedAt: now,
            dataSourceConnected: true,
            dataSourceConsentGranted: true,
            globalRulesPaused: false,
            createdAt: now,
            updatedAt: now
        )

        let rule = AllocationRule(
            id: ruleId,
            userId: userId,
            name: "Precision Rule",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(string: "12.345")!,
            dailyCap: Decimal(string: "500.01")!,
            monthlyCap: Decimal(string: "5000.99")!,
            excludedCategories: [.travel],
            status: .active,
            version: 2,
            createdAt: now,
            updatedAt: now
        )

        let transaction = Transaction(
            id: txId,
            userId: userId,
            externalReference: "UPI-ROUNDTRIP-001",
            merchantName: "Precision Merchant",
            amount: Decimal(string: "123.45")!,
            currency: "INR",
            timestamp: now,
            category: .foodAndDining,
            categoryConfidence: .high,
            needsCategoryConfirmation: false,
            userConfirmedCategory: true,
            status: .settled,
            source: .simulated,
            availableBalanceSnapshot: largePrecise,
            createdAt: now,
            updatedAt: now
        )

        let entry = AllocationEntry(
            id: entryId,
            sequenceNumber: 1,
            userId: userId,
            transactionId: txId,
            transactionReference: "UPI-ROUNDTRIP-001",
            ruleId: ruleId,
            ruleVersion: 2,
            entryType: .allocation,
            amount: sumZeroPointThree,
            timestamp: now,
            outcome: .allocated,
            formulaDescription: "0.1 + 0.2 precision check"
        )

        let negativeEntry = AllocationEntry(
            id: UUID(),
            sequenceNumber: 2,
            userId: userId,
            transactionId: txId,
            transactionReference: "UPI-ROUNDTRIP-001-REV",
            ruleId: ruleId,
            ruleVersion: 2,
            entryType: .compensatingReversal,
            amount: Decimal(string: "-42.17")!,
            timestamp: now,
            outcome: .compensatingReversal,
            formulaDescription: "Negative decimal precision check",
            linkedEntryId: entryId
        )

        let order = InvestmentOrder(
            id: orderId,
            userId: userId,
            idempotencyKey: "ORD-ROUNDTRIP-1",
            symbol: "GOLDBEES",
            requestedUnits: Decimal(2),
            filledUnits: Decimal(2),
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(string: "138.50")!,
            filledAmount: Decimal(string: "138.50")!,
            reservedPendingAmount: Decimal(string: "138.50")!,
            status: .filled,
            statusHistory: [
                OrderStatusEvent(status: .filled, timestamp: now, note: "Filled", filledUnitsAtEvent: Decimal(2))
            ],
            isSimulated: true,
            createdAt: now,
            updatedAt: now
        )

        let holding = Holding(
            id: holdingId,
            userId: userId,
            totalUnits: Decimal(2),
            averagePurchasePrice: Decimal(string: "68.50")!,
            totalInvestedCost: Decimal(string: "138.50")!,
            currentMarketPrice: Decimal(string: "69.25")!,
            lastUpdatedAt: now,
            isSimulated: true
        )

        try await store1.mutate { snapshot in
            snapshot.user = user
            snapshot.rules = [rule]
            snapshot.transactions = [transaction]
            snapshot.ledgerEntries = [entry, negativeEntry]
            snapshot.nextLedgerSequence = 3
            snapshot.orders = [order]
            snapshot.holding = holding
            snapshot.simulatedFundingBalance = Decimal(string: "99999.99")!
        }
        let writtenSnapshot = try await store1.read { $0 }

        let store2 = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store2.bootstrap()
        let reloadedSnapshot = try await store2.read { $0 }

        XCTAssertEqual(reloadedSnapshot, writtenSnapshot)
        XCTAssertEqual(reloadedSnapshot.ledgerEntries.first?.amount, Decimal(string: "0.3")!)
        XCTAssertEqual(reloadedSnapshot.ledgerEntries.last?.amount, Decimal(string: "-42.17")!)
        XCTAssertEqual(reloadedSnapshot.transactions.first?.availableBalanceSnapshot, largePrecise)
    }

    func testLocalStoreRejectsNaNDecimal() async throws {
        let storeURL = tempDirectory.appendingPathComponent("nan_guard.json")
        let keychain = InMemoryKeychainService()
        let store = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store.bootstrap()

        try await store.mutate { snapshot in
            snapshot.simulatedFundingBalance = Decimal(5000)
        }

        do {
            try await store.mutate { snapshot in
                snapshot.simulatedFundingBalance = Decimal.nan
            }
            XCTFail("Expected LocalStore.mutate to throw nonFiniteDecimal for Decimal.nan")
        } catch let error as LocalStoreError {
            guard case .nonFiniteDecimal = error else {
                XCTFail("Unexpected LocalStoreError: \(error)")
                return
            }
        }

        let reloadedStore = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await reloadedStore.bootstrap()
        let persistedBalance = try await reloadedStore.read { $0.simulatedFundingBalance }
        XCTAssertEqual(persistedBalance, Decimal(5000))
    }

    func testLocalStoreLaunchModesResetSeededAndPersistent() async throws {
        let storeURL = tempDirectory.appendingPathComponent("launch_modes.json")
        let keychain = InMemoryKeychainService()

        // 1. Seeded mode populates Aarav Sharma + Keychain session + Pending Gold >= 70
        let seededStore = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .uitestSeeded)
        try await seededStore.bootstrap()
        let seededSnapshot = try await seededStore.read { $0 }

        XCTAssertEqual(seededSnapshot.user?.fullName, "Aarav Sharma")
        XCTAssertFalse(seededSnapshot.rules.isEmpty)
        XCTAssertNotNil(seededSnapshot.holding)
        XCTAssertFalse(seededSnapshot.orders.isEmpty)
        XCTAssertEqual(seededSnapshot.simulatedFundingBalance, Decimal(15000))

        let totalLedger = seededSnapshot.ledgerEntries.reduce(Decimal(0)) { $0 + $1.amount }
        let totalReserved = seededSnapshot.orders.reduce(Decimal(0)) { $0 + $1.reservedPendingAmount }
        let netPendingGold = totalLedger - totalReserved
        XCTAssertEqual(netPendingGold, Decimal(165))
        XCTAssertGreaterThan(netPendingGold, Decimal(70))

        let sessionData = try await keychain.load(forKey: KeychainKeys.sessionUserId)
        XCTAssertNotNil(sessionData)

        // 2. Normal mode preserves persisted state across re-instantiation
        let normalStore = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await normalStore.bootstrap()
        let reloaded = try await normalStore.read { $0 }
        XCTAssertEqual(reloaded.user?.fullName, "Aarav Sharma")

        // 3. Reset mode wipes state.json and clears Keychain
        let resetStore = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .uitestReset)
        try await resetStore.bootstrap()
        let resetSnapshot = try await resetStore.read { $0 }
        XCTAssertNil(resetSnapshot.user)
        XCTAssertTrue(resetSnapshot.rules.isEmpty)
        XCTAssertTrue(resetSnapshot.transactions.isEmpty)
        let clearedSession = try await keychain.load(forKey: KeychainKeys.sessionUserId)
        XCTAssertNil(clearedSession)
    }

    func testValidationServiceInputsAndDecimalBounds() throws {
        // Full name
        XCTAssertEqual(try ValidationService.validateFullName("  Aarav Sharma  "), "Aarav Sharma")
        XCTAssertThrowsError(try ValidationService.validateFullName("A"))

        // Email
        XCTAssertEqual(try ValidationService.validateEmail("  User@SpareGold.IN "), "user@sparegold.in")
        XCTAssertEqual(
            try ValidationService.validateEmail("first.last+tag@sub.domain-name.co.in"),
            "first.last+tag@sub.domain-name.co.in"
        )
        XCTAssertThrowsError(try ValidationService.validateEmail("invalid-email"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a@b..com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a..b@c.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a@-b.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a@b-.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail(".a@b.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a.@b.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a@.b.com"))
        XCTAssertThrowsError(try ValidationService.validateEmail("a@b.com."))

        // Indian mobile normalization
        XCTAssertEqual(try ValidationService.normalizeAndValidateIndianMobile("+91 98765-43210"), "9876543210")
        XCTAssertEqual(try ValidationService.normalizeAndValidateIndianMobile("919876543210"), "9876543210")
        XCTAssertEqual(try ValidationService.normalizeAndValidateIndianMobile("09876543210"), "9876543210")
        XCTAssertThrowsError(try ValidationService.normalizeAndValidateIndianMobile("5876543210"))
        XCTAssertThrowsError(try ValidationService.normalizeAndValidateIndianMobile("98765"))

        // Password
        try ValidationService.validatePassword("SpareGold1")
        XCTAssertThrowsError(try ValidationService.validatePassword("weak"))
        XCTAssertThrowsError(try ValidationService.validatePassword("alllowercase1"))
        XCTAssertThrowsError(try ValidationService.validatePassword("NoDigitsHere"))
        XCTAssertThrowsError(try ValidationService.validatePassword("        Aa1"))
        XCTAssertThrowsError(try ValidationService.validatePassword(" SpareGold1"))
        XCTAssertThrowsError(try ValidationService.validatePassword("SpareGold1 "))

        // OTP
        XCTAssertEqual(try ValidationService.validateOTP(" 123456 "), "123456")
        XCTAssertThrowsError(try ValidationService.validateOTP("12345"))
        XCTAssertThrowsError(try ValidationService.validateOTP("12ab56"))

        // Decimal bounds
        try ValidationService.validatePercentage(Decimal(100))
        XCTAssertThrowsError(try ValidationService.validatePercentage(Decimal(0)))
        XCTAssertThrowsError(try ValidationService.validatePercentage(Decimal(101)))
        XCTAssertThrowsError(try ValidationService.validatePercentage(Decimal.nan))

        try ValidationService.validateFixedAllocation(Decimal(25))
        XCTAssertThrowsError(try ValidationService.validateFixedAllocation(Decimal(0)))
        XCTAssertThrowsError(try ValidationService.validateFixedAllocation(Decimal(100_001)))

        let validPrefs = FinancialPreferences(
            monthlyInvestmentBudget: Decimal(5000),
            minimumCashBuffer: Decimal(0),
            dailyAllocationLimit: Decimal(500)
        )
        try ValidationService.validateFinancialPreferences(validPrefs)

        var invalidPrefs = validPrefs
        invalidPrefs.dailyAllocationLimit = Decimal(6000)
        XCTAssertThrowsError(try ValidationService.validateFinancialPreferences(invalidPrefs))

        var nanPrefs = validPrefs
        nanPrefs.monthlyInvestmentBudget = Decimal.nan
        XCTAssertThrowsError(try ValidationService.validateFinancialPreferences(nanPrefs))

        let invalidCapRule = AllocationRule(
            userId: UUID(),
            name: "Bad Caps",
            category: .groceries,
            ruleType: .fixed,
            fixedAmount: Decimal(20),
            dailyCap: Decimal(500),
            monthlyCap: Decimal(400)
        )
        XCTAssertThrowsError(try ValidationService.validateRule(invalidCapRule))
    }

    func testInMemoryKeychainServiceCRUD() async throws {
        let keychain = InMemoryKeychainService()
        let key = "test.secret"

        let initial = try await keychain.load(forKey: key)
        XCTAssertNil(initial)

        try await keychain.save(data: Data("first".utf8), forKey: key)
        let loadedFirst = try await keychain.load(forKey: key)
        XCTAssertEqual(loadedFirst, Data("first".utf8))

        try await keychain.save(data: Data("second".utf8), forKey: key)
        let loadedSecond = try await keychain.load(forKey: key)
        XCTAssertEqual(loadedSecond, Data("second".utf8))

        try await keychain.delete(forKey: key)
        let afterDelete = try await keychain.load(forKey: key)
        XCTAssertNil(afterDelete)

        try await keychain.save(data: Data("a".utf8), forKey: "k1")
        try await keychain.save(data: Data("b".utf8), forKey: "k2")
        try await keychain.clearAll()
        let k1AfterClear = try await keychain.load(forKey: "k1")
        let k2AfterClear = try await keychain.load(forKey: "k2")
        XCTAssertNil(k1AfterClear)
        XCTAssertNil(k2AfterClear)
    }

    func testSystemKeychainServiceCRUDWithTestHost() async throws {
        let serviceName = "com.sparegold.tests.\(UUID().uuidString)"
        let keychain = KeychainService(service: serviceName)
        let key = "test.account"

        do {
            try await keychain.clearAll()
            let emptyLoad = try await keychain.load(forKey: key)
            XCTAssertNil(emptyLoad)

            try await keychain.save(data: Data("token-v1".utf8), forKey: key)
            let v1 = try await keychain.load(forKey: key)
            XCTAssertEqual(v1, Data("token-v1".utf8))

            try await keychain.save(data: Data("token-v2".utf8), forKey: key)
            let v2 = try await keychain.load(forKey: key)
            XCTAssertEqual(v2, Data("token-v2".utf8))

            try await keychain.delete(forKey: key)
            let deleted = try await keychain.load(forKey: key)
            XCTAssertNil(deleted)

            try await keychain.save(data: Data("extra".utf8), forKey: "other")
            try await keychain.clearAll()
            let cleared = try await keychain.load(forKey: "other")
            XCTAssertNil(cleared)
        } catch {
            try? await keychain.clearAll()
            throw error
        }
    }

    func testRepositoriesAuthLifecycleRuleVersioningAndOrderIdempotency() async throws {
        let storeURL = tempDirectory.appendingPathComponent("repos.json")
        let keychain = InMemoryKeychainService()
        let store = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store.bootstrap()

        let authRepo = LocalAuthRepository(store: store, keychain: keychain)
        let prefsRepo = LocalUserPreferencesRepository(store: store)
        let ruleRepo = LocalRuleRepository(store: store)
        let ledgerRepo = LocalLedgerRepository(store: store)
        let orderRepo = LocalOrderRepository(store: store)
        let marketData = GoldBeESMockMarketDataProvider()

        // 1. Auth lifecycle
        let registered = try await authRepo.register(
            fullName: "Rohan Mehta",
            email: "rohan@sparegold.in",
            mobileNumber: "+91 9876543211",
            password: "Password@1",
            acceptedTerms: true
        )
        XCTAssertFalse(registered.isOTPVerified)

        let verified = try await authRepo.verifyOTP(code: "123456")
        XCTAssertTrue(verified.isOTPVerified)

        let activeSession = try await authRepo.currentSessionUserId()
        XCTAssertEqual(activeSession, registered.id)

        try await authRepo.logout()
        let loggedOutSession = try await authRepo.currentSessionUserId()
        XCTAssertNil(loggedOutSession)

        do {
            _ = try await authRepo.login(emailOrMobile: "rohan@sparegold.in", password: "WrongPassword1")
            XCTFail("Expected wrong password to fail")
        } catch let error as AuthRepositoryError {
            XCTAssertEqual(error, .invalidCredentials)
        }

        let loggedIn = try await authRepo.login(emailOrMobile: "9876543211", password: "Password@1")
        XCTAssertEqual(loggedIn.id, registered.id)

        // 2. Rule versioning
        var rule = AllocationRule(
            userId: registered.id,
            name: "Dining 5%",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(5)
        )
        rule = try await ruleRepo.saveRule(rule)
        XCTAssertEqual(rule.version, 1)

        rule.percentageValue = Decimal(10)
        rule = try await ruleRepo.saveRule(rule)
        XCTAssertEqual(rule.version, 2)

        rule = try await ruleRepo.setRuleStatus(id: rule.id, status: .paused)
        XCTAssertEqual(rule.status, .paused)
        XCTAssertEqual(rule.version, 2)

        try await ruleRepo.deleteRule(id: rule.id)
        let rulesAfterDelete = try await ruleRepo.fetchRules()
        XCTAssertTrue(rulesAfterDelete.isEmpty)

        // 3. Order idempotency
        let order = InvestmentOrder(
            userId: registered.id,
            idempotencyKey: "IDEMPOTENT-KEY-1",
            requestedUnits: Decimal(1),
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(70),
            reservedPendingAmount: Decimal(70)
        )
        let createdOrder = try await orderRepo.createOrGetByIdempotencyKey(order)
        let duplicateAttempt = InvestmentOrder(
            userId: registered.id,
            idempotencyKey: "IDEMPOTENT-KEY-1",
            requestedUnits: Decimal(9),
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(618),
            reservedPendingAmount: Decimal(618)
        )
        let returnedOrder = try await orderRepo.createOrGetByIdempotencyKey(duplicateAttempt)
        XCTAssertEqual(returnedOrder.id, createdOrder.id)
        let allOrders = try await orderRepo.fetchOrders()
        XCTAssertEqual(allOrders.count, 1)

        // 4. Ledger sequential numbering & duplicate reference detection
        let txId = UUID()
        let e1 = AllocationEntry(
            userId: registered.id,
            transactionId: txId,
            transactionReference: "REF-SEQ-1",
            entryType: .allocation,
            amount: Decimal(20),
            outcome: .allocated,
            formulaDescription: "Entry 1"
        )
        let e2 = AllocationEntry(
            userId: registered.id,
            transactionId: UUID(),
            transactionReference: "REF-SEQ-2",
            entryType: .allocation,
            amount: Decimal(30),
            outcome: .allocated,
            formulaDescription: "Entry 2"
        )
        let appended = try await ledgerRepo.appendEntries([e1, e2])
        XCTAssertEqual(appended.map(\.sequenceNumber), [1, 2])
        let hasRef1 = try await ledgerRepo.hasProcessedReference("REF-SEQ-1")
        let hasMissingRef = try await ledgerRepo.hasProcessedReference("REF-NONE")
        XCTAssertTrue(hasRef1)
        XCTAssertFalse(hasMissingRef)

        // 5. Market data provider & preferences risk ack
        let quote = try await marketData.currentGoldBeesQuote()
        XCTAssertEqual(quote?.oneUnitThreshold, Decimal(70))
        await marketData.setSimulatedUnavailable(true)
        let unavailableQuote = try await marketData.currentGoldBeesQuote()
        XCTAssertNil(unavailableQuote)

        let ackedUser = try await prefsRepo.acknowledgeRisk()
        XCTAssertTrue(ackedUser.riskAcknowledged)

        // 6. Account deletion wipes snapshot and keychain
        try await authRepo.deleteAccount()
        let userAfterDelete = try await prefsRepo.getUser()
        let sessionAfterDelete = try await authRepo.currentSessionUserId()
        XCTAssertNil(userAfterDelete)
        XCTAssertNil(sessionAfterDelete)
    }

    func testSeededSnapshotPendingGoldAndSequenceInvariant() {
        let snapshot = SimulatedTransactionSeeder.makeSeededSnapshot()
        let totalLedger = snapshot.ledgerEntries.reduce(Decimal(0)) { $0 + $1.amount }
        let totalReserved = snapshot.orders.reduce(Decimal(0)) { $0 + $1.reservedPendingAmount }
        let netUnreservedPendingGold = totalLedger - totalReserved

        XCTAssertEqual(totalLedger, Decimal(string: "491.50")!)
        XCTAssertEqual(totalReserved, Decimal(string: "326.50")!)
        XCTAssertEqual(netUnreservedPendingGold, Decimal(165))
        XCTAssertGreaterThan(netUnreservedPendingGold, Decimal(70))

        let sequences = snapshot.ledgerEntries.map(\.sequenceNumber)
        XCTAssertEqual(sequences, Array(1...Int64(snapshot.ledgerEntries.count)))
        XCTAssertGreaterThanOrEqual(snapshot.nextLedgerSequence, (sequences.max() ?? 0) + 1)
    }

    func testConcurrentLocalAuthRegisterAllowsExactlyOneSuccess() async throws {
        let storeURL = tempDirectory.appendingPathComponent("concurrent_auth.json")
        let keychain = InMemoryKeychainService()
        let store = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store.bootstrap()
        let authRepo = LocalAuthRepository(store: store, keychain: keychain)

        var successCount = 0
        var alreadyExistsCount = 0

        try await withThrowingTaskGroup(of: Bool.self) { group in
            for idx in 0..<10 {
                group.addTask {
                    do {
                        _ = try await authRepo.register(
                            fullName: "Concurrent User \(idx)",
                            email: "user\(idx)@sparegold.in",
                            mobileNumber: String(format: "98765432%02d", idx),
                            password: "Password@1",
                            acceptedTerms: true
                        )
                        return true
                    } catch let error as AuthRepositoryError where error == .accountAlreadyExists {
                        return false
                    }
                }
            }

            for try await succeeded in group {
                if succeeded {
                    successCount += 1
                } else {
                    alreadyExistsCount += 1
                }
            }
        }

        XCTAssertEqual(successCount, 1)
        XCTAssertEqual(alreadyExistsCount, 9)

        let storedUser = try await store.read { $0.user }
        let sessionUserId = try await authRepo.currentSessionUserId()
        XCTAssertNotNil(storedUser)
        XCTAssertEqual(sessionUserId, storedUser?.id)
    }

    func testDeleteSimulatedDataCleansDanglingReferencesAndPreservesConnectedData() async throws {
        let storeURL = tempDirectory.appendingPathComponent("delete_simulated.json")
        let keychain = InMemoryKeychainService()
        let store = LocalStore(storeURL: storeURL, keychain: keychain, launchMode: .normal)
        try await store.bootstrap()

        let userId = UUID()
        let user = User(
            id: userId,
            fullName: "Neha Kapoor",
            email: "neha@sparegold.in",
            mobileNumber: "9876500001"
        )
        let rule = AllocationRule(
            userId: userId,
            name: "Dining 10%",
            category: .foodAndDining,
            ruleType: .percentage,
            percentageValue: Decimal(10)
        )

        let simTx = Transaction(
            userId: userId,
            externalReference: "SIM-TX-1",
            merchantName: "Sim Cafe",
            amount: Decimal(500),
            category: .foodAndDining,
            source: .simulated
        )
        let connRefundTx = Transaction(
            userId: userId,
            externalReference: "CONN-REFUND-1",
            merchantName: "Connected Refund",
            amount: Decimal(500),
            category: .foodAndDining,
            status: .refunded,
            relatedTransactionReference: "SIM-TX-1",
            source: .connected
        )
        let connReservedTx = Transaction(
            userId: userId,
            externalReference: "CONN-TX-2",
            merchantName: "Connected Grocer",
            amount: Decimal(700),
            category: .groceries,
            source: .connected
        )
        let connCleanTx = Transaction(
            userId: userId,
            externalReference: "CONN-TX-3",
            merchantName: "Connected Pharmacy",
            amount: Decimal(400),
            category: .other,
            source: .connected
        )

        let simOrder = InvestmentOrder(
            userId: userId,
            idempotencyKey: "SIM-ORD-1",
            requestedUnits: Decimal(1),
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(70),
            reservedPendingAmount: Decimal(70),
            status: .filled,
            isSimulated: true
        )
        let connOrder = InvestmentOrder(
            userId: userId,
            idempotencyKey: "CONN-ORD-1",
            requestedUnits: Decimal(1),
            pricePerUnit: Decimal(string: "68.50")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(70),
            reservedPendingAmount: Decimal(70),
            status: .filled,
            isSimulated: false
        )

        let simEntry = AllocationEntry(
            sequenceNumber: 1,
            userId: userId,
            transactionId: simTx.id,
            transactionReference: simTx.externalReference,
            ruleId: rule.id,
            ruleVersion: 1,
            entryType: .allocation,
            amount: Decimal(50),
            outcome: .allocated,
            formulaDescription: "10% of 500"
        )
        let connReversalLinkingSim = AllocationEntry(
            sequenceNumber: 2,
            userId: userId,
            transactionId: connRefundTx.id,
            transactionReference: connRefundTx.externalReference,
            ruleId: rule.id,
            ruleVersion: 1,
            entryType: .compensatingReversal,
            amount: Decimal(-50),
            outcome: .compensatingReversal,
            formulaDescription: "Reversal linked to simEntry",
            linkedEntryId: simEntry.id
        )
        let connReservedForSimOrder = AllocationEntry(
            sequenceNumber: 3,
            userId: userId,
            transactionId: connReservedTx.id,
            transactionReference: connReservedTx.externalReference,
            ruleId: rule.id,
            ruleVersion: 1,
            entryType: .allocation,
            amount: Decimal(70),
            outcome: .allocated,
            formulaDescription: "Reserved by simulated order",
            reservedOrderId: simOrder.id
        )
        let connCleanEntry = AllocationEntry(
            sequenceNumber: 4,
            userId: userId,
            transactionId: connCleanTx.id,
            transactionReference: connCleanTx.externalReference,
            ruleId: rule.id,
            ruleVersion: 1,
            entryType: .allocation,
            amount: Decimal(40),
            outcome: .allocated,
            formulaDescription: "Unlinked connected allocation",
            reservedOrderId: connOrder.id
        )

        let simHolding = Holding(
            userId: userId,
            totalUnits: Decimal(1),
            averagePurchasePrice: Decimal(string: "68.50")!,
            totalInvestedCost: Decimal(70),
            currentMarketPrice: Decimal(string: "68.50")!,
            isSimulated: true
        )

        let notifSimTx = AppNotification(
            userId: userId,
            eventType: .newAllocation,
            title: "Sim Tx",
            message: "Sim tx notification",
            relatedEntityId: simTx.id
        )
        let notifSimEntry = AppNotification(
            userId: userId,
            eventType: .refundDetected,
            title: "Dangling Reversal",
            message: "Linked reversal removed",
            relatedEntityId: connReversalLinkingSim.id
        )
        let notifSimOrder = AppNotification(
            userId: userId,
            eventType: .orderCompleted,
            title: "Sim Order",
            message: "Sim order removed",
            relatedEntityId: simOrder.id
        )
        let notifConn = AppNotification(
            userId: userId,
            eventType: .newAllocation,
            title: "Connected Entry",
            message: "Should stay",
            relatedEntityId: connCleanEntry.id
        )
        let notifGeneral = AppNotification(
            userId: userId,
            eventType: .rulePaused,
            title: "General",
            message: "Should stay",
            relatedEntityId: nil
        )

        try await store.mutate { snapshot in
            snapshot.user = user
            snapshot.rules = [rule]
            snapshot.transactions = [simTx, connRefundTx, connReservedTx, connCleanTx]
            snapshot.ledgerEntries = [simEntry, connReversalLinkingSim, connReservedForSimOrder, connCleanEntry]
            snapshot.nextLedgerSequence = 5
            snapshot.orders = [simOrder, connOrder]
            snapshot.holding = simHolding
            snapshot.notifications = [notifSimTx, notifSimEntry, notifSimOrder, notifConn, notifGeneral]
            snapshot.simulatedFundingBalance = Decimal(18000)
        }

        let prefsRepo = LocalUserPreferencesRepository(store: store)
        try await prefsRepo.deleteSimulatedData()

        let after = try await store.read { $0 }
        XCTAssertEqual(after.user?.id, userId)
        XCTAssertEqual(after.rules, [rule])
        XCTAssertNil(after.holding)
        XCTAssertEqual(after.simulatedFundingBalance, Decimal(10000))

        XCTAssertEqual(Set(after.transactions.map(\.id)), Set([connRefundTx.id, connReservedTx.id, connCleanTx.id]))
        XCTAssertEqual(after.orders.map(\.id), [connOrder.id])

        let remainingEntryIds = Set(after.ledgerEntries.map(\.id))
        XCTAssertEqual(remainingEntryIds, Set([connReservedForSimOrder.id, connCleanEntry.id]))

        let survivingReservedEntry = after.ledgerEntries.first { $0.id == connReservedForSimOrder.id }
        XCTAssertNil(survivingReservedEntry?.reservedOrderId)

        let survivingCleanEntry = after.ledgerEntries.first { $0.id == connCleanEntry.id }
        XCTAssertEqual(survivingCleanEntry?.reservedOrderId, connOrder.id)

        XCTAssertEqual(Set(after.notifications.map(\.id)), Set([notifConn.id, notifGeneral.id]))
    }
}
