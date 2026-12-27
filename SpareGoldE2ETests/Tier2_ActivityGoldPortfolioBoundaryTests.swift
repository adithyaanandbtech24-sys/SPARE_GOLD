import XCTest

final class Tier2_ActivityGoldPortfolioBoundaryTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - F07 Boundaries (T2-F07-01 .. T2-F07-05)

    @MainActor
    func testF07_ActivityFeedBoundaries() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)

        XCTContext.runActivity(named: "T2-F07-01: Empty-filter combination displays clean empty-filter state") { _ in
            let travelChip = E2EUIFlowHelpers.buttonElement(app, labelContains: "Travel", timeout: 3)
            XCTAssertTrue(travelChip.waitForExistence(timeout: 3), "Travel category filter chip must exist")
            E2EUIFlowHelpers.tapElement(travelChip, in: app)

            let reversedChip = E2EUIFlowHelpers.buttonElement(app, labelContains: "Reversed", timeout: 3)
            XCTAssertTrue(reversedChip.waitForExistence(timeout: 3), "Reversed status filter chip must exist")
            E2EUIFlowHelpers.tapElement(reversedChip, in: app)

            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(
                text.contains("no transaction") || text.contains("no matching") || text.contains("empty"),
                "Empty filter combination must show clean empty-filter state"
            )
        }

        XCTContext.runActivity(named: "T2-F07-02: Clearing active filters restores full transaction list and summary totals") { _ in
            let allChips = app.buttons.matching(NSPredicate(format: "label == 'All' OR label CONTAINS[c] 'All Categories' OR label CONTAINS[c] 'All Status'"))
            XCTAssertGreaterThanOrEqual(allChips.count, 1, "All filter reset controls must exist")
            for idx in 0..<allChips.count {
                E2EUIFlowHelpers.tapElement(allChips.element(boundBy: idx), in: app)
            }

            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            XCTAssertTrue(list.waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.listRowElement(in: list, timeout: 3).waitForExistence(timeout: 3), "Clearing filters must restore transaction rows")
            let summaryText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending"))
            XCTAssertFalse(E2EUIFlowHelpers.extractAllINRDecimals(from: summaryText).isEmpty, "Summary totals must be restored")
        }

        XCTContext.runActivity(named: "T2-F07-03: Reporting incorrect transaction records status without deleting history") { _ in
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let firstRow = E2EUIFlowHelpers.listRowElement(in: list, timeout: 3)
            XCTAssertTrue(firstRow.waitForExistence(timeout: 3), "Transaction row must exist")
            E2EUIFlowHelpers.tapElement(firstRow, in: app)

            let reportBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReportIncorrect, labelFallback: "Report", timeout: 3)
            XCTAssertTrue(reportBtn.waitForExistence(timeout: 3), "btn_report_incorrect must exist in Transaction Detail")
            E2EUIFlowHelpers.tapElement(reportBtn, in: app)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("report") || text.contains("flag") || text.contains("incorrect"), "Reporting incorrect tx must update status")
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T2-F07-04: Correcting category updates transaction category in detail view") { _ in
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let firstRow = E2EUIFlowHelpers.listRowElement(in: list, timeout: 3)
            XCTAssertTrue(firstRow.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(firstRow, in: app)

            let correctBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnCorrectCategory, labelFallback: "Correct Category", timeout: 3)
            XCTAssertTrue(correctBtn.waitForExistence(timeout: 3), "btn_correct_category must exist")
            E2EUIFlowHelpers.tapElement(correctBtn, in: app)
            let option = E2EUIFlowHelpers.textElement(app, containing: "Groceries", timeout: 3)
            XCTAssertTrue(option.waitForExistence(timeout: 3), "Groceries category option must exist")
            E2EUIFlowHelpers.tapElement(option, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Groceries"), "Detail view must display corrected category Groceries")
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T2-F07-05: Confirming uncertain category resolves pending confirmation state") { _ in
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let uncertainRow = E2EUIFlowHelpers.listRowElement(in: list, containing: "Uncertain", timeout: 2)
            let targetRow = uncertainRow.waitForExistence(timeout: 1.5) ? uncertainRow : E2EUIFlowHelpers.listRowElement(in: list, timeout: 3)
            XCTAssertTrue(targetRow.waitForExistence(timeout: 3), "Uncertain transaction row must exist")
            E2EUIFlowHelpers.tapElement(targetRow, in: app)

            let confirmBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmCategory, labelFallback: "Confirm Category", timeout: 3)
            XCTAssertTrue(confirmBtn.waitForExistence(timeout: 3), "btn_confirm_category must exist on uncertain transaction")
            E2EUIFlowHelpers.tapElement(confirmBtn, in: app)
            let detailText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(!confirmBtn.exists || !confirmBtn.isEnabled || detailText.contains("confirmed"), "Confirming category must resolve pending confirmation state")
            E2EUIFlowHelpers.popBack(in: app)
        }
    }

    // MARK: - F08 Boundaries (T2-F08-01 .. T2-F08-05)

    @MainActor
    func testF08_AllocationGuardrailBoundaries() throws {
        XCTContext.runActivity(named: "T2-F08-01: Round-up rule on exact multiple (₹100) yields ₹0 allocation") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Exact Multiple",
                email: "exact@example.in",
                mobile: "9810010010",
                password: "Exact@2026"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Round", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "DMart", amount: "100", category: "Groceries")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Exact multiple ₹100 under ₹50 round-up must yield ₹0")
        }

        XCTContext.runActivity(named: "T2-F08-02: Remaining daily limit headroom (0 < H < raw) clamps allocation to H") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Clamp User",
                email: "clamp@example.in",
                mobile: "9810020020",
                password: "Clamp@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "75"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Order 1", amount: "300", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Order 2", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(75), "50 + 25 clamped at daily limit ₹75 must equal exact ₹75")
        }

        XCTContext.runActivity(named: "T2-F08-03: Cash buffer breach blocks allocation to ₹0") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Buffer User",
                email: "buffer@example.in",
                mobile: "9810030030",
                password: "Buffer@2026",
                monthlyBudget: "5000",
                cashBuffer: "999999",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "50", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Buffer Test", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Cash buffer breach must block allocation to ₹0")
        }

        XCTContext.runActivity(named: "T2-F08-04: Duplicate transaction reference never generates duplicate allocation") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let before = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Dup Cafe", amount: "200", category: "Food & Dining", reference: "UPI-DUP-999")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterFirst = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertGreaterThan(afterFirst, before, "First occurrence of UPI-DUP-999 must allocate")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Dup Cafe", amount: "200", category: "Food & Dining", reference: "UPI-DUP-999")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterDup = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(afterDup, afterFirst, "Duplicate reference must not create duplicate allocation")
        }

        XCTContext.runActivity(named: "T2-F08-05: Editing active rule bumps version and preserves past entries") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Version User",
                email: "version@example.in",
                mobile: "9810035555",
                password: "Version@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "20", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "V1 Tx", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterV1 = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(afterV1, Decimal(20), "V1 rule must allocate ₹20")

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            let editBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Edit", timeout: 3)
            XCTAssertTrue(editBtn.waitForExistence(timeout: 3), "Edit button must exist for active rule")
            E2EUIFlowHelpers.tapElement(editBtn, in: app)
            let valField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 3)
            XCTAssertTrue(valField.waitForExistence(timeout: 3), "Rule value field must exist in edit sheet")
            E2EUIFlowHelpers.typeText("50", into: valField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "V2 Tx", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let afterV2 = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(afterV2, Decimal(70), "Past V1 ₹20 entry must remain intact while V2 allocates ₹50 (total ₹70)")
        }
    }

    // MARK: - F09 Boundaries (T2-F09-01 .. T2-F09-05)

    @MainActor
    func testF09_PendingGoldAndOrderBoundaries() throws {
        XCTContext.runActivity(named: "T2-F09-01: Below threshold disables/blocks Review Investment cleanly") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Low Balance",
                email: "lowbal@example.in",
                mobile: "9810040040",
                password: "LowBal@2026"
            )
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let reviewBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(!reviewBtn.exists || !reviewBtn.isEnabled, "Review Investment must be absent or disabled below whole-unit threshold")
        }

        let seeded = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T2-F09-02: At/above threshold enables Review Investment") { _ in
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let reviewBtn = E2EUIFlowHelpers.element(seeded, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(reviewBtn.waitForExistence(timeout: 3) && reviewBtn.isEnabled)
        }

        XCTContext.runActivity(named: "T2-F09-03: Cancelling Review Investment leaves balances unchanged") { _ in
            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let availBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            )) ?? -1

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seeded, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment"), in: seeded)
            let cancelBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Cancel", timeout: 3)
            XCTAssertTrue(cancelBtn.waitForExistence(timeout: 3), "Cancel button must exist in Review Investment sheet")
            E2EUIFlowHelpers.tapElement(cancelBtn, in: seeded)

            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -2
            let availAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            )) ?? -2
            XCTAssertEqual(calcAfter, calcBefore)
            XCTAssertEqual(availAfter, availBefore)
        }

        XCTContext.runActivity(named: "T2-F09-04: Market data unavailable blocks mock order safely") { _ in
            E2EUIFlowHelpers.setMarketDataUnavailable(seeded, unavailable: true)
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(text.contains("unavailable"), "Pending Gold must show unavailable indicator during market data outage")
            let reviewBtn = E2EUIFlowHelpers.element(seeded, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(!reviewBtn.exists || !reviewBtn.isEnabled, "Mock order review must be blocked when market data is unavailable")
            E2EUIFlowHelpers.setMarketDataUnavailable(seeded, unavailable: false)
        }

        XCTContext.runActivity(named: "T2-F09-05: Rapid double-tap on confirm mock order is idempotent") { _ in
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let preOrders = E2EUIFlowHelpers.element(seeded, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(preOrders, in: seeded)
            let ordersBefore = E2EUIFlowHelpers.orderCount(in: preOrders)

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucket = E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seeded, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment"), in: seeded)
            let confirmBtn = E2EUIFlowHelpers.element(seeded, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm")
            XCTAssertTrue(confirmBtn.waitForExistence(timeout: 3))
            confirmBtn.doubleTap()

            let doneBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }

            XCTAssertTrue(calcBucket.waitForExistence(timeout: 5))
            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            XCTAssertLessThan(calcAfter, calcBefore, "Single order deduction must reduce Pending Gold")

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let postOrders = E2EUIFlowHelpers.element(seeded, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(postOrders, in: seeded)
            XCTAssertEqual(E2EUIFlowHelpers.orderCount(in: postOrders), ordersBefore + 1, "Rapid second tap must be idempotent and create exactly 1 order")
        }
    }

    // MARK: - F10 Boundaries (T2-F10-01 .. T2-F10-05)

    @MainActor
    func testF10_ThreeBucketBoundaries() throws {
        XCTContext.runActivity(named: "T2-F10-01: When Calculated Allocation is ₹0, Available Funding & Invested Holdings remain independent") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Zero Calc", email: "zerocalc@example.in", mobile: "9810050050", password: "ZeroCalc@2026")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let avail = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            )) ?? -1
            let inv = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0))
            XCTAssertGreaterThan(avail, Decimal(0), "Available Funding must remain positive when Calculated Allocation is ₹0")
            XCTAssertEqual(inv, Decimal(0), "Fresh user Invested Holdings must be ₹0")
        }

        XCTContext.runActivity(named: "T2-F10-02: Refund/reversal keeps Calculated Allocation floored >= ₹0 without altering Available Funding or Holdings") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let availBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            )) ?? -1
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(seeded, merchant: "Large Refund", amount: "10000", category: "Shopping", isRefund: true)

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let availAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            )) ?? -2
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -2
            XCTAssertGreaterThanOrEqual(calc, Decimal(0))
            XCTAssertEqual(availAfter, availBefore, "Refund must not alter Available Funding")
            XCTAssertEqual(invAfter, invBefore, "Refund must not alter Invested Holdings")
        }

        XCTContext.runActivity(named: "T2-F10-04: Repeated tab switching never shows stale numbers") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.home, id: E2EID.tabHome)
            let homePendingText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(seeded, id: E2EID.cardPendingGold, labelFallback: "Pending Gold"))
            let homePending = E2EUIFlowHelpers.extractLabeledINRDecimal(from: homePendingText, labelKeywords: ["Calculated", "Accumulated", "Pending"]) ?? E2EUIFlowHelpers.extractINRDecimal(from: homePendingText)
            let homePortText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(seeded, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio"))
            let homeInvested = E2EUIFlowHelpers.extractLabeledINRDecimal(from: homePortText, labelKeywords: ["Current", "Portfolio Value", "Holdings", "Market", "Invested"]) ?? E2EUIFlowHelpers.extractINRDecimal(from: homePortText)

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let tabPending = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            ))
            let tabInvested = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seeded, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            ))
            XCTAssertEqual(homePending, tabPending)
            XCTAssertEqual(homeInvested, tabInvested)
        }

        XCTContext.runActivity(named: "T2-F10-05: Pending Gold ledger display sums to Calculated Allocation bucket") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Ledger Sum",
                email: "ledgersum@example.in",
                mobile: "9810055511",
                password: "Ledger@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "30", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Ledger Tx 1", amount: "200", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Ledger Tx 2", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucketAmount = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(bucketAmount, Decimal(60), "Two Fixed ₹30 allocations must equal ₹60")

            let ledgerCells = app.cells.allElementsBoundByIndex.filter {
                E2EUIFlowHelpers.allTextInElement($0).localizedCaseInsensitiveContains("Ledger Tx")
            }
            let ledgerButtons = ledgerCells.isEmpty
                ? app.buttons.allElementsBoundByIndex.filter {
                    E2EUIFlowHelpers.allTextInElement($0).localizedCaseInsensitiveContains("Ledger Tx")
                }
                : []
            let rowContainers = !ledgerCells.isEmpty ? ledgerCells : ledgerButtons
            var ledgerSum = Decimal(0)
            if !rowContainers.isEmpty {
                for row in rowContainers {
                    let rowText = E2EUIFlowHelpers.allTextInElement(row)
                    if let amt = E2EUIFlowHelpers.extractINRDecimal(from: rowText) {
                        ledgerSum += amt
                    }
                }
            } else {
                var seenLabels = Set<String>()
                for textElem in app.staticTexts.allElementsBoundByIndex {
                    let label = textElem.label.trimmingCharacters(in: .whitespacesAndNewlines)
                    if label.localizedCaseInsensitiveContains("Ledger Tx"),
                       seenLabels.insert(label).inserted,
                       let amt = E2EUIFlowHelpers.extractINRDecimal(from: label) {
                        ledgerSum += amt
                    }
                }
            }
            XCTAssertEqual(ledgerSum, bucketAmount, "Sum of displayed allocation ledger entries must match bucket_calculated_allocation (₹60)")
        }

        XCTContext.runActivity(named: "T2-F10-03: Deleting simulated data resets simulated balances without corrupting bucket labels") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seeded, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated"), in: seeded)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: seeded, matchingKeywords: ["Delete", "Confirm"])

            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBucket = E2EUIFlowHelpers.element(seeded, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let availBucket = E2EUIFlowHelpers.element(seeded, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            let invBucket = E2EUIFlowHelpers.element(seeded, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            XCTAssertTrue(calcBucket.waitForExistence(timeout: 3) && availBucket.waitForExistence(timeout: 3) && invBucket.waitForExistence(timeout: 3))
            XCTAssertEqual(E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)), Decimal(0))
        }
    }

    // MARK: - F11 Boundaries (T2-F11-01 .. T2-F11-05)

    @MainActor
    func testF11_PortfolioAndOrderBoundaries() throws {
        XCTContext.runActivity(named: "T2-F11-01: Empty portfolio on fresh user shows 0 units, ₹0 invested, graceful empty orders") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Empty Port", email: "emptyport@example.in", mobile: "9810060060", password: "Empty@2026")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let raw = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertFalse(raw.contains("NaN"))
            XCTAssertEqual(E2EUIFlowHelpers.extractUnitsDecimal(from: raw), Decimal(0), "Empty portfolio must show 0 units")
            XCTAssertEqual(E2EUIFlowHelpers.extractINRDecimal(from: raw), Decimal(0), "Empty portfolio must show ₹0 invested")
            let ordersList = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders", timeout: 2)
            let orderRows = ordersList.exists ? E2EUIFlowHelpers.orderCount(in: ordersList) : 0
            XCTAssertTrue(orderRows == 0 || raw.lowercased().contains("no order") || raw.lowercased().contains("empty"))
        }

        let seeded = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)

        XCTContext.runActivity(named: "T2-F11-02: Selecting each timeframe updates historical performance cleanly") { _ in
            let picker = E2EUIFlowHelpers.element(seeded, id: E2EID.pickerTimeframe, labelFallback: "1M")
            XCTAssertTrue(picker.waitForExistence(timeout: 3))
            var screenByTimeframe: [String: String] = [:]
            for tf in E2ECopy.timeframes {
                let seg = picker.buttons[tf]
                let fallback = E2EUIFlowHelpers.buttonElement(seeded, labelContains: tf, timeout: 1.5)
                let target = seg.waitForExistence(timeout: 1.5) ? seg : fallback
                XCTAssertTrue(target.waitForExistence(timeout: 2), "Timeframe '\(tf)' must exist")
                E2EUIFlowHelpers.tapElement(target, in: seeded)
                let screen = E2EUIFlowHelpers.fullVisibleScreenText(seeded)
                XCTAssertFalse(screen.contains("NaN"))
                XCTAssertFalse(E2EUIFlowHelpers.extractAllINRDecimals(from: screen).isEmpty)
                screenByTimeframe[tf] = screen
            }
            XCTAssertGreaterThanOrEqual(
                Set(screenByTimeframe.values).count,
                2,
                "Switching timeframes (e.g., 1W vs 1Y/ALL) must update displayed historical performance data"
            )
        }

        XCTContext.runActivity(named: "T2-F11-03: Inspecting non-filled orders shows status badge and details") { _ in
            let orders = E2EUIFlowHelpers.element(seeded, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(orders, in: seeded)
            XCTAssertTrue(orders.waitForExistence(timeout: 3))

            let nonFilledStatuses = ["Rejected", "Cancelled", "Reversed", "Partially Filled"]
            var visibleText = E2EUIFlowHelpers.allTextInElement(orders) + " | " + E2EUIFlowHelpers.fullVisibleScreenText(seeded)
            for _ in 0..<4 {
                if nonFilledStatuses.allSatisfy({ visibleText.localizedCaseInsensitiveContains($0) }) { break }
                seeded.swipeUp()
                visibleText += " | " + E2EUIFlowHelpers.allTextInElement(orders)
            }
            for status in nonFilledStatuses {
                XCTAssertTrue(visibleText.localizedCaseInsensitiveContains(status), "Non-filled status '\(status)' must appear in Order History")
            }

            let nonFilledRow = E2EUIFlowHelpers.listRowElement(in: orders, containing: "Rejected", timeout: 3)
            XCTAssertTrue(nonFilledRow.waitForExistence(timeout: 3), "Non-filled Rejected order row must be tappable")
            E2EUIFlowHelpers.tapElement(nonFilledRow, in: seeded)
            let detailText = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(detailText.contains("rejected"), "Order detail sheet must display Rejected status badge and details")

            let closeBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) {
                closeBtn.tap()
            } else {
                E2EUIFlowHelpers.popBack(in: seeded)
            }
        }

        XCTContext.runActivity(named: "T2-F11-04: Rejected/Cancelled orders do NOT inflate Invested Holdings units") { _ in
            _ = E2EUIFlowHelpers.scrollToElement(E2EUIFlowHelpers.element(seeded, id: E2EID.pickerTimeframe, labelFallback: "1M"), in: seeded)
            let portfolioText = E2EUIFlowHelpers.fullVisibleScreenText(seeded)
            let totalUnits = E2EUIFlowHelpers.extractUnitsDecimal(from: portfolioText)
            XCTAssertNotNil(totalUnits, "Portfolio must display held GOLDBEES units")
            XCTAssertGreaterThan(totalUnits ?? 0, Decimal(0))

            let orders = E2EUIFlowHelpers.element(seeded, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(orders, in: seeded)
            XCTAssertTrue(orders.waitForExistence(timeout: 3), "Orders list must exist")

            var seenKeys = Set<String>()
            var collectedRowLabels: [String] = []
            for step in 0..<6 {
                let currentRows: [XCUIElement]
                if orders.cells.count > 0 {
                    currentRows = orders.cells.allElementsBoundByIndex
                } else if orders.buttons.count > 0 {
                    currentRows = orders.buttons.allElementsBoundByIndex
                } else {
                    currentRows = orders.staticTexts.matching(
                        NSPredicate(format: "label CONTAINS[c] 'GOLDBEES' OR label CONTAINS[c] 'Order'")
                    ).allElementsBoundByIndex
                }
                var addedInStep = 0
                for row in currentRows {
                    let rowText = E2EUIFlowHelpers.allTextInElement(row).trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !rowText.isEmpty else { continue }
                    let key = (!row.identifier.isEmpty && row.identifier != E2EID.listOrders)
                        ? "\(row.identifier)|\(rowText)"
                        : rowText
                    if seenKeys.insert(key).inserted {
                        collectedRowLabels.append(rowText)
                        addedInStep += 1
                    }
                }
                if step >= 1 && addedInStep == 0 { break }
                seeded.swipeUp()
            }
            XCTAssertFalse(collectedRowLabels.isEmpty, "Order history must contain order rows")

            let combinedOrdersText = collectedRowLabels.joined(separator: " | ")
            XCTAssertTrue(
                combinedOrdersText.localizedCaseInsensitiveContains("Rejected")
                    && combinedOrdersText.localizedCaseInsensitiveContains("Cancelled"),
                "Order history must include Rejected and Cancelled orders"
            )

            var filledUnitsSum = Decimal(0)
            var partiallyFilledUnitsSum = Decimal(0)
            var rejectedOrCancelledUnitsSum = Decimal(0)
            var detailStatusesToInspect: [String] = []

            for label in collectedRowLabels {
                let isRejected = label.localizedCaseInsensitiveContains("Rejected")
                let isCancelled = label.localizedCaseInsensitiveContains("Cancelled")
                let isPartiallyFilled = label.localizedCaseInsensitiveContains("Partially Filled")
                let isFilledOnly = !isPartiallyFilled && label.localizedCaseInsensitiveContains("Filled")

                if let u = E2EUIFlowHelpers.extractUnitsDecimal(from: label) {
                    if isRejected || isCancelled {
                        rejectedOrCancelledUnitsSum += u
                    } else if isPartiallyFilled {
                        partiallyFilledUnitsSum += u
                    } else if isFilledOnly {
                        filledUnitsSum += u
                    }
                } else if isRejected {
                    detailStatusesToInspect.append("Rejected")
                } else if isCancelled {
                    detailStatusesToInspect.append("Cancelled")
                } else if isFilledOnly {
                    detailStatusesToInspect.append("Filled")
                }
            }

            for status in detailStatusesToInspect where
                (status == "Filled" && filledUnitsSum == 0)
                || ((status == "Rejected" || status == "Cancelled") && rejectedOrCancelledUnitsSum == 0) {
                _ = E2EUIFlowHelpers.scrollToElement(orders, in: seeded)
                let targetRow: XCUIElement
                if status == "Filled" {
                    let pred = NSPredicate(format: "label CONTAINS[c] 'Filled' AND NOT (label CONTAINS[c] 'Partially Filled')")
                    let btnMatch = orders.buttons.matching(pred).firstMatch
                    let cellMatch = orders.cells.matching(pred).firstMatch
                    let txtMatch = orders.staticTexts.matching(pred).firstMatch
                    targetRow = btnMatch.waitForExistence(timeout: 1.0) ? btnMatch : (cellMatch.waitForExistence(timeout: 1.0) ? cellMatch : txtMatch)
                } else {
                    targetRow = E2EUIFlowHelpers.listRowElement(in: orders, containing: status, timeout: 3)
                }
                XCTAssertTrue(targetRow.waitForExistence(timeout: 3), "Order row for status '\(status)' must be inspectable")
                E2EUIFlowHelpers.tapElement(targetRow, in: seeded)
                let detailText = E2EUIFlowHelpers.fullVisibleScreenText(seeded)
                if let detailUnits = E2EUIFlowHelpers.extractUnitsDecimal(from: detailText) {
                    if status == "Filled" {
                        filledUnitsSum += detailUnits
                    } else {
                        rejectedOrCancelledUnitsSum += detailUnits
                    }
                }
                let closeBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Done", timeout: 2)
                if closeBtn.waitForExistence(timeout: 1.5) {
                    closeBtn.tap()
                } else {
                    E2EUIFlowHelpers.popBack(in: seeded)
                }
            }

            XCTAssertGreaterThan(filledUnitsSum, Decimal(0), "Seeded order history must expose non-zero Filled order units")
            XCTAssertGreaterThan(rejectedOrCancelledUnitsSum, Decimal(0), "Seeded order history must expose non-zero Rejected/Cancelled order units")
            XCTAssertGreaterThanOrEqual(totalUnits ?? 0, filledUnitsSum, "Held units must include all Filled order units")
            XCTAssertLessThanOrEqual(
                totalUnits ?? 0,
                filledUnitsSum + partiallyFilledUnitsSum,
                "Held units must exclude Rejected/Cancelled orders (only Filled + any Partially Filled units)"
            )
            XCTAssertLessThan(
                totalUnits ?? 0,
                filledUnitsSum + partiallyFilledUnitsSum + rejectedOrCancelledUnitsSum,
                "Rejected/Cancelled orders must NOT inflate Invested Holdings units"
            )
        }

        XCTContext.runActivity(named: "T2-F11-05: Market data unavailable state handled cleanly without crash") { _ in
            E2EUIFlowHelpers.setMarketDataUnavailable(seeded, unavailable: true)
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            XCTAssertTrue(
                E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased().contains("unavailable"),
                "Portfolio must display market data unavailable indicator"
            )
            E2EUIFlowHelpers.setMarketDataUnavailable(seeded, unavailable: false)
        }
    }

    // MARK: - F12 Boundaries (T2-F12-01 .. T2-F12-05)

    @MainActor
    func testF12_NotificationBoundaries() throws {
        var app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T2-F12-02: Marking already-read notification never makes unread count negative") { _ in
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let markAll = E2EUIFlowHelpers.buttonElement(app, labelContains: "Mark", timeout: 3)
            XCTAssertTrue(markAll.waitForExistence(timeout: 3), "Mark Read / Mark All Read button must exist")
            E2EUIFlowHelpers.tapElement(markAll, in: app)
            if markAll.waitForExistence(timeout: 0.5) && markAll.isEnabled {
                markAll.tap()
            } else {
                let firstCell = app.cells.firstMatch
                XCTAssertTrue(firstCell.waitForExistence(timeout: 2), "Notification cell must exist to re-tap when Mark button hides")
                firstCell.tap()
            }
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertFalse(text.contains("-1"), "Unread count must never go negative")
        }

        XCTContext.runActivity(named: "T2-F12-04: Triggering pause all rules generates corresponding notification entry") { _ in
            let closeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) {
                closeBtn.tap()
            } else {
                E2EUIFlowHelpers.popBack(in: app)
            }
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnQuickPauseAll, labelFallback: "Pause All"), in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("paused") && app.cells.count >= 1, "Pause All Rules must generate a paused notification entry")
        }

        XCTContext.runActivity(named: "T2-F12-01: Empty notification centre after Clear All shows clean empty state") { _ in
            let clearBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Clear", timeout: 3)
            XCTAssertTrue(clearBtn.waitForExistence(timeout: 3), "Clear All notifications button must exist")
            E2EUIFlowHelpers.tapElement(clearBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Clear", "Confirm"])

            let afterText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertEqual(app.cells.count, 0, "Notification list must be empty after Clear All")
            XCTAssertTrue(
                afterText.contains("no notification") || afterText.contains("all caught up") || afterText.contains("empty"),
                "Empty notification state message must be displayed"
            )
        }

        XCTContext.runActivity(named: "T2-F12-05: Clearing notifications persists across tab switches and app restart") { _ in
            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification"), in: app)
            let afterText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertEqual(app.cells.count, 0, "Cleared notifications must stay empty after restart")
            XCTAssertTrue(
                afterText.contains("no notification") || afterText.contains("all caught up") || afterText.contains("empty"),
                "Empty state must persist after restart"
            )
        }

        XCTContext.runActivity(named: "T2-F12-03: Disabling notification preference persists") { _ in
            let closeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) {
                closeBtn.tap()
            } else {
                E2EUIFlowHelpers.popBack(in: app)
            }
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let notifPrefs = E2EUIFlowHelpers.textElement(app, containing: "Notification", timeout: 3)
            XCTAssertTrue(notifPrefs.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(notifPrefs, in: app)

            let sw = app.switches.firstMatch
            XCTAssertTrue(sw.waitForExistence(timeout: 3), "Notification preference switch must exist")
            E2EUIFlowHelpers.toggleSwitch(sw, desiredOn: false, in: app)

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.textElement(app, containing: "Notification", timeout: 3), in: app)
            XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 3))
            XCTAssertEqual((app.switches.firstMatch.value as? String), "0", "Disabled notification preference must persist across restart")
        }
    }

    // MARK: - F13 Boundaries (T2-F13-01 .. T2-F13-05)

    @MainActor
    func testF13_ProfileAndDataBoundaries() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)

        XCTContext.runActivity(named: "T2-F13-01: Invalid (0 or negative) budget/limit in Financial Settings rejected") { _ in
            let finSettings = E2EUIFlowHelpers.textElement(app, containing: "Financial")
            XCTAssertTrue(finSettings.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(finSettings, in: app)

            let budgetField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist in Financial Settings")
            let saveBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save", timeout: 3)
            XCTAssertTrue(saveBtn.waitForExistence(timeout: 3))

            for invalid in ["0", "-500"] {
                E2EUIFlowHelpers.typeText(invalid, into: budgetField, in: app)
                E2EUIFlowHelpers.submitExpectingValidationRejection(saveBtn, in: app)
                XCTAssertTrue(budgetField.exists, "Invalid budget '\(invalid)' must keep Financial Settings open with validation error")
            }
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T2-F13-02: Disconnect data source updates connection state safely") { _ in
            let disconnectBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnDisconnectDataSource, labelFallback: "Disconnect")
            XCTAssertTrue(disconnectBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(disconnectBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Disconnect", "Confirm"])
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(
                text.contains("disconnected") || text.contains("reconnect") || text.contains("not connected"),
                "Disconnecting data source must reflect disconnected state"
            )
        }

        XCTContext.runActivity(named: "T2-F13-03: Delete simulated data keeps user logged in") { _ in
            let deleteSimBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated")
            XCTAssertTrue(deleteSimBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(deleteSimBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabProfile, title: E2ETabs.profile).exists)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Deleting simulated data must clear Pending Gold to ₹0")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
        }

        XCTContext.runActivity(named: "T2-F13-04: Cancelling account deletion keeps user logged in and data intact") { _ in
            let deleteAccBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteAccount, labelFallback: "Delete Account")
            XCTAssertTrue(deleteAccBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(deleteAccBtn, in: app)
            E2EUIFlowHelpers.tapRequiredAlertButton(in: app, matchingKeywords: ["Cancel"], timeout: 3)
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabProfile, title: E2ETabs.profile).exists)
        }

        XCTContext.runActivity(named: "T2-F13-05: Login with deleted credentials fails cleanly after account deletion") { _ in
            let fresh = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(fresh, fullName: "Delete Me", email: "deleteme@example.in", mobile: "9810070070", password: "DeleteMe@2026")
            E2EUIFlowHelpers.selectTab(fresh, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(fresh, id: E2EID.btnDeleteAccount, labelFallback: "Delete Account"), in: fresh)
            E2EUIFlowHelpers.tapRequiredAlertButton(in: fresh, matchingKeywords: ["Delete", "Confirm"], timeout: 3)

            XCTAssertTrue(E2EUIFlowHelpers.element(fresh, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: 5).waitForExistence(timeout: 5))
            E2EUIFlowHelpers.loginExistingUser(fresh, emailOrMobile: "deleteme@example.in", password: "DeleteMe@2026")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(fresh, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 2))
            XCTAssertTrue(E2EUIFlowHelpers.hasValidationErrorText(in: fresh), "Login with deleted account credentials must display an error")
        }
    }

    // MARK: - F14 Boundaries (T2-F14-01 .. T2-F14-05)

    @MainActor
    func testF14_PersistenceAndLaunchModeBoundaries() throws {
        XCTContext.runActivity(named: "T2-F14-01: --uitest-seeded overrides dirty state deterministically") { _ in
            var app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? 0
            XCTAssertGreaterThan(calc, Decimal(0), "--uitest-seeded must restore deterministic non-zero Pending Gold")
        }

        XCTContext.runActivity(named: "T2-F14-02: Terminate mid-onboarding does not skip uncompleted onboarding") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)
            app = E2ELaunchHelper.relaunchPersistent(after: app)
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 2))
        }

        XCTContext.runActivity(named: "T2-F14-03: Pause All Rules state persists across terminate + default relaunch") { _ in
            var app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All"), in: app)
            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("resume") || text.contains("paused"))
        }

        XCTContext.runActivity(named: "T2-F14-04: Edited financial settings persist across terminate + default relaunch") { _ in
            var app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.textElement(app, containing: "Financial"), in: app)

            let budgetField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist in Financial Settings")
            E2EUIFlowHelpers.typeText("12345", into: budgetField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save"), in: app)

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.textElement(app, containing: "Financial"), in: app)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(text.contains("12345") || text.contains("12,345"), "Edited ₹12,345 budget must persist across restart")
        }

        XCTContext.runActivity(named: "T2-F14-05: Deleted simulated data remains deleted across terminate + default relaunch") { _ in
            var app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Deleted simulated data must stay cleared after relaunch")
        }
    }
}
