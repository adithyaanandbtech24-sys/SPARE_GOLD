import XCTest

final class Tier4_RealWorldScenarioTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testS01_NewIndianSalariedUserFirstWeekJourney() throws {
        XCTContext.runActivity(named: "T4-S01: New Indian Salaried User First-Week Journey") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Priya Nair",
                email: "priya.nair@example.in",
                mobile: "9845123456",
                password: "Priya@2026",
                monthlyBudget: "3000",
                cashBuffer: "2000",
                dailyLimit: "500"
            )

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "5", activate: true)
            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Round", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Third Wave Coffee", amount: "260", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Zepto", amount: "418", category: "Groceries")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Swiggy", amount: "440", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "BigBasket", amount: "525", category: "Groceries")

            let summary = E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending")
            XCTAssertGreaterThanOrEqual(E2EUIFlowHelpers.extractAllINRDecimals(from: E2EUIFlowHelpers.allTextInElement(summary)).count, 3)

            // 5% of 260 (13) + ₹50 round-up of 418 (32) + 5% of 440 (22) + ₹50 round-up of 525 (25) = ₹92
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let accumulated = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            XCTAssertEqual(accumulated, Decimal(92), "First-week spends (13 + 32 + 22 + 25) must accumulate exact ₹92")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let homeCardText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold"))
            let homePending = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homeCardText,
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homeCardText) ?? -1
            XCTAssertEqual(homePending, Decimal(92), "Home Pending Gold card must match ₹92 Pending Gold tab")
        }
    }

    @MainActor
    func testS02_ThresholdCrossedMockInvestmentAndReconciliation() throws {
        XCTContext.runActivity(named: "T4-S02: Threshold Crossed -> Mock GOLDBEES Investment -> Portfolio Reconciliation") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let preOrders = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(preOrders, in: app)
            let ordersBefore = E2EUIFlowHelpers.orderCount(in: preOrders)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let invBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(invBucket)) ?? -1

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment"), in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm"), in: app)
            let doneBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }

            XCTAssertTrue(calcBucket.waitForExistence(timeout: 5))
            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(invBucket)) ?? -1

            XCTAssertLessThan(calcAfter, calcBefore)
            XCTAssertGreaterThan(invAfter, invBefore)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let postOrders = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(postOrders, in: app)
            XCTAssertEqual(E2EUIFlowHelpers.orderCount(in: postOrders), ordersBefore + 1, "Portfolio order count must increment by 1")
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).localizedCaseInsensitiveContains("Filled"))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("order"))
        }
    }

    @MainActor
    func testS03_GuardrailStressWeek() throws {
        XCTContext.runActivity(named: "T4-S03: Guardrail Stress Week (Daily Cap + Budget Exhaustion + Cash Buffer + Duplicate)") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Stress User",
                email: "stress@example.in",
                mobile: "9845999999",
                password: "Stress@2026",
                monthlyBudget: "100",
                cashBuffer: "1000",
                dailyLimit: "60"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "40", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Tx1", amount: "300", category: "Food & Dining", reference: "STRESS-1")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Tx1 Dup", amount: "300", category: "Food & Dining", reference: "STRESS-1")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Tx2", amount: "300", category: "Food & Dining", reference: "STRESS-2")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Tx3", amount: "300", category: "Food & Dining", reference: "STRESS-3")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let total = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(total, Decimal(60), "40 + 0 (dup) + 20 (clamped) + 0 = exact ₹60")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(notifText.contains("limit"), "Daily limit notification must be generated")
        }
    }

    @MainActor
    func testS04_MerchantRefundAndUncertainCategoryCorrection() throws {
        XCTContext.runActivity(named: "T4-S04: Merchant Refund & Uncertain Category Correction") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Refund User",
                email: "refunduser@example.in",
                mobile: "9845102030",
                password: "Refund@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Fixed", value: "40", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Mismatched Grocery", amount: "300", category: "Shopping")

            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let firstCell = E2EUIFlowHelpers.listRowElement(in: list, containing: "Mismatched Grocery", timeout: 3)
            XCTAssertTrue(firstCell.waitForExistence(timeout: 3), "Mismatched Grocery row must exist")
            E2EUIFlowHelpers.tapElement(firstCell, in: app)

            let correctBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnCorrectCategory, labelFallback: "Correct Category", timeout: 3)
            XCTAssertTrue(correctBtn.waitForExistence(timeout: 3), "btn_correct_category must exist")
            E2EUIFlowHelpers.tapElement(correctBtn, in: app)
            let cat = E2EUIFlowHelpers.textElement(app, containing: "Groceries", timeout: 3)
            XCTAssertTrue(cat.waitForExistence(timeout: 3), "Groceries category option must exist")
            E2EUIFlowHelpers.tapElement(cat, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Groceries"))
            E2EUIFlowHelpers.popBack(in: app)

            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Flipkart Purchase", amount: "800", category: "Groceries", reference: "FLIP-800")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let beforeRefund = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertGreaterThan(beforeRefund, Decimal(0), "Eligible ₹800 purchase must increase Pending Gold")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Flipkart Refund", amount: "800", category: "Groceries", reference: "FLIP-800-REV", isRefund: true)
            let activityText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(activityText.contains("Flipkart Purchase"), "Original purchase must remain in Activity history")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterRefund = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertLessThan(afterRefund, beforeRefund, "Refund must strictly reduce Pending Gold")
        }
    }

    @MainActor
    func testS05_RuleLifecycleAndMultiRulePriorityDay() throws {
        XCTContext.runActivity(named: "T4-S05: Rule Lifecycle & Multi-Rule Priority Day") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Multi Rule",
                email: "multirule@example.in",
                mobile: "9845111222",
                password: "Multi@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "5", activate: false)

            let editBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Edit", timeout: 3)
            XCTAssertTrue(editBtn.waitForExistence(timeout: 3), "Edit button must exist on Draft rule")
            E2EUIFlowHelpers.tapElement(editBtn, in: app)
            let valField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Percent"], timeout: 3)
            XCTAssertTrue(valField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("10", into: valField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate"), in: app)

            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Round", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Cafe Priority", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let midBalance = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(midBalance, Decimal(20), "10% of ₹200 must allocate exact ₹20")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let profilePauseAll = E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All")
            XCTAssertTrue(profilePauseAll.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(profilePauseAll, in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Paused Spend", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterPausedBalance = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(afterPausedBalance, Decimal(20), "Paused rules must emit ₹0 allocation")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let profileResumeAll = E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Resume All")
            XCTAssertTrue(profileResumeAll.waitForExistence(timeout: 3), "Resume All toggle button must exist in Profile")
            E2EUIFlowHelpers.tapElement(profileResumeAll, in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Resumed Spend", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterResumedBalance = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(afterResumedBalance, Decimal(40), "Resumed 10% rule on ₹200 must add ₹20 (total ₹40)")
        }
    }

    @MainActor
    func testS06_MultiRestartPersistenceAudit() throws {
        XCTContext.runActivity(named: "T4-S06: Multi-Restart Persistence Audit") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Audit Persist",
                email: "audit@example.in",
                mobile: "9845333444",
                password: "Audit@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "100", activate: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Audit Spend 1", amount: "400", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Audit Spend 2", amount: "400", category: "Food & Dining")

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 6))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let reviewBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(reviewBtn.waitForExistence(timeout: 3) && reviewBtn.isEnabled, "₹200 Pending Gold must exceed GOLDBEES whole-unit threshold and enable Review Investment")
            E2EUIFlowHelpers.tapElement(reviewBtn, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm"), in: app)
            let doneBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }
            XCTAssertTrue(calcBucket.waitForExistence(timeout: 5))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let markRead = E2EUIFlowHelpers.buttonElement(app, labelContains: "Mark", timeout: 2)
            if markRead.waitForExistence(timeout: 1.5) {
                E2EUIFlowHelpers.tapElement(markRead, in: app)
            } else {
                XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 3))
                E2EUIFlowHelpers.tapElement(app.cells.firstMatch, in: app)
            }

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            // 1. User
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Audit"), "User profile must persist after 2nd restart")

            // 2. Rule
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(studioText.contains("Food") && studioText.contains("100"), "Created Fixed ₹100 rule must persist after 2nd restart")

            // 3. Transactions
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            let actText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(actText.contains("Audit Spend 1") && actText.contains("Audit Spend 2"), "Transactions must persist after 2nd restart")

            // 4. Ledger / Pending Gold
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation).waitForExistence(timeout: 3))

            // 5 & 6. Portfolio Filled order & holdings
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let portText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(portText.localizedCaseInsensitiveContains("Filled"), "Filled mock order must persist in Portfolio")
            XCTAssertGreaterThan(E2EUIFlowHelpers.extractUnitsDecimal(from: portText) ?? 0, Decimal(0), "Persisted holdings units must be > 0")

            // 7. Notifications
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("order"), "Order notifications must persist")
        }
    }

    @MainActor
    func testS07_PortfolioTimeframes8StatusesAndMarketOutage() throws {
        XCTContext.runActivity(named: "T4-S07: Portfolio Timeframes, 8 Order Statuses & Market Data Outage") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)

            let picker = E2EUIFlowHelpers.element(app, id: E2EID.pickerTimeframe, labelFallback: "1M")
            XCTAssertTrue(picker.waitForExistence(timeout: 3))
            for tf in E2ECopy.timeframes {
                let seg = picker.buttons[tf]
                let fallback = E2EUIFlowHelpers.buttonElement(app, labelContains: tf, timeout: 1.5)
                let target = seg.waitForExistence(timeout: 1.5) ? seg : fallback
                XCTAssertTrue(target.waitForExistence(timeout: 2), "Timeframe '\(tf)' must exist")
                E2EUIFlowHelpers.tapElement(target, in: app)
            }

            let orders = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(orders, in: app)
            XCTAssertTrue(orders.waitForExistence(timeout: 3))

            var foundStatuses = Set<String>()
            for _ in 0..<6 {
                let visible = E2EUIFlowHelpers.allTextInElement(orders) + " | " + E2EUIFlowHelpers.fullVisibleScreenText(app)
                for status in E2ECopy.orderStatuses where visible.localizedCaseInsensitiveContains(status) {
                    foundStatuses.insert(status)
                }
                if foundStatuses.count == E2ECopy.orderStatuses.count { break }
                app.swipeUp()
            }
            XCTAssertEqual(foundStatuses.count, 8, "Portfolio Order History must expose all 8 statuses; found: \(foundStatuses.sorted())")

            _ = E2EUIFlowHelpers.scrollToElement(orders, in: app)
            let orderRow = E2EUIFlowHelpers.listRowElement(in: orders, timeout: 3)
            XCTAssertTrue(orderRow.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(orderRow, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.fullVisibleScreenText(app).isEmpty)
            let closeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) { closeBtn.tap() } else { E2EUIFlowHelpers.popBack(in: app) }

            E2EUIFlowHelpers.assertNoProhibitedClaims(in: E2EUIFlowHelpers.fullVisibleScreenText(app), context: "Portfolio S07")

            E2EUIFlowHelpers.setMarketDataUnavailable(app, unavailable: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("unavailable"), "Portfolio must indicate market data unavailable")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(notifText.contains("market data") || notifText.contains("unavailable"), "Market data unavailable notification must appear")

            let dismissNotif = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if dismissNotif.waitForExistence(timeout: 1.5) { dismissNotif.tap() } else { E2EUIFlowHelpers.popBack(in: app) }
            E2EUIFlowHelpers.setMarketDataUnavailable(app, unavailable: false)
        }
    }

    @MainActor
    func testS08_PrivacyDataResetLogoutAndAccountDeletionLifecycle() throws {
        XCTContext.runActivity(named: "T4-S08: Privacy, Data Reset, Logout & Account Deletion Lifecycle") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Lifecycle User", email: "lifecycle@example.in", mobile: "9845666777", password: "Life@2026")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let disclosures = E2EUIFlowHelpers.textElement(app, containing: "Disclosure")
            _ = E2EUIFlowHelpers.scrollToElement(disclosures, in: app)
            XCTAssertTrue(disclosures.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(disclosures, in: app)
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: E2EUIFlowHelpers.fullVisibleScreenText(app), context: "Profile Disclosures S08")
            E2EUIFlowHelpers.popBack(in: app)

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDisconnectDataSource, labelFallback: "Disconnect"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Disconnect", "Confirm"])

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnLogout, labelFallback: "Log Out"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Log Out", "Confirm"])

            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "lifecycle@example.in", password: "Life@2026")
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 6))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteAccount, labelFallback: "Delete Account"), in: app)
            E2EUIFlowHelpers.tapRequiredAlertButton(in: app, matchingKeywords: ["Cancel"], timeout: 3)
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabProfile, title: E2ETabs.profile).exists)

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteAccount, labelFallback: "Delete Account"), in: app)
            E2EUIFlowHelpers.tapRequiredAlertButton(in: app, matchingKeywords: ["Delete", "Confirm"], timeout: 3)

            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: 6).waitForExistence(timeout: 6))
            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "lifecycle@example.in", password: "Life@2026")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 2))
            XCTAssertTrue(E2EUIFlowHelpers.hasValidationErrorText(in: app), "Login with deleted account must display error")
        }
    }
}
