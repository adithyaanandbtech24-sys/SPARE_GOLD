import XCTest

final class Tier1_GoldPortfolioProfileTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - F09: Pending Gold & Review Investment Flow (T1-F09-01 .. T1-F09-05)

    @MainActor
    func testF09_PendingGoldAndReviewInvestment() throws {
        let app = E2ELaunchHelper.launchSeeded()

        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
        let preOrdersList = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders", timeout: 4)
        _ = E2EUIFlowHelpers.scrollToElement(preOrdersList, in: app)
        XCTAssertTrue(preOrdersList.waitForExistence(timeout: 4), "Portfolio orders list must exist")
        let ordersCountBefore = E2EUIFlowHelpers.orderCount(in: preOrdersList)

        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
        let calcBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
        XCTAssertTrue(calcBucket.waitForExistence(timeout: 4))
        let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1

        XCTContext.runActivity(named: "T1-F09-01: Pending Gold displays accumulated amount, whole-unit GOLDBEES threshold, and progress") { _ in
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("goldbees") || text.contains("gold bees"), "Pending Gold must reference GOLDBEES / Gold BeES")
            XCTAssertTrue(text.contains("threshold") || text.contains("target"), "Pending Gold must display whole-unit threshold")
            XCTAssertTrue(text.contains("charges") || text.contains("estimated"), "Pending Gold threshold must include estimated charges")
            XCTAssertGreaterThan(calcBefore, Decimal(0), "Seeded Pending Gold must show positive INR amount")
        }

        XCTContext.runActivity(named: "T1-F09-02: Allocation history list displays ledger entries contributing to Pending Gold") { _ in
            let rawText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            let text = rawText.lowercased()
            XCTAssertTrue(text.contains("history") || text.contains("ledger"), "Pending Gold must show allocation history section")
            XCTAssertGreaterThanOrEqual(E2EUIFlowHelpers.extractAllINRDecimals(from: rawText).count, 2, "Allocation history must display INR ledger entries")
        }

        XCTContext.runActivity(named: "T1-F09-05: Pending Gold shows compliance disclosure (not owned gold or cash held)") { _ in
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("not owned gold") || text.contains("not own"), "Pending Gold must disclose allocations are not owned gold")
            XCTAssertTrue(text.contains("not cash") || text.contains("cash held"), "Pending Gold must disclose allocations are not cash held")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: text, context: "Pending Gold screen")
        }

        XCTContext.runActivity(named: "T1-F09-03: Review Investment opens mock order confirmation sheet") { _ in
            let reviewBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment")
            XCTAssertTrue(reviewBtn.waitForExistence(timeout: 3) && reviewBtn.isEnabled)
            E2EUIFlowHelpers.tapElement(reviewBtn, in: app)
            let confirmBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm", timeout: 4)
            XCTAssertTrue(confirmBtn.waitForExistence(timeout: 4), "Review Investment sheet must display confirm mock order action")
            let sheetText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(sheetText.contains("unit"), "Review Investment sheet must display ETF units")
            XCTAssertTrue(sheetText.contains("charge") || sheetText.contains("estimated"), "Review Investment sheet must display estimated charges")
            XCTAssertTrue(sheetText.contains("price"), "Review Investment sheet must display GOLDBEES price")
        }

        XCTContext.runActivity(named: "T1-F09-04: Confirming mock order executes and updates Pending Gold & Portfolio") { _ in
            let confirmBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm")
            E2EUIFlowHelpers.tapElement(confirmBtn, in: app)
            let doneBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }

            XCTAssertTrue(calcBucket.waitForExistence(timeout: 5), "Pending Gold view must reappear after order confirmation")
            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            XCTAssertLessThan(calcAfter, calcBefore, "Completing mock order must reduce Calculated Allocation")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let ordersList = E2EUIFlowHelpers.element(app, id: E2EID.listOrders, labelFallback: "Orders", timeout: 4)
            _ = E2EUIFlowHelpers.scrollToElement(ordersList, in: app)
            XCTAssertTrue(ordersList.waitForExistence(timeout: 4))
            let ordersCountAfter = E2EUIFlowHelpers.orderCount(in: ordersList)
            XCTAssertEqual(ordersCountAfter, ordersCountBefore + 1, "Confirming mock order must add 1 new order to Portfolio list_orders")
        }
    }

    // MARK: - F10: 3-Bucket Balance Separation & Consistency (T1-F10-01 .. T1-F10-05)

    @MainActor
    func testF10_ThreeBucketSeparationAndConsistency() throws {
        let app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T1-F10-01: All 3 buckets distinctly visible and labelled") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let avail = E2EUIFlowHelpers.element(app, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            let inv = E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            XCTAssertTrue(calc.waitForExistence(timeout: 3) && avail.waitForExistence(timeout: 3) && inv.waitForExistence(timeout: 3), "All 3 balance buckets must be distinctly visible")
            XCTAssertNotEqual(calc.frame, avail.frame)
            XCTAssertNotEqual(avail.frame, inv.frame)
        }

        XCTContext.runActivity(named: "T1-F10-03: Pending Gold on Home matches bucket_calculated_allocation") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let homePendingCard = E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold")
            let homeCardText = E2EUIFlowHelpers.allTextInElement(homePendingCard)
            let homePendingAmount = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homeCardText,
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homeCardText) ?? -1

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucketCalc = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let bucketAmount = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucketCalc)) ?? -2
            XCTAssertEqual(homePendingAmount, bucketAmount, "Home Pending Gold must match Pending Gold Calculated Allocation bucket")
        }

        XCTContext.runActivity(named: "T1-F10-04: Invested Holdings on Home matches bucket_invested_holdings / Portfolio") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let homePortCard = E2EUIFlowHelpers.element(app, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio")
            let homeCardText = E2EUIFlowHelpers.allTextInElement(homePortCard)
            let homeInvestedAmount = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: homeCardText,
                labelKeywords: ["Current", "Portfolio Value", "Holdings", "Market Value", "Invested"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: homeCardText) ?? -1

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucketInv = E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            let bucketInvAmount = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucketInv)) ?? -2
            XCTAssertEqual(homeInvestedAmount, bucketInvAmount, "Home Invested Holdings must match bucket_invested_holdings")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let portfolioAmounts = E2EUIFlowHelpers.extractAllINRDecimals(from: E2EUIFlowHelpers.fullVisibleScreenText(app))
            XCTAssertTrue(portfolioAmounts.contains(bucketInvAmount), "Portfolio view must display exact matching Invested Holdings value \(bucketInvAmount)")
        }

        XCTContext.runActivity(named: "T1-F10-02: Adding a new allocation increases Calculated Allocation without altering Invested Holdings") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Starbucks", amount: "400", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1

            XCTAssertGreaterThan(calcAfter, calcBefore, "New eligible allocation must strictly increase Calculated Allocation")
            XCTAssertEqual(invAfter, invBefore, "New allocation must NOT alter Invested Holdings")
        }

        XCTContext.runActivity(named: "T1-F10-05: Completing mock order reduces Calculated Allocation & Available Funding while increasing Invested Holdings") { _ in
            let calcBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let availBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketAvailableFunding, labelFallback: E2ECopy.bucketAvailableFunding)
            let invBucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)

            let calcBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            let availBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(availBucket)) ?? -1
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(invBucket)) ?? -1

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment"), in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm"), in: app)
            let doneBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }

            XCTAssertTrue(calcBucket.waitForExistence(timeout: 5), "Pending Gold buckets must reappear after order confirmation")

            let calcAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(calcBucket)) ?? -1
            let availAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(availBucket)) ?? -1
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(invBucket)) ?? -1

            XCTAssertLessThan(calcAfter, calcBefore, "Order fill must reduce Calculated Allocation")
            XCTAssertLessThan(availAfter, availBefore, "Order fill must reduce Available Funding")
            XCTAssertGreaterThan(invAfter, invBefore, "Order fill must increase Invested Holdings")
        }
    }

    // MARK: - F11: Portfolio & 8-Status Order History (T1-F11-01 .. T1-F11-05)

    @MainActor
    func testF11_PortfolioAndEightStatusOrderHistory() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)

        XCTContext.runActivity(named: "T1-F11-01: Portfolio displays value, invested, market value, units, gain/loss, timestamp") { _ in
            let raw = E2EUIFlowHelpers.fullVisibleScreenText(app)
            let text = raw.lowercased()
            XCTAssertTrue(text.contains("invested") && text.contains("portfolio"), "Portfolio must label total invested & portfolio value")
            XCTAssertTrue(text.contains("market"), "Portfolio must display current market value")
            XCTAssertNotNil(E2EUIFlowHelpers.extractUnitsDecimal(from: raw), "Portfolio must display GOLDBEES unit count")
            XCTAssertTrue(text.contains("gain") || text.contains("loss") || text.contains("%"), "Portfolio must display gain/loss")
            XCTAssertTrue(text.contains("updated"), "Portfolio must display last-updated timestamp")
            XCTAssertGreaterThanOrEqual(E2EUIFlowHelpers.extractAllINRDecimals(from: raw).count, 2)
        }

        XCTContext.runActivity(named: "T1-F11-02: Portfolio displays clear simulated/historical data label") { _ in
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("simulat") || text.contains("historical"), "Portfolio must label simulated/historical data")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: text, context: "Portfolio screen")
        }

        XCTContext.runActivity(named: "T1-F11-03: Timeframe picker switches across all 6 timeframes") { _ in
            let picker = E2EUIFlowHelpers.element(app, id: E2EID.pickerTimeframe, labelFallback: "1M")
            XCTAssertTrue(picker.waitForExistence(timeout: 3))
            var screenByTimeframe: [String: String] = [:]
            for tf in E2ECopy.timeframes {
                let seg = picker.buttons[tf]
                let fallbackSeg = E2EUIFlowHelpers.buttonElement(app, labelContains: tf, timeout: 1.5)
                let target = seg.waitForExistence(timeout: 1.5) ? seg : fallbackSeg
                XCTAssertTrue(target.waitForExistence(timeout: 2), "Timeframe segment '\(tf)' must exist")
                E2EUIFlowHelpers.tapElement(target, in: app)
                let screen = E2EUIFlowHelpers.fullVisibleScreenText(app)
                XCTAssertFalse(screen.contains("NaN"), "Timeframe '\(tf)' must render without NaN")
                XCTAssertFalse(E2EUIFlowHelpers.extractAllINRDecimals(from: screen).isEmpty, "Timeframe '\(tf)' must display INR performance metrics")
                screenByTimeframe[tf] = screen
            }
            XCTAssertGreaterThanOrEqual(
                Set(screenByTimeframe.values).count,
                2,
                "Switching timeframes (e.g., 1W vs 1Y/ALL) must update displayed historical performance data"
            )
        }

        XCTContext.runActivity(named: "T1-F11-04: GOLDBEES holding details section displays units, cost, and current value") { _ in
            let raw = E2EUIFlowHelpers.fullVisibleScreenText(app)
            let text = raw.lowercased()
            XCTAssertTrue(text.contains("goldbees") || text.contains("gold bees"), "Holding details must name GOLDBEES")
            XCTAssertNotNil(E2EUIFlowHelpers.extractUnitsDecimal(from: raw), "Holding details must show unit count")
            XCTAssertTrue(text.contains("cost") || text.contains("invested"), "Holding details must show average/historical cost")
            XCTAssertTrue(text.contains("value"), "Holding details must show current value")
        }

        XCTContext.runActivity(named: "T1-F11-05: Order history inspects orders across all 8 statuses") { _ in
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
            XCTAssertEqual(foundStatuses.count, 8, "Seeded Order History must expose all 8 statuses; found: \(foundStatuses.sorted())")

            _ = E2EUIFlowHelpers.scrollToElement(orders, in: app)
            let firstOrder = E2EUIFlowHelpers.listRowElement(in: orders, timeout: 3)
            XCTAssertTrue(firstOrder.waitForExistence(timeout: 3), "At least one order row must be tappable in list_orders")
            E2EUIFlowHelpers.tapElement(firstOrder, in: app)
            let detailText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(detailText.contains("goldbees") || detailText.contains("status") || detailText.contains("order"), "Order Detail sheet must open with order info")
        }
    }

    // MARK: - F12: In-App Notification Centre (T1-F12-01 .. T1-F12-05)

    @MainActor
    func testF12_InAppNotificationCentre() throws {
        let app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T1-F12-01: Notification bell on Home displays unread badge and opens Notification Centre") { _ in
            let bell = E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification")
            XCTAssertTrue(bell.waitForExistence(timeout: 3))
            XCTAssertGreaterThan(E2EUIFlowHelpers.unreadBadgeCount(in: app), 0, "Unread badge must be > 0 on seeded Home")
            E2EUIFlowHelpers.tapElement(bell, in: app)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("notification"), "Notification Centre must open")
        }

        XCTContext.runActivity(named: "T1-F12-02: Notification Centre displays all 10 seeded event notification types") { _ in
            var matched = Set<String>()
            for _ in 0..<6 {
                let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
                for kw in E2ECopy.notificationEventKeywords where text.contains(kw) {
                    matched.insert(kw)
                }
                if matched.count == E2ECopy.notificationEventKeywords.count { break }
                app.swipeUp()
            }
            XCTAssertEqual(matched.count, 10, "Notification Centre must display all 10 event types; found: \(matched.sorted())")
        }

        XCTContext.runActivity(named: "T1-F12-03: Marking a notification as read updates read state and decrements unread count") { _ in
            let beforeText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            let markReadBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Mark", timeout: 2)
            if markReadBtn.waitForExistence(timeout: 2) {
                E2EUIFlowHelpers.tapElement(markReadBtn, in: app)
            } else {
                let firstCell = app.cells.firstMatch
                XCTAssertTrue(firstCell.waitForExistence(timeout: 3), "Notification row or Mark Read button must exist")
                E2EUIFlowHelpers.tapElement(firstCell, in: app)
            }
            let afterText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(
                afterText != beforeText || afterText.lowercased().contains("read"),
                "Marking a notification as read must update notification read state"
            )
        }

        XCTContext.runActivity(named: "T1-F12-04: Clear all notifications empties notification list cleanly") { _ in
            let clearBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Clear", timeout: 3)
            XCTAssertTrue(clearBtn.waitForExistence(timeout: 3), "Clear notifications button must exist")
            E2EUIFlowHelpers.tapElement(clearBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Clear", "Confirm"])

            let afterText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertEqual(app.cells.count, 0, "Notification cells must be empty after Clear All")
            XCTAssertTrue(
                afterText.contains("no notification") || afterText.contains("empty") || afterText.contains("all caught up"),
                "Empty-state message must appear after Clear All"
            )
        }

        XCTContext.runActivity(named: "T1-F12-05: Notification preferences allow toggling categories and persist") { _ in
            let closeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Done", timeout: 2)
            if closeBtn.waitForExistence(timeout: 1.5) {
                closeBtn.tap()
            } else {
                E2EUIFlowHelpers.popBack(in: app)
            }
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let notifPrefs = E2EUIFlowHelpers.textElement(app, containing: "Notification", timeout: 3)
            XCTAssertTrue(notifPrefs.waitForExistence(timeout: 3), "Notification Preferences row must exist in Profile")
            E2EUIFlowHelpers.tapElement(notifPrefs, in: app)

            let firstSwitch = app.switches.firstMatch
            XCTAssertTrue(firstSwitch.waitForExistence(timeout: 3), "Notification preference switches must exist")
            let beforeVal = firstSwitch.value as? String
            firstSwitch.tap()
            let afterVal = firstSwitch.value as? String
            XCTAssertNotEqual(beforeVal, afterVal, "Toggling notification preference must change switch state")

            E2EUIFlowHelpers.popBack(in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.textElement(app, containing: "Notification", timeout: 3), in: app)
            XCTAssertEqual(app.switches.firstMatch.value as? String, afterVal, "Notification preference change must persist")
        }
    }

    // MARK: - F13: Profile, Settings & Data Management (T1-F13-01 .. T1-F13-05)

    @MainActor
    func testF13_ProfileSettingsAndDataManagement() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)

        XCTContext.runActivity(named: "T1-F13-01: Profile displays account info, Pause All Rules, and disclosures/privacy/terms/support") { _ in
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(text.contains(E2ECopy.seededUserName), "Profile must display seeded user Aarav Sharma")
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All").waitForExistence(timeout: 3))
            let disclosures = E2EUIFlowHelpers.textElement(app, containing: "Disclosure")
            _ = E2EUIFlowHelpers.scrollToElement(disclosures, in: app)
            XCTAssertTrue(disclosures.waitForExistence(timeout: 3), "Disclosures link must exist in Profile")
            let lower = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(lower.contains("privacy"), "Privacy link must exist in Profile")
            XCTAssertTrue(lower.contains("terms"), "Terms link must exist in Profile")
            XCTAssertTrue(lower.contains("support"), "Support link must exist in Profile")
        }

        XCTContext.runActivity(named: "T1-F13-02: Financial settings allow editing budget/daily limit/cash buffer") { _ in
            let finSettings = E2EUIFlowHelpers.textElement(app, containing: "Financial")
            XCTAssertTrue(finSettings.waitForExistence(timeout: 3), "Financial Settings link must exist in Profile")
            E2EUIFlowHelpers.tapElement(finSettings, in: app)

            let budgetField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist in Financial Settings")
            E2EUIFlowHelpers.typeText("8500", into: budgetField, in: app)

            let saveBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save", timeout: 3)
            XCTAssertTrue(saveBtn.waitForExistence(timeout: 3), "Save button must exist in Financial Settings")
            E2EUIFlowHelpers.tapElement(saveBtn, in: app)

            let profileRoot = E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All", timeout: 1.0)
            if !profileRoot.waitForExistence(timeout: 1.0) {
                E2EUIFlowHelpers.popBack(in: app)
            }
            XCTAssertTrue(profileRoot.waitForExistence(timeout: 3), "Profile root must be visible after saving Financial Settings")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let monthlyCard = E2EUIFlowHelpers.element(app, id: E2EID.cardMonthlyActivity, labelFallback: "Monthly Activity")
            _ = E2EUIFlowHelpers.scrollToElement(monthlyCard, in: app)
            let monthlyText = E2EUIFlowHelpers.allTextInElement(monthlyCard)
            XCTAssertTrue(monthlyText.contains("8,500") || monthlyText.contains("8500"), "Updated ₹8,500 budget must reflect on Home Monthly Activity")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            XCTAssertTrue(profileRoot.waitForExistence(timeout: 3), "Profile root must be active before T1-F13-03")
        }

        XCTContext.runActivity(named: "T1-F13-03: Disconnect data source and delete simulated data controls work") { _ in
            let disconnectBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnDisconnectDataSource, labelFallback: "Disconnect")
            XCTAssertTrue(disconnectBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(disconnectBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Disconnect", "Confirm"])
            let afterDiscText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(afterDiscText.contains("disconnected") || afterDiscText.contains("not connected") || afterDiscText.contains("reconnect"), "Disconnecting data source must reflect disconnected state")

            let deleteSimBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated")
            XCTAssertTrue(deleteSimBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(deleteSimBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Deleting simulated data must clear Pending Gold to ₹0")
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
        }

        XCTContext.runActivity(named: "T1-F13-04: Logout returns to Welcome/Login screen") { _ in
            let logoutBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnLogout, labelFallback: "Log Out")
            XCTAssertTrue(logoutBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(logoutBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Log Out", "Confirm"])
            let welcome = E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: 5)
            let loginSubmit = E2EUIFlowHelpers.element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In", timeout: 3)
            XCTAssertTrue(welcome.exists || loginSubmit.exists, "Logout must return to Welcome/Login screen")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
        }

        XCTContext.runActivity(named: "T1-F13-05: Delete Account removes user session/data and returns to Splash & Welcome") { _ in
            let freshApp = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(freshApp, title: E2ETabs.profile, id: E2EID.tabProfile)
            let deleteAccBtn = E2EUIFlowHelpers.element(freshApp, id: E2EID.btnDeleteAccount, labelFallback: "Delete Account")
            XCTAssertTrue(deleteAccBtn.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(deleteAccBtn, in: freshApp)
            E2EUIFlowHelpers.tapRequiredAlertButton(in: freshApp, matchingKeywords: ["Delete", "Confirm"], timeout: 3)

            let welcome = E2EUIFlowHelpers.element(freshApp, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: 6)
            XCTAssertTrue(welcome.waitForExistence(timeout: 6), "Account deletion must return to Splash & Welcome")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(freshApp, id: E2EID.tabHome, title: E2ETabs.home).exists)
        }
    }

    // MARK: - F14: State Persistence & Launch Modes (T1-F14-01 .. T1-F14-05)

    @MainActor
    func testF14_StatePersistenceAndLaunchModes() throws {
        XCTContext.runActivity(named: "T1-F14-01: --uitest-reset launches cleanly at Splash & Welcome") { _ in
            let app = E2ELaunchHelper.launchReset()
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started").exists)
        }

        XCTContext.runActivity(named: "T1-F14-02: --uitest-seeded launches directly into 5-tab Home with seeded Aarav Sharma") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Aarav"))
        }

        XCTContext.runActivity(named: "T1-F14-03: Created user profile persists across terminate + default relaunch") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Vikram Desai",
                email: "vikram.d@example.in",
                mobile: "9820012345",
                password: "Vikram@2026"
            )
            app = E2ELaunchHelper.relaunchPersistent(after: app)
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 6))
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Vikram"))
        }

        XCTContext.runActivity(named: "T1-F14-04: Created rules and simulated transactions persist across restart") { _ in
            var app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Rule Persist",
                email: "rulepersist@example.in",
                mobile: "9820012346",
                password: "Persist@2026"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "30", activate: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Persistent Chai", amount: "120", category: "Food & Dining")

            app = E2ELaunchHelper.relaunchPersistent(after: app)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            let activityText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(activityText.contains("Persistent Chai"), "Simulated transaction 'Persistent Chai' must survive restart")

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(studioText.contains("Food") && studioText.contains("30"), "Created Fixed ₹30 Food rule must survive restart")
        }

        XCTContext.runActivity(named: "T1-F14-05: Mock order and updated holdings/notifications persist across restart") { _ in
            var seededApp = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seededApp, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let ordersBeforeList = E2EUIFlowHelpers.element(seededApp, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(ordersBeforeList, in: seededApp)
            let ordersBefore = E2EUIFlowHelpers.orderCount(in: ordersBeforeList)

            E2EUIFlowHelpers.selectTab(seededApp, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let invBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seededApp, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seededApp, id: E2EID.btnReviewInvestment, labelFallback: "Review Investment"), in: seededApp)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seededApp, id: E2EID.btnConfirmMockOrder, labelFallback: "Confirm"), in: seededApp)
            let doneBtn = E2EUIFlowHelpers.buttonElement(seededApp, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.0) { doneBtn.tap() }

            seededApp = E2ELaunchHelper.relaunchPersistent(after: seededApp)
            E2EUIFlowHelpers.selectTab(seededApp, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let invAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(seededApp, id: E2EID.bucketInvestedHoldings, labelFallback: E2ECopy.bucketInvestedHoldings)
            )) ?? -1
            XCTAssertGreaterThan(invAfter, invBefore, "Updated Invested Holdings must persist across restart")

            E2EUIFlowHelpers.selectTab(seededApp, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let ordersAfterList = E2EUIFlowHelpers.element(seededApp, id: E2EID.listOrders, labelFallback: "Orders")
            _ = E2EUIFlowHelpers.scrollToElement(ordersAfterList, in: seededApp)
            XCTAssertEqual(E2EUIFlowHelpers.orderCount(in: ordersAfterList), ordersBefore + 1, "New mock order must persist across restart")

            E2EUIFlowHelpers.selectTab(seededApp, title: E2ETabs.home, id: E2EID.tabHome)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seededApp, id: E2EID.btnNotifications, labelFallback: "Notification"), in: seededApp)
            let notifText = E2EUIFlowHelpers.fullVisibleScreenText(seededApp).lowercased()
            XCTAssertTrue(notifText.contains("order") || notifText.contains("completed"), "Order notification must persist across restart")
        }
    }
}
