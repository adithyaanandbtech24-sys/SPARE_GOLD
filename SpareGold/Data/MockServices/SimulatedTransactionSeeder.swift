import Foundation

public enum SimulatedTransactionSeeder: Sendable {
    public static let seededPassword: String = "SpareGold@123"

    public static func makeSeededSnapshot(now: Date = Date()) -> AppDatabaseSnapshot {
        let calendar = Calendar(identifier: .gregorian)
        let userId = UUID(uuidString: "A1000000-0000-0000-0000-000000000001")!

        let preferences = FinancialPreferences(
            monthlyInvestmentBudget: Decimal(5000),
            minimumCashBuffer: Decimal(2000),
            dailyAllocationLimit: Decimal(500),
            preferredAllocationFrequency: .perTransaction,
            investmentGoal: "Long-Term Gold Reserve"
        )

        let createdDate = calendar.date(byAdding: .day, value: -21, to: now) ?? now
        let user = User(
            id: userId,
            fullName: "Aarav Sharma",
            email: "aarav.sharma@sparegold.in",
            mobileNumber: "9876543210",
            preferences: preferences,
            isOTPVerified: true,
            acceptedTermsAndPrivacy: true,
            acceptedTermsAt: createdDate,
            riskAcknowledged: true,
            riskAcknowledgedAt: createdDate,
            dataSourceConnected: true,
            dataSourceConsentGranted: true,
            globalRulesPaused: false,
            createdAt: createdDate,
            updatedAt: now
        )

        let foodRuleId = UUID(uuidString: "B1000000-0000-0000-0000-000000000001")!
        let groceriesRuleId = UUID(uuidString: "B1000000-0000-0000-0000-000000000002")!
        let shoppingRuleId = UUID(uuidString: "B1000000-0000-0000-0000-000000000003")!

        let rules: [AllocationRule] = [
            AllocationRule(
                id: foodRuleId,
                userId: userId,
                name: "Dining 10% Gold",
                category: .foodAndDining,
                ruleType: .percentage,
                percentageValue: Decimal(10),
                dailyCap: Decimal(200),
                monthlyCap: Decimal(1500),
                excludedCategories: [],
                status: .active,
                version: 1,
                createdAt: createdDate,
                updatedAt: createdDate
            ),
            AllocationRule(
                id: groceriesRuleId,
                userId: userId,
                name: "Groceries ₹50 Round-Up",
                category: .groceries,
                ruleType: .roundUp,
                roundUpMultiple: .fifty,
                dailyCap: Decimal(150),
                monthlyCap: Decimal(1000),
                excludedCategories: [],
                status: .active,
                version: 1,
                createdAt: calendar.date(byAdding: .day, value: -18, to: now) ?? createdDate,
                updatedAt: createdDate
            ),
            AllocationRule(
                id: shoppingRuleId,
                userId: userId,
                name: "Shopping ₹25 Fixed",
                category: .shopping,
                ruleType: .fixed,
                fixedAmount: Decimal(25),
                dailyCap: Decimal(150),
                monthlyCap: Decimal(1000),
                excludedCategories: [],
                status: .paused,
                version: 1,
                createdAt: calendar.date(byAdding: .day, value: -15, to: now) ?? createdDate,
                updatedAt: createdDate
            )
        ]

        let tx1Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000001")!
        let tx2Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000002")!
        let tx3Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000003")!
        let tx4Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000004")!
        let tx5Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000005")!
        let tx6Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000006")!
        let tx7Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000007")!
        let tx8Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000008")!
        let txHist1Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000009")!
        let txHist2Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000010")!
        let txHist3Id = UUID(uuidString: "C1000000-0000-0000-0000-000000000011")!

        let d15 = calendar.date(byAdding: .day, value: -15, to: now) ?? createdDate
        let d13 = calendar.date(byAdding: .day, value: -13, to: now) ?? createdDate
        let d11 = calendar.date(byAdding: .day, value: -11, to: now) ?? createdDate
        let d6 = calendar.date(byAdding: .day, value: -6, to: now) ?? now
        let d5 = calendar.date(byAdding: .day, value: -5, to: now) ?? now
        let d4 = calendar.date(byAdding: .day, value: -4, to: now) ?? now
        let d3 = calendar.date(byAdding: .day, value: -3, to: now) ?? now
        let d2 = calendar.date(byAdding: .day, value: -2, to: now) ?? now
        let d1 = calendar.date(byAdding: .day, value: -1, to: now) ?? now

        let orderDate = calendar.date(byAdding: .day, value: -10, to: now) ?? createdDate
        let orderId = UUID(uuidString: "E1000000-0000-0000-0000-000000000001")!

        let transactions: [Transaction] = [
            Transaction(
                id: txHist1Id,
                userId: userId,
                externalReference: "UPI-SEED-0901",
                merchantName: "Mainland China",
                amount: Decimal(1500),
                timestamp: d15,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(22665),
                createdAt: d15,
                updatedAt: d15
            ),
            Transaction(
                id: txHist2Id,
                userId: userId,
                externalReference: "UPI-SEED-0902",
                merchantName: "Barbeque Nation",
                amount: Decimal(1265),
                timestamp: d13,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(21400),
                createdAt: d13,
                updatedAt: d13
            ),
            Transaction(
                id: txHist3Id,
                userId: userId,
                externalReference: "UPI-SEED-0903",
                merchantName: "Cafe Madras",
                amount: Decimal(500),
                timestamp: d11,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(20900),
                createdAt: d11,
                updatedAt: d11
            ),
            Transaction(
                id: tx1Id,
                userId: userId,
                externalReference: "UPI-SEED-1001",
                merchantName: "Swiggy",
                amount: Decimal(450),
                timestamp: d6,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(18400),
                createdAt: d6,
                updatedAt: d6
            ),
            Transaction(
                id: tx2Id,
                userId: userId,
                externalReference: "UPI-SEED-1002",
                merchantName: "Zomato",
                amount: Decimal(650),
                timestamp: d5,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(17750),
                createdAt: d5,
                updatedAt: d5
            ),
            Transaction(
                id: tx3Id,
                userId: userId,
                externalReference: "UPI-SEED-1003",
                merchantName: "BigBasket",
                amount: Decimal(1275),
                timestamp: d4,
                category: .groceries,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(16475),
                createdAt: d4,
                updatedAt: d4
            ),
            Transaction(
                id: tx4Id,
                userId: userId,
                externalReference: "UPI-SEED-1004",
                merchantName: "Uber India",
                amount: Decimal(320),
                timestamp: d3,
                category: .transport,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(16155),
                createdAt: d3,
                updatedAt: d3
            ),
            Transaction(
                id: tx5Id,
                userId: userId,
                externalReference: "UPI-SEED-1005",
                merchantName: "Amazon Retail",
                amount: Decimal(1499),
                timestamp: d2,
                category: .shopping,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(14656),
                createdAt: d2,
                updatedAt: d2
            ),
            Transaction(
                id: tx6Id,
                userId: userId,
                externalReference: "UPI-SEED-1006",
                merchantName: "Swiggy Refund",
                amount: Decimal(450),
                timestamp: d2,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .refunded,
                relatedTransactionReference: "UPI-SEED-1001",
                source: .simulated,
                availableBalanceSnapshot: Decimal(15106),
                createdAt: d2,
                updatedAt: d2
            ),
            Transaction(
                id: tx7Id,
                userId: userId,
                externalReference: "UPI-SEED-1007",
                merchantName: "Metro Mart",
                amount: Decimal(240),
                timestamp: d1,
                category: .other,
                categoryConfidence: .low,
                needsCategoryConfirmation: true,
                userConfirmedCategory: false,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(15000),
                createdAt: d1,
                updatedAt: d1
            ),
            Transaction(
                id: tx8Id,
                userId: userId,
                externalReference: "UPI-SEED-1008",
                merchantName: "Blue Tokai Coffee",
                amount: Decimal(750),
                timestamp: d1,
                category: .foodAndDining,
                categoryConfidence: .high,
                needsCategoryConfirmation: false,
                userConfirmedCategory: true,
                status: .settled,
                source: .simulated,
                availableBalanceSnapshot: Decimal(15000),
                createdAt: d1,
                updatedAt: d1
            )
        ]

        let entryHist1Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000008")!
        let entryHist2Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000009")!
        let entryHist3Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000010")!
        let entry1Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000001")!
        let entry2Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000002")!
        let entry3Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000003")!
        let entry4Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000004")!
        let entry5Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000005")!
        let entry6Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000006")!
        let entry7Id = UUID(uuidString: "D1000000-0000-0000-0000-000000000007")!

        // Total ledger net = (150 + 126.50 + 50) + (45 + 65 + 25 - 45 + 75) = ₹491.50
        // Reserved by filledOrder (SEED-ORDER-0001) = ₹326.50
        // Net unreserved Pending Gold = 491.50 - 326.50 = ₹165.00 (> ₹70.00 1-unit threshold)
        let ledgerEntries: [AllocationEntry] = [
            AllocationEntry(
                id: entryHist1Id,
                sequenceNumber: 1,
                userId: userId,
                transactionId: txHist1Id,
                transactionReference: "UPI-SEED-0901",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(150),
                timestamp: d15,
                outcome: .allocated,
                formulaDescription: "10% of ₹1,500 = ₹150",
                reservedOrderId: orderId
            ),
            AllocationEntry(
                id: entryHist2Id,
                sequenceNumber: 2,
                userId: userId,
                transactionId: txHist2Id,
                transactionReference: "UPI-SEED-0902",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(string: "126.50")!,
                timestamp: d13,
                outcome: .allocated,
                formulaDescription: "10% of ₹1,265 = ₹126.50",
                reservedOrderId: orderId
            ),
            AllocationEntry(
                id: entryHist3Id,
                sequenceNumber: 3,
                userId: userId,
                transactionId: txHist3Id,
                transactionReference: "UPI-SEED-0903",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(50),
                timestamp: d11,
                outcome: .allocated,
                formulaDescription: "10% of ₹500 = ₹50",
                reservedOrderId: orderId
            ),
            AllocationEntry(
                id: entry1Id,
                sequenceNumber: 4,
                userId: userId,
                transactionId: tx1Id,
                transactionReference: "UPI-SEED-1001",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(45),
                timestamp: d6,
                outcome: .allocated,
                formulaDescription: "10% of ₹450 = ₹45"
            ),
            AllocationEntry(
                id: entry2Id,
                sequenceNumber: 5,
                userId: userId,
                transactionId: tx2Id,
                transactionReference: "UPI-SEED-1002",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(65),
                timestamp: d5,
                outcome: .allocated,
                formulaDescription: "10% of ₹650 = ₹65"
            ),
            AllocationEntry(
                id: entry3Id,
                sequenceNumber: 6,
                userId: userId,
                transactionId: tx3Id,
                transactionReference: "UPI-SEED-1003",
                ruleId: groceriesRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(25),
                timestamp: d4,
                outcome: .allocated,
                formulaDescription: "Round-up ₹1,275 to next ₹50 = ₹25"
            ),
            AllocationEntry(
                id: entry4Id,
                sequenceNumber: 7,
                userId: userId,
                transactionId: tx5Id,
                transactionReference: "UPI-SEED-1005",
                ruleId: shoppingRuleId,
                ruleVersion: 1,
                entryType: .evaluationBlocked,
                amount: Decimal(0),
                timestamp: d2,
                outcome: .blockedRulePaused,
                formulaDescription: "Shopping rule is paused"
            ),
            AllocationEntry(
                id: entry5Id,
                sequenceNumber: 8,
                userId: userId,
                transactionId: tx6Id,
                transactionReference: "UPI-SEED-1006",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .compensatingReversal,
                amount: Decimal(-45),
                timestamp: d2,
                outcome: .compensatingReversal,
                formulaDescription: "Compensating reversal for refunded UPI-SEED-1001 (-₹45)",
                linkedEntryId: entry1Id
            ),
            AllocationEntry(
                id: entry6Id,
                sequenceNumber: 9,
                userId: userId,
                transactionId: tx7Id,
                transactionReference: "UPI-SEED-1007",
                ruleId: nil,
                ruleVersion: nil,
                entryType: .evaluationBlocked,
                amount: Decimal(0),
                timestamp: d1,
                outcome: .blockedAwaitingCategoryConfirmation,
                formulaDescription: "Low category confidence; awaiting user confirmation"
            ),
            AllocationEntry(
                id: entry7Id,
                sequenceNumber: 10,
                userId: userId,
                transactionId: tx8Id,
                transactionReference: "UPI-SEED-1008",
                ruleId: foodRuleId,
                ruleVersion: 1,
                entryType: .allocation,
                amount: Decimal(75),
                timestamp: d1,
                outcome: .allocated,
                formulaDescription: "10% of ₹750 = ₹75"
            )
        ]

        let filledOrder = InvestmentOrder(
            id: orderId,
            userId: userId,
            idempotencyKey: "SEED-ORDER-0001",
            symbol: "GOLDBEES",
            requestedUnits: Decimal(5),
            filledUnits: Decimal(5),
            pricePerUnit: Decimal(string: "65.00")!,
            estimatedCharges: Decimal(string: "1.50")!,
            totalOrderAmount: Decimal(string: "326.50")!,
            filledAmount: Decimal(string: "326.50")!,
            reservedPendingAmount: Decimal(string: "326.50")!,
            status: .filled,
            statusHistory: [
                OrderStatusEvent(status: .created, timestamp: orderDate, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                OrderStatusEvent(status: .submitted, timestamp: orderDate, note: "Mock order submitted", filledUnitsAtEvent: Decimal(0)),
                OrderStatusEvent(status: .acknowledged, timestamp: orderDate, note: "Mock order acknowledged", filledUnitsAtEvent: Decimal(0)),
                OrderStatusEvent(status: .filled, timestamp: orderDate, note: "Simulated fill complete", filledUnitsAtEvent: Decimal(5))
            ],
            rejectionReason: nil,
            isSimulated: true,
            createdAt: orderDate,
            updatedAt: orderDate
        )

        let historicalOrders: [InvestmentOrder] = [
            filledOrder,
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000002")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0002",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "67.00")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "68.50")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .rejected,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d15, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .submitted, timestamp: d15, note: "Mock order submitted", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .rejected, timestamp: d15, note: "Simulated broker risk check declined", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: "Simulated broker risk check declined",
                isSimulated: true,
                createdAt: d15,
                updatedAt: d15
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000003")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0003",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "66.50")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "68.00")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .cancelled,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d13, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .cancelled, timestamp: d13, note: "Cancelled by user before submission", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d13,
                updatedAt: d13
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000004")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0004",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "66.00")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "67.50")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .reversed,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d11, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .submitted, timestamp: d11, note: "Mock order submitted", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .filled, timestamp: d11, note: "Mock order filled", filledUnitsAtEvent: Decimal(1)),
                    OrderStatusEvent(status: .reversed, timestamp: d11, note: "Simulated settlement reversal", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d11,
                updatedAt: d11
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000005")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0005",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(2),
                filledUnits: Decimal(1),
                pricePerUnit: Decimal(string: "68.00")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "137.50")!,
                filledAmount: Decimal(string: "68.75")!,
                reservedPendingAmount: Decimal(0),
                status: .partiallyFilled,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d6, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .submitted, timestamp: d6, note: "Mock order submitted", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .acknowledged, timestamp: d6, note: "Mock order acknowledged", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .partiallyFilled, timestamp: d6, note: "Partially filled 1 of 2 units", filledUnitsAtEvent: Decimal(1))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d6,
                updatedAt: d6
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000006")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0006",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "68.50")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "70.00")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .acknowledged,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d4, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .submitted, timestamp: d4, note: "Mock order submitted", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .acknowledged, timestamp: d4, note: "Acknowledged by mock exchange", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d4,
                updatedAt: d4
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000007")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0007",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "68.50")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "70.00")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .submitted,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d3, note: "Mock order created", filledUnitsAtEvent: Decimal(0)),
                    OrderStatusEvent(status: .submitted, timestamp: d3, note: "Submitted to mock order queue", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d3,
                updatedAt: d3
            ),
            InvestmentOrder(
                id: UUID(uuidString: "E1000000-0000-0000-0000-000000000008")!,
                userId: userId,
                idempotencyKey: "SEED-ORDER-0008",
                symbol: "GOLDBEES",
                requestedUnits: Decimal(1),
                filledUnits: Decimal(0),
                pricePerUnit: Decimal(string: "68.50")!,
                estimatedCharges: Decimal(string: "1.50")!,
                totalOrderAmount: Decimal(string: "70.00")!,
                filledAmount: Decimal(0),
                reservedPendingAmount: Decimal(0),
                status: .created,
                statusHistory: [
                    OrderStatusEvent(status: .created, timestamp: d2, note: "Draft mock order created", filledUnitsAtEvent: Decimal(0))
                ],
                rejectionReason: nil,
                isSimulated: true,
                createdAt: d2,
                updatedAt: d2
            )
        ]

        let holding = Holding(
            id: UUID(uuidString: "F1000000-0000-0000-0000-000000000001")!,
            userId: userId,
            symbol: "GOLDBEES",
            name: "Nippon India ETF Gold BeES",
            totalUnits: Decimal(5),
            averagePurchasePrice: Decimal(string: "65.00")!,
            totalInvestedCost: Decimal(string: "326.50")!,
            currentMarketPrice: Decimal(string: "68.50")!,
            lastUpdatedAt: now,
            isSimulated: true
        )

        let notifications: [AppNotification] = [
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000001")!,
                userId: userId,
                eventType: .investmentThresholdReached,
                title: "Pending Gold Reached 1-Unit Threshold",
                message: "Your simulated Pending Gold balance (₹165) exceeds the ₹70 whole-unit Gold BeES threshold.",
                timestamp: d1,
                isRead: false,
                relatedEntityId: nil
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000002")!,
                userId: userId,
                eventType: .newAllocation,
                title: "New Pending Gold Allocation",
                message: "₹75.00 allocation calculated from Blue Tokai Coffee spending.",
                timestamp: d1,
                isRead: false,
                relatedEntityId: entry7Id
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000003")!,
                userId: userId,
                eventType: .refundDetected,
                title: "Refund Reversal Recorded",
                message: "Swiggy refund reversed ₹45 via a linked compensating ledger entry.",
                timestamp: d2,
                isRead: true,
                relatedEntityId: entry5Id
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000004")!,
                userId: userId,
                eventType: .rulePaused,
                title: "Rule Paused",
                message: "Shopping ₹25 Fixed rule is paused and skipped Amazon Retail.",
                timestamp: d2,
                isRead: true,
                relatedEntityId: shoppingRuleId
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000005")!,
                userId: userId,
                eventType: .dailyLimitReached,
                title: "Daily Limit Notice",
                message: "Your daily limit tracker recorded ₹75 towards your ₹500 cap.",
                timestamp: d3,
                isRead: true,
                relatedEntityId: nil
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000006")!,
                userId: userId,
                eventType: .budgetNearingLimit,
                title: "Monthly Budget Check",
                message: "Monthly budget utilisation is on track under your ₹5,000 limit.",
                timestamp: d4,
                isRead: true,
                relatedEntityId: nil
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000007")!,
                userId: userId,
                eventType: .mockOrderSubmitted,
                title: "Mock GOLDBEES Order Submitted",
                message: "Simulated order for 5 units of GOLDBEES was submitted.",
                timestamp: orderDate,
                isRead: true,
                relatedEntityId: orderId
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000008")!,
                userId: userId,
                eventType: .orderCompleted,
                title: "Mock GOLDBEES Order Completed",
                message: "Simulated order for 5 units of GOLDBEES completed at ₹65.00/unit.",
                timestamp: orderDate,
                isRead: true,
                relatedEntityId: orderId
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000009")!,
                userId: userId,
                eventType: .orderRejected,
                title: "Mock Order Rejected",
                message: "Historical mock order SEED-ORDER-0002 was rejected during simulation.",
                timestamp: d15,
                isRead: true,
                relatedEntityId: nil
            ),
            AppNotification(
                id: UUID(uuidString: "A2000000-0000-0000-0000-000000000010")!,
                userId: userId,
                eventType: .marketDataUnavailable,
                title: "Market Data Feed Notice",
                message: "Simulated market data feed recovered and GOLDBEES pricing is current.",
                timestamp: d13,
                isRead: true,
                relatedEntityId: nil
            )
        ]

        let auditLogs: [AuditLogEntry] = [
            AuditLogEntry(
                id: UUID(uuidString: "A3000000-0000-0000-0000-000000000001")!,
                userId: userId,
                action: .accountRegistered,
                detail: "Seeded simulation account initialized for Aarav Sharma.",
                entityId: userId,
                timestamp: createdDate
            ),
            AuditLogEntry(
                id: UUID(uuidString: "A3000000-0000-0000-0000-000000000002")!,
                userId: userId,
                action: .riskAcknowledged,
                detail: "User acknowledged Gold BeES market risk and simulation disclosures.",
                entityId: userId,
                timestamp: createdDate
            )
        ]

        return AppDatabaseSnapshot(
            schemaVersion: 1,
            user: user,
            rules: rules,
            transactions: transactions,
            ledgerEntries: ledgerEntries,
            nextLedgerSequence: Int64(ledgerEntries.count + 1),
            orders: historicalOrders,
            holding: holding,
            simulatedFundingBalance: Decimal(15000),
            notifications: notifications,
            notificationPreferences: NotificationPreferences(),
            auditLogs: auditLogs,
            lastUpdatedAt: now
        )
    }
}
