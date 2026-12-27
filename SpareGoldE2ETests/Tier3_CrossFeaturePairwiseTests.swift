import XCTest

final class Tier3_CrossFeaturePairwiseTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testPairwise_OnboardingRulesAndAllocations_P01ToP05() throws {
        XCTContext.runActivity(named: "T3-P01 (F02 x F03 x F06): Register + Risk Ack + Preferences -> Create first rule via Home Quick Action") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Pairwise P01",
                email: "p01@example.in",
                mobile: "9820011111",
                password: "Pairwise@1"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "5", activate: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let homeText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(homeText.contains("Food") && homeText.contains("5%"), "Home must display active Food 5% rule")
        }

        XCTContext.runActivity(named: "T3-P02 (F06 x F07 x F08): Active Percentage + Round-Up rules -> Simulate tx -> Verify allocation & detail formula") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Pairwise P02",
                email: "p02@example.in",
                mobile: "9820022222",
                password: "Pairwise@2",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "10", activate: true)
            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Round", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Cafe P02", amount: "200", category: "Food & Dining")
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let row = E2EUIFlowHelpers.listRowElement(in: list, containing: "Cafe P02", timeout: 3)
            XCTAssertTrue(row.waitForExistence(timeout: 3), "Cafe P02 transaction row must exist in list_transactions")
            E2EUIFlowHelpers.tapElement(row, in: app)
            let detail = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(detail.contains("simulat"), "Detail must show Simulated source")
            XCTAssertTrue(detail.contains("10%") || detail.contains("₹20"), "Detail must show calculation formula / ₹20 allocation")
            E2EUIFlowHelpers.popBack(in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(20), "10% of ₹200 must allocate exact ₹20")
        }

        XCTContext.runActivity(named: "T3-P03 (F06 x F08 x F12): Daily limit trigger -> Clamping in Pending Gold + daily limit notification") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Pairwise P03",
                email: "p03@example.in",
                mobile: "9820033333",
                password: "Pairwise@3",
                monthlyBudget: "3000",
                cashBuffer: "500",
                dailyLimit: "50"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "40", activate: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Lunch 1", amount: "300", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Lunch 2", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pending = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(pending, Decimal(50), "40 + 10 clamped at daily limit ₹50 must equal ₹50")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(notifText.contains("daily limit") || notifText.contains("limit"), "Daily limit notification must be generated")
        }

        XCTContext.runActivity(named: "T3-P04 (F06 x F13 x F08): Global Pause All Rules from Profile -> Simulate tx -> ₹0 allocation + notification") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let before = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertGreaterThan(before, Decimal(0))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Paused Tx", amount: "350", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let after = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(after, before)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("paused"))
        }

        XCTContext.runActivity(named: "T3-P05 (F07 x F08 x F10): Refund/reversal -> Reduced Calculated Allocation, unchanged Invested Holdings, refund notification") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Amazon Refund", amount: "500", category: "Shopping", isRefund: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1
            XCTAssertLessThan(calcAfter, calcBefore, "Refund must reduce Calculated Allocation")
            XCTAssertEqual(invAfter, invBefore, "Refund must not alter Invested Holdings")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("refund"), "Refund notification must appear")
        }
    }

    @MainActor
    func testPairwise_OrdersSettingsAndPersistence_P06ToP11() throws {
        XCTContext.runActivity(named: "T3-P06 (F08 x F09 x F10): Threshold reached notification & Calculated Allocation vs Available Funding separation") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let avail = E2EUIFlowHelpers.element(app, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            XCTAssertTrue(calc.waitForExistence(timeout: 3) && avail.waitForExistence(timeout: 3))
            XCTAssertNotEqual(calc.frame, avail.frame)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment").isEnabled)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("threshold"), "Investment threshold reached notification must exist")
        }

        XCTContext.runActivity(named: "T3-P07 (F09 x F10 x F11): Complete Review Investment -> Updated buckets, Portfolio order, and order notifications") { _ in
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
            XCTAssertEqual(E2EUIFlowHelpers.orderCount(in: postOrders), ordersBefore + 1, "Portfolio list_orders must grow by 1 order")
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).localizedCaseInsensitiveContains("Filled"))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(notifText.contains("submitted") || notifText.contains("completed") || notifText.contains("order"))
        }

        XCTContext.runActivity(named: "T3-P08 (F07 x F06 x F08): Correct transaction category on mismatched tx") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Cat Fix", email: "catfix@example.in", mobile: "9820038888", password: "CatFix@2026")
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "25", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Mismatched Cafe", amount: "300", category: "Shopping")

            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let row = E2EUIFlowHelpers.listRowElement(in: list, containing: "Mismatched Cafe", timeout: 3)
            XCTAssertTrue(row.waitForExistence(timeout: 3), "Simulated transaction row must exist")
            E2EUIFlowHelpers.tapElement(row, in: app)

            let correctBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnCorrectCategory, labelFallback: "Correct Category", timeout: 3)
            XCTAssertTrue(correctBtn.waitForExistence(timeout: 3), "btn_correct_category must exist")
            E2EUIFlowHelpers.tapElement(correctBtn, in: app)

            let food = E2EUIFlowHelpers.textElement(app, containing: "Food & Dining", timeout: 3)
            XCTAssertTrue(food.waitForExistence(timeout: 3), "Food & Dining option must exist")
            E2EUIFlowHelpers.tapElement(food, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Food & Dining"), "Corrected category Food & Dining must display in detail")

            E2EUIFlowHelpers.popBack(in: app)
            let updatedRow = E2EUIFlowHelpers.listRowElement(in: list, containing: "Mismatched Cafe", timeout: 3)
            XCTAssertTrue(updatedRow.waitForExistence(timeout: 3), "Mismatched Cafe row must remain visible in Activity feed")
            XCTAssertTrue(
                E2EUIFlowHelpers.allTextInElement(updatedRow).contains("Food & Dining"),
                "Activity feed row for Mismatched Cafe must reflect corrected category Food & Dining"
            )

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucketText = E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )
            XCTAssertFalse(calcBucketText.contains("NaN"), "Pending Gold must render without NaN after category correction")
            let calcAmount = E2EUIFlowHelpers.extractINRDecimal(from: calcBucketText)
            XCTAssertNotNil(calcAmount, "Pending Gold must display a valid INR Decimal amount after category correction")
            XCTAssertGreaterThanOrEqual(calcAmount ?? -1, Decimal(0), "Pending Gold must be non-negative after category correction")
        }

        XCTContext.runActivity(named: "T3-P09 (F13 x F06 x F08): Lower monthly budget in Financial Settings -> Enforce cap + notification") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Budget Lower",
                email: "budgetlow@example.in",
                mobile: "9820039999",
                password: "Budget@2026",
                monthlyBudget: "2000",
                cashBuffer: "100",
                dailyLimit: "2000"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Shopping", ruleType: "Fixed", value: "300", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Shop 1", amount: "1000", category: "Shopping")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.textElement(app, containing: "Financial"), in: app)
            let budgetField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist in Financial Settings")
            E2EUIFlowHelpers.typeText("400", into: budgetField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Budget Cap Test", amount: "2000", category: "Shopping")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let total = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(total, Decimal(400), "Lowered ₹400 monthly budget must clamp second allocation to ₹100 (total ₹400)")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("budget"), "Budget nearing limit notification must fire")
        }

        XCTContext.runActivity(named: "T3-P10 (F06 x F08 x F14): Edit active rule rate -> Simulate tx -> Default relaunch preserves rule versions") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Version Pairwise",
                email: "verpair@example.in",
                mobile: "9820041111",
                password: "VerPair@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "25", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "V1 Tx", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            let editBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Edit", timeout: 3)
            XCTAssertTrue(editBtn.waitForExistence(timeout: 3), "Edit rule button must exist")
            E2EUIFlowHelpers.tapElement(editBtn, in: app)
            let valField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 3)
            XCTAssertTrue(valField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("50", into: valField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "V2 Tx", amount: "200", category: "Food & Dining")

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(75), "V1 (₹25) + V2 (₹50) must persist as ₹75 across restart")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            let activityText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(activityText.contains("V1 Tx") && activityText.contains("V2 Tx"), "Both versioned transactions must persist")
        }

        XCTContext.runActivity(named: "T3-P11 (F11 x F12 x F09): Market data unavailable state handled across Portfolio, Pending Gold, and Notifications") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.setMarketDataUnavailable(app, unavailable: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("unavailable"), "Pending Gold must display unavailable state")
            let reviewBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(!reviewBtn.exists || !reviewBtn.isEnabled, "Review Investment must be blocked when market data is unavailable")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("unavailable"), "Portfolio must display unavailable state")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(notifText.contains("market data") || notifText.contains("unavailable"), "Market data unavailable notification must appear")

            let closeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) { closeBtn.tap() } else { E2EUIFlowHelpers.popBack(in: app) }
            E2EUIFlowHelpers.setMarketDataUnavailable(app, unavailable: false)
        }
    }

    @MainActor
    func testPairwise_DataResetComplianceAndDrafts_P12ToP16() throws {
        XCTContext.runActivity(named: "T3-P12 (F13 x F05 x F07): Disconnect data source & delete simulated data -> Home & Activity reflect clean state") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDisconnectDataSource, labelFallback: "Disconnect"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Disconnect", "Confirm"])
            let profText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(profText.contains("disconnected") || profText.contains("not connected") || profText.contains("reconnect"))

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            XCTAssertFalse(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("NaN"))
            let homePending = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold")),
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(
                from: E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold"))
            )
            XCTAssertEqual(homePending, Decimal(0), "Home Pending Gold must reset to ₹0")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            let summaryText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending"))
            XCTAssertTrue(summaryText.contains("₹0") || E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("no transaction"))
        }

        XCTContext.runActivity(named: "T3-P13 (F02 x F13 x F14): Register -> Logout -> Relaunch -> Log back in restores profile") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Relogin User", email: "relogin@example.in", mobile: "9820044444", password: "Relogin@1")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnLogout, labelFallback: "Log Out"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Log Out", "Confirm"])
            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "relogin@example.in", password: "Relogin@1")
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 6))
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Relogin"))
        }

        XCTContext.runActivity(named: "T3-P14 (F05 x F07 x F11): Home Quick Actions keep cross-tab totals synchronized") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            let homePendingText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold"))
            let homePending = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homePendingText,
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homePendingText)
            let homePortText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio"))
            let homeInvested = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homePortText,
                labelKeywords: ["Current", "Portfolio Value", "Holdings", "Market", "Invested"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homePortText)

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnViewPendingGold, labelFallback: "View Pending Gold"), in: app)
            let pendingBucket = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            ))
            XCTAssertEqual(homePending, pendingBucket)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnQuickViewPortfolio, labelFallback: "View Portfolio"), in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.pickerTimeframe, labelFallback: "1M").waitForExistence(timeout: 3))
            let portfolioAmounts = E2EUIFlowHelpers.extractAllINRDecimals(from: E2EUIFlowHelpers.fullVisibleScreenText(app))
            XCTAssertNotNil(homeInvested)
            if let homeInvested {
                XCTAssertTrue(portfolioAmounts.contains(homeInvested), "Portfolio tab must match Home Invested Holdings value \(homeInvested)")
            }
        }

        XCTContext.runActivity(named: "T3-P15 (F04 x F09 x F13): Compliance disclosures consistent across Onboarding, Pending Gold, Portfolio, Profile") { _ in
            let resetApp = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: E2EUIFlowHelpers.fullVisibleScreenText(resetApp), context: "Onboarding Welcome")
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(resetApp, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: resetApp)
            E2EUIFlowHelpers.typeText("Disc User", into: E2EUIFlowHelpers.textFieldElement(resetApp, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: resetApp)
            E2EUIFlowHelpers.typeText("disc@example.in", into: E2EUIFlowHelpers.textFieldElement(resetApp, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: resetApp)
            E2EUIFlowHelpers.typeText("9820051111", into: E2EUIFlowHelpers.textFieldElement(resetApp, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: resetApp)
            E2EUIFlowHelpers.typeText("Disc@2026", into: E2EUIFlowHelpers.textFieldElement(resetApp, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: resetApp)
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(resetApp, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: resetApp)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(resetApp, id: E2EID.btnCreateAccount, labelFallback: "Create Account"), in: resetApp)
            E2EUIFlowHelpers.typeText("123456", into: E2EUIFlowHelpers.textFieldElement(resetApp, id: E2EID.fieldOTP, labelKeywords: ["OTP"]), in: resetApp)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(resetApp, id: E2EID.btnVerifyOTP, labelFallback: "Verify"), in: resetApp)

            let introText = E2EUIFlowHelpers.fullVisibleScreenText(resetApp).lowercased()
            XCTAssertTrue(introText.contains("not guaranteed") || introText.contains("no guarantee"))
            XCTAssertTrue(introText.contains("not owned gold") || introText.contains("not own"))
            XCTAssertTrue(introText.contains("simulat"))
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: introText, context: "Onboarding Investment Intro")

            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pendingText = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(pendingText.contains("not owned gold") || pendingText.contains("not own"))
            XCTAssertTrue(pendingText.contains("not cash") || pendingText.contains("cash held"))
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: pendingText, context: "Pending Gold")

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let portText = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(portText.contains("simulat") || portText.contains("historical"))
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: portText, context: "Portfolio")

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.profile, id: E2EID.tabProfile)
            let discRow = E2EUIFlowHelpers.textElement(seeded, containing: "Disclosure")
            _ = E2EUIFlowHelpers.scrollToElement(discRow, in: seeded)
            XCTAssertTrue(discRow.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(discRow, in: seeded)
            let discText = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(discText.contains("not guaranteed") || discText.contains("no guarantee"))
            XCTAssertTrue(discText.contains("not owned gold") || discText.contains("not own"))
            XCTAssertTrue(discText.contains("simulat"))
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: discText, context: "Profile Disclosures")
        }

        XCTContext.runActivity(named: "T3-P16 (F06 x F07 x F05): Draft rule does not allocate; activating rule allocates and updates Home") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Draft User", email: "draft@example.in", mobile: "9820055555", password: "Draft@123")
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Transport", ruleType: "Fixed", value: "25", activate: false)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Uber", amount: "200", category: "Transport")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pendingWhileDraft = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(pendingWhileDraft, Decimal(0), "Draft rule must NOT allocate")

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            let activateExisting = E2EUIFlowHelpers.buttonElement(app, labelContains: "Activate", excludeContains: "Add", timeout: 3)
            XCTAssertTrue(activateExisting.waitForExistence(timeout: 3), "Draft rule must expose Activate action in Rule Studio")
            E2EUIFlowHelpers.tapElement(activateExisting, in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Uber 2", amount: "200", category: "Transport")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let homePendingText = E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold")
            )
            let homePending = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homePendingText,
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homePendingText) ?? -1
            XCTAssertEqual(homePending, Decimal(25), "Activated Fixed ₹25 Transport rule must allocate exact ₹25")
            let recentHeader = E2EUIFlowHelpers.textElement(app, containing: "Recent", timeout: 2)
            _ = E2EUIFlowHelpers.scrollToElement(recentHeader, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Uber 2"), "Home recent transactions must include Uber 2")
        }
    }
}
