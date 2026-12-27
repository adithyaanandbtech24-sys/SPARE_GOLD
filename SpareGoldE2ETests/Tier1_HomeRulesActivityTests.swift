import XCTest

final class Tier1_HomeRulesActivityTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - F05: Home Dashboard & Quick Actions (T1-F05-01 .. T1-F05-05)

    @MainActor
    func testF05_HomeDashboardAndQuickActions() throws {
        let app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T1-F05-01: Greeting, avatar, and notification bell with unread badge visible") { _ in
            let homeText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(homeText.contains("Aarav"), "Seeded Home must greet Aarav")
            let notifBell = E2EUIFlowHelpers.element(app, id: E2EID.btnNotifications, labelFallback: "Notification")
            XCTAssertTrue(notifBell.waitForExistence(timeout: 3), "Notification bell button must be visible on Home")
            XCTAssertGreaterThan(E2EUIFlowHelpers.unreadBadgeCount(in: app), 0, "Seeded Home notification bell must display unread badge > 0")
        }

        XCTContext.runActivity(named: "T1-F05-02: Portfolio Overview card displays metrics and simulated label") { _ in
            let card = E2EUIFlowHelpers.element(app, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio")
            XCTAssertTrue(card.waitForExistence(timeout: 3))
            let rawText = E2EUIFlowHelpers.allTextInElement(card)
            let cardText = rawText.lowercased()
            XCTAssertGreaterThanOrEqual(E2EUIFlowHelpers.extractAllINRDecimals(from: rawText).count, 2, "Portfolio Overview must show invested & current INR values")
            XCTAssertTrue(cardText.contains("unit"), "Portfolio Overview must show ETF units")
            XCTAssertTrue(cardText.contains("simulat") || cardText.contains("historical"), "Portfolio Overview must include simulated/historical label")
            XCTAssertTrue(cardText.contains("gain") || cardText.contains("loss") || cardText.contains("%"), "Portfolio Overview must show gain/loss")
        }

        XCTContext.runActivity(named: "T1-F05-03: Pending Gold card displays amount, threshold progress, and CTA navigates") { _ in
            let card = E2EUIFlowHelpers.element(app, id: E2EID.cardPendingGold, labelFallback: "Pending Gold")
            XCTAssertTrue(card.waitForExistence(timeout: 3))
            let cardText = E2EUIFlowHelpers.allTextInElement(card)
            let pendingAmount = E2EUIFlowHelpers.extractLabeledINRDecimal(
                from: cardText,
                labelKeywords: ["Calculated", "Accumulated", "Pending"]
            ) ?? E2EUIFlowHelpers.extractINRDecimal(from: cardText)
            XCTAssertNotNil(pendingAmount, "Pending Gold card must show INR amount")
            let lower = cardText.lowercased()
            XCTAssertTrue(lower.contains("threshold") || lower.contains("target") || lower.contains("unit"), "Pending Gold card must show whole-unit target/threshold")
            let cta = E2EUIFlowHelpers.element(app, id: E2EID.btnViewPendingGold, labelFallback: "View Pending Gold")
            E2EUIFlowHelpers.tapElement(cta, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation, timeout: 4).waitForExistence(timeout: 4))
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
        }

        XCTContext.runActivity(named: "T1-F05-04: Monthly Activity card, Active Rules compact cards, and latest <= 5 transactions") { _ in
            let monthlyCard = E2EUIFlowHelpers.element(app, id: E2EID.cardMonthlyActivity, labelFallback: "Monthly Activity")
            _ = E2EUIFlowHelpers.scrollToElement(monthlyCard, in: app)
            XCTAssertTrue(monthlyCard.waitForExistence(timeout: 3))
            let monthlyRaw = E2EUIFlowHelpers.allTextInElement(monthlyCard)
            XCTAssertFalse(E2EUIFlowHelpers.extractAllINRDecimals(from: monthlyRaw).isEmpty, "Monthly Activity card must show INR spending/allocation/budget metrics")
            let screenText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(screenText.contains("active") || screenText.contains("paused"), "Home must display Active Rules compact cards")
            XCTAssertTrue(screenText.contains("recent") || screenText.contains("transaction"), "Home must display latest transactions section")
            let txRowsOnHome = app.buttons.matching(NSPredicate(format: "label CONTAINS '₹' AND NOT (identifier BEGINSWITH 'card_')")).count
            XCTAssertLessThanOrEqual(txRowsOnHome, 5, "Home must display at most 5 latest transactions")
        }

        XCTContext.runActivity(named: "T1-F05-05: Quick Actions perform their respective navigations/actions") { _ in
            let quickPause = E2EUIFlowHelpers.element(app, id: E2EID.btnQuickPauseAll, labelFallback: "Pause All")
            _ = E2EUIFlowHelpers.scrollToElement(quickPause, in: app)
            XCTAssertTrue(quickPause.waitForExistence(timeout: 3) && quickPause.isHittable, "btn_quick_pause_all must exist and be hittable")
            E2EUIFlowHelpers.tapElement(quickPause, in: app)
            let afterQuickPause = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(
                afterQuickPause.contains("paused") || afterQuickPause.contains("resume"),
                "Tapping btn_quick_pause_all must pause active rules and reflect paused/resume state"
            )

            let quickActivity = E2EUIFlowHelpers.element(app, id: E2EID.btnQuickViewActivity, labelFallback: "View Activity")
            E2EUIFlowHelpers.tapElement(quickActivity, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending", timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let quickPortfolio = E2EUIFlowHelpers.element(app, id: E2EID.btnQuickViewPortfolio, labelFallback: "View Portfolio")
            E2EUIFlowHelpers.tapElement(quickPortfolio, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.pickerTimeframe, labelFallback: "1M", timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let quickAddRule = E2EUIFlowHelpers.element(app, id: E2EID.btnQuickAddRule, labelFallback: "Add Rule")
            E2EUIFlowHelpers.tapElement(quickAddRule, in: app)
            let activateVisible = E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate", timeout: 3).waitForExistence(timeout: 3)
            let addRuleVisible = E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule", timeout: 2).waitForExistence(timeout: 2)
            XCTAssertTrue(activateVisible || addRuleVisible, "Quick Add Rule must open Rule Studio or Rule Editor")
        }
    }

    // MARK: - F06: Rule Studio (T1-F06-01 .. T1-F06-05)

    @MainActor
    func testF06_RuleStudioLifecycle() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.openRuleStudioFromHome(app)

        XCTContext.runActivity(named: "T1-F06-01: Create & activate Percentage allocation rule with live preview") { _ in
            let addBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule", timeout: 2)
            if !E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                XCTAssertTrue(addBtn.waitForExistence(timeout: 3), "Add Rule button must exist")
                E2EUIFlowHelpers.tapElement(addBtn, in: app)
            }

            let catPicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 3)
            XCTAssertTrue(catPicker.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(catPicker, in: app)
            let foodOpt = E2EUIFlowHelpers.textElement(app, containing: "Food & Dining", timeout: 3)
            XCTAssertTrue(foodOpt.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(foodOpt, in: app)

            let typePicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleType, labelFallback: "Type", timeout: 3)
            XCTAssertTrue(typePicker.waitForExistence(timeout: 3))
            let pctSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Percentage'")).firstMatch
            XCTAssertTrue(pctSeg.waitForExistence(timeout: 2))
            E2EUIFlowHelpers.tapElement(pctSeg, in: app)

            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Percent"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("5", into: valueField, in: app)

            let previewText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(previewText.contains("preview") && previewText.contains("5%"), "Rule Editor must display live pre-activation preview")

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate Rule"), in: app)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(studioText.contains("Food") && studioText.contains("5%"), "Activated percentage rule must appear with Food & 5%")
        }

        XCTContext.runActivity(named: "T1-F06-02: Create & activate Fixed per-transaction allocation rule with caps") { _ in
            E2EUIFlowHelpers.createRule(app, category: "Transport", ruleType: "Fixed", value: "25", dailyCap: "100", monthlyCap: "500", activate: true)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(studioText.contains("Transport") && studioText.contains("25"), "Activated fixed rule must appear with Transport & ₹25")
        }

        XCTContext.runActivity(named: "T1-F06-03: Create Round-up rule and verify all 8 categories exist in picker") { _ in
            let addBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule", timeout: 3)
            XCTAssertTrue(addBtn.waitForExistence(timeout: 3), "Add Rule button must exist")
            E2EUIFlowHelpers.tapElement(addBtn, in: app)

            let catPicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 3)
            XCTAssertTrue(catPicker.waitForExistence(timeout: 3), "Category picker must exist")
            E2EUIFlowHelpers.tapElement(catPicker, in: app)

            var matched = Set<String>()
            for _ in 0..<4 {
                let visible = E2EUIFlowHelpers.fullVisibleScreenText(app)
                for cat in E2ECopy.categories where visible.contains(cat) {
                    matched.insert(cat)
                }
                if matched.count == E2ECopy.categories.count { break }
                app.swipeUp()
            }
            XCTAssertEqual(matched.count, 8, "All 8 categories must exist in picker_rule_category; found: \(matched.sorted())")

            let groceries = E2EUIFlowHelpers.textElement(app, containing: "Groceries", timeout: 3)
            _ = E2EUIFlowHelpers.scrollToElement(groceries, in: app)
            XCTAssertTrue(groceries.waitForExistence(timeout: 3), "Groceries category must be selectable")
            E2EUIFlowHelpers.tapElement(groceries, in: app)

            let typePicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleType, labelFallback: "Type", timeout: 3)
            XCTAssertTrue(typePicker.waitForExistence(timeout: 3))
            let roundSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Round'")).firstMatch
            XCTAssertTrue(roundSeg.waitForExistence(timeout: 2), "Round-up option must exist in rule type picker")
            E2EUIFlowHelpers.tapElement(roundSeg, in: app)

            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 1.5)
            if valueField.waitForExistence(timeout: 1.5) {
                E2EUIFlowHelpers.typeText("50", into: valueField, in: app)
            } else {
                let denom50 = E2EUIFlowHelpers.buttonElement(app, labelContains: "50", timeout: 3)
                XCTAssertTrue(denom50.waitForExistence(timeout: 3), "Round-up ₹50 denomination button must exist")
                E2EUIFlowHelpers.tapElement(denom50, in: app)
            }

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate Rule"), in: app)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(studioText.contains("Groceries") && studioText.contains("50"), "Activated round-up rule must appear with Groceries & 50")
        }

        XCTContext.runActivity(named: "T1-F06-04: Save rule as Draft, then edit, pause, resume, and delete") { _ in
            E2EUIFlowHelpers.createRule(app, category: "Entertainment", ruleType: "Fixed", value: "15", activate: false)
            let draftText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(draftText.contains("Entertainment") && draftText.lowercased().contains("draft"), "Saved rule must show Entertainment & Draft status")

            let editBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Edit", timeout: 3)
            XCTAssertTrue(editBtn.waitForExistence(timeout: 3), "Edit button must exist for rule")
            E2EUIFlowHelpers.tapElement(editBtn, in: app)

            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3), "Rule value field must exist in Edit sheet")
            E2EUIFlowHelpers.typeText("20", into: valueField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate"), in: app)

            let editedText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(editedText.contains("Entertainment") && editedText.contains("20"), "Edited rule must reflect ₹20")

            let pauseBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Pause", excludeContains: "All", timeout: 3)
            XCTAssertTrue(pauseBtn.waitForExistence(timeout: 3), "Individual rule Pause button must exist")
            E2EUIFlowHelpers.tapElement(pauseBtn, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("paused"), "Pausing rule must show Paused state")

            let resumeBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Resume", excludeContains: "All", timeout: 3)
            XCTAssertTrue(resumeBtn.waitForExistence(timeout: 3), "Individual rule Resume button must exist")
            E2EUIFlowHelpers.tapElement(resumeBtn, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased().contains("active"), "Resuming rule must show Active state")

            let deleteBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Delete", timeout: 3)
            XCTAssertTrue(deleteBtn.waitForExistence(timeout: 3), "Delete button must exist for rule")
            E2EUIFlowHelpers.tapElement(deleteBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            let afterDeleteText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertFalse(afterDeleteText.contains("Entertainment") && afterDeleteText.contains("20"), "Deleted Entertainment ₹20 rule must be removed")
        }

        XCTContext.runActivity(named: "T1-F06-05: Global Pause All Rules pauses all active rules") { _ in
            let pauseAll = E2EUIFlowHelpers.element(app, id: E2EID.btnPauseAllRules, labelFallback: "Pause All")
            XCTAssertTrue(pauseAll.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(pauseAll, in: app)
            let studioText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(studioText.contains("paused"), "Global Pause All Rules must reflect paused status")
            XCTAssertTrue(E2EUIFlowHelpers.buttonElement(app, labelContains: "Resume", timeout: 3).exists, "Resume control must appear after Pause All")
        }
    }

    // MARK: - F07: Activity Feed & Transaction Detail (T1-F07-01 .. T1-F07-05)

    @MainActor
    func testF07_ActivityFeedAndTransactionDetail() throws {
        let app = E2ELaunchHelper.launchSeeded()
        E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)

        XCTContext.runActivity(named: "T1-F07-01: Top summary displays total spending, eligible spending, and allocations") { _ in
            let summary = E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending")
            XCTAssertTrue(summary.waitForExistence(timeout: 3))
            let summaryText = E2EUIFlowHelpers.allTextInElement(summary)
            XCTAssertGreaterThanOrEqual(E2EUIFlowHelpers.extractAllINRDecimals(from: summaryText).count, 3, "Activity summary must show total spending, eligible spending, and calculated allocations")
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions").waitForExistence(timeout: 3))
        }

        XCTContext.runActivity(named: "T1-F07-02: Filter transactions by category chip, date range, and status") { _ in
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            XCTAssertTrue(list.waitForExistence(timeout: 3), "list_transactions must exist before filtering")
            let countRows: (XCUIElement) -> Int = { container in
                if container.cells.count > 0 {
                    return container.cells.count
                }
                if container.buttons.count > 0 {
                    return container.buttons.count
                }
                return container.staticTexts.matching(NSPredicate(format: "label CONTAINS '₹'")).count
            }
            let baselineCount = countRows(list)
            XCTAssertGreaterThan(baselineCount, 0, "Seeded Activity feed must have baseline transactions")
            let baselineText = E2EUIFlowHelpers.allTextInElement(list)

            let resetAllFilterChips = {
                let allChips = app.buttons.matching(
                    NSPredicate(format: "label == 'All' OR label CONTAINS[c] 'All Categories' OR label CONTAINS[c] 'All Status' OR label CONTAINS[c] 'All Time' OR label CONTAINS[c] 'All Dates'")
                )
                XCTAssertGreaterThanOrEqual(allChips.count, 1, "All filter reset chip must exist")
                for idx in 0..<allChips.count {
                    E2EUIFlowHelpers.tapElement(allChips.element(boundBy: idx), in: app)
                }
            }

            let foodChip = E2EUIFlowHelpers.buttonElement(app, labelContains: "Food", timeout: 3)
            XCTAssertTrue(foodChip.waitForExistence(timeout: 3), "Food category filter chip must exist")
            E2EUIFlowHelpers.tapElement(foodChip, in: app)
            let afterFoodCount = countRows(list)
            let afterFoodText = E2EUIFlowHelpers.allTextInElement(list)
            XCTAssertTrue(
                afterFoodCount < baselineCount || afterFoodText != baselineText,
                "Category chip filter must filter Activity list"
            )

            // Reset category filter back to baseline before testing status filter
            resetAllFilterChips()
            XCTAssertTrue(list.waitForExistence(timeout: 3))
            XCTAssertGreaterThanOrEqual(countRows(list), baselineCount, "Resetting category filter must restore baseline transaction count")

            let statusChip = app.buttons.matching(
                NSPredicate(format: "(label CONTAINS[c] 'Allocated' OR label CONTAINS[c] 'Settled' OR label CONTAINS[c] 'Pending' OR label CONTAINS[c] 'Reversed') AND NOT (label CONTAINS[c] 'Pending Gold')")
            ).firstMatch
            XCTAssertTrue(statusChip.waitForExistence(timeout: 3), "Allocation status filter chip must exist")
            E2EUIFlowHelpers.tapElement(statusChip, in: app)
            let afterStatusCount = countRows(list)
            let afterStatusText = E2EUIFlowHelpers.allTextInElement(list)
            XCTAssertFalse(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("NaN"), "Filtered Activity must render without NaN")
            XCTAssertTrue(
                afterStatusCount < baselineCount || afterStatusText != baselineText,
                "Status chip filter must filter Activity list"
            )

            // Reset status filter before testing date range filter
            resetAllFilterChips()

            let dateFilter = app.buttons.matching(
                NSPredicate(format: "identifier CONTAINS[c] 'date' OR label CONTAINS[c] '7D' OR label CONTAINS[c] '30D' OR label CONTAINS[c] 'This Month' OR label CONTAINS[c] 'Today' OR label CONTAINS[c] 'Date' OR label CONTAINS[c] 'Week'")
            ).firstMatch
            XCTAssertTrue(dateFilter.waitForExistence(timeout: 3), "Date range filter control must exist in Activity Feed")
            E2EUIFlowHelpers.tapElement(dateFilter, in: app)
            var didSelectDateMenuOption = false
            let menuOption = app.buttons.matching(
                NSPredicate(format: "label CONTAINS[c] 'Last 30' OR label CONTAINS[c] 'This Month' OR label CONTAINS[c] '7 Days' OR label CONTAINS[c] 'Today'")
            ).firstMatch
            if menuOption.waitForExistence(timeout: 1.0) && menuOption.label != dateFilter.label {
                E2EUIFlowHelpers.tapElement(menuOption, in: app)
                didSelectDateMenuOption = true
            }
            XCTAssertFalse(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("NaN"), "Date-filtered Activity must render without NaN")

            resetAllFilterChips()
            if didSelectDateMenuOption {
                let topAllTime = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'All Time' OR label CONTAINS[c] 'All Dates'")).firstMatch
                if !topAllTime.waitForExistence(timeout: 0.5) {
                    let currentDateBtn = app.buttons.matching(
                        NSPredicate(format: "identifier CONTAINS[c] 'date' OR label CONTAINS[c] '7 Days' OR label CONTAINS[c] 'This Month' OR label CONTAINS[c] 'Last 30' OR label CONTAINS[c] 'Today' OR label CONTAINS[c] 'Date'")
                    ).firstMatch
                    if currentDateBtn.waitForExistence(timeout: 1.0) {
                        E2EUIFlowHelpers.tapElement(currentDateBtn, in: app)
                        let resetOpt = app.buttons.matching(
                            NSPredicate(format: "label CONTAINS[c] 'All Time' OR label CONTAINS[c] 'All Dates' OR label == 'All'")
                        ).firstMatch
                        if resetOpt.waitForExistence(timeout: 1.0) {
                            E2EUIFlowHelpers.tapElement(resetOpt, in: app)
                        }
                    }
                }
            }
            XCTAssertTrue(list.waitForExistence(timeout: 3))
            XCTAssertGreaterThanOrEqual(countRows(list), baselineCount, "Resetting all filters must restore full transaction count")
            let summaryText = E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending"))
            XCTAssertFalse(E2EUIFlowHelpers.extractAllINRDecimals(from: summaryText).isEmpty)
        }

        XCTContext.runActivity(named: "T1-F07-03: Trigger simulated transaction and verify it appears in feed") { _ in
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Blue Tokai Coffee", amount: "240", category: "Food & Dining")
            let afterText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(afterText.contains("Blue Tokai"), "Simulated transaction 'Blue Tokai Coffee' must appear in feed")
        }

        XCTContext.runActivity(named: "T1-F07-04: Tap transaction to inspect detail metadata and source") { _ in
            let list = E2EUIFlowHelpers.element(app, id: E2EID.listTransactions, labelFallback: "Transactions")
            let row = E2EUIFlowHelpers.listRowElement(in: list, containing: "Blue Tokai", timeout: 3)
            XCTAssertTrue(row.waitForExistence(timeout: 3), "Simulated transaction row must exist in list_transactions")
            E2EUIFlowHelpers.tapElement(row, in: app)

            let detailText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(detailText.contains("blue tokai"), "Detail must show merchant name")
            XCTAssertTrue(detailText.contains("₹"), "Detail must show INR amount")
            XCTAssertTrue(detailText.contains("simulat") || detailText.contains("connected"), "Detail must show source (Simulated/Connected)")
            XCTAssertTrue(detailText.contains("rule") || detailText.contains("formula"), "Detail must show applied rule / calculation formula")
            XCTAssertTrue(detailText.contains("status"), "Detail must show status")
            XCTAssertTrue(detailText.contains("ref"), "Detail must show transaction reference")
            XCTAssertTrue(detailText.contains("202") || detailText.contains(":") || detailText.contains("time"), "Detail must show timestamp")
        }

        XCTContext.runActivity(named: "T1-F07-05: Detail actions confirm/correct category, report incorrect, and show history") { _ in
            let correctBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnCorrectCategory, labelFallback: "Correct Category", timeout: 3)
            XCTAssertTrue(correctBtn.waitForExistence(timeout: 3), "btn_correct_category must exist in Transaction Detail")
            E2EUIFlowHelpers.tapElement(correctBtn, in: app)
            let groceriesOpt = E2EUIFlowHelpers.textElement(app, containing: "Groceries", timeout: 3)
            XCTAssertTrue(groceriesOpt.waitForExistence(timeout: 3), "Groceries category option must exist")
            E2EUIFlowHelpers.tapElement(groceriesOpt, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Groceries"), "Corrected category must reflect in Detail")

            let reportBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnReportIncorrect, labelFallback: "Report", timeout: 3)
            XCTAssertTrue(reportBtn.waitForExistence(timeout: 3), "btn_report_incorrect must exist in Transaction Detail")
            E2EUIFlowHelpers.tapElement(reportBtn, in: app)
            let detailText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(detailText.contains("report") || detailText.contains("flag") || detailText.contains("incorrect"), "Reporting must record flagged/reported state")
            XCTAssertTrue(detailText.contains("history") || detailText.contains("allocation"), "Transaction Detail must display allocation history")
        }
    }

    // MARK: - F08: Deterministic Allocation Guardrails E2E (T1-F08-01 .. T1-F08-05)

    @MainActor
    func testF08_DeterministicAllocationGuardrails() throws {
        XCTContext.runActivity(named: "T1-F08-01: Eligible simulated transaction produces accurate Decimal allocation in Activity & Pending Gold") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Meera Krishnan",
                email: "meera.k@example.in",
                mobile: "9898989898",
                password: "Meera@2026",
                monthlyBudget: "5000",
                cashBuffer: "1000",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "10", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Swiggy", amount: "350", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let amount = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucket)) ?? -1
            XCTAssertEqual(amount, Decimal(35), "10% of ₹350 must allocate exact ₹35")
        }

        XCTContext.runActivity(named: "T1-F08-02: Daily allocation limit clamps/blocks excess allocation") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Karan Joshi",
                email: "karan.j@example.in",
                mobile: "9765432100",
                password: "Karan@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "50"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "40", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Cafe 1", amount: "300", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Cafe 2", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let total = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucket)) ?? -1
            XCTAssertEqual(total, Decimal(50), "40 + 10 clamped at daily limit ₹50 must equal exact ₹50")
        }

        XCTContext.runActivity(named: "T1-F08-03: Monthly budget stops/clamps allocations once exhausted") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Neha Gupta",
                email: "neha.g@example.in",
                mobile: "9711111111",
                password: "Neha@2026",
                monthlyBudget: "60",
                cashBuffer: "100",
                dailyLimit: "60"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Groceries", ruleType: "Fixed", value: "40", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "BigBasket 1", amount: "500", category: "Groceries")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "BigBasket 2", amount: "500", category: "Groceries")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucket = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let total = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucket)) ?? -1
            XCTAssertEqual(total, Decimal(60), "40 + 20 clamped at monthly budget ₹60 must equal exact ₹60")
        }

        XCTContext.runActivity(named: "T1-F08-04: Refund/reversal reduces net Pending Gold while keeping original history intact") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Ritu Sen",
                email: "ritu.s@example.in",
                mobile: "9722222222",
                password: "Ritu@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Percentage", value: "10", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Zomato Order", amount: "500", category: "Food & Dining", reference: "REF-101")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucketBefore = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let amountBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucketBefore)) ?? -1
            XCTAssertEqual(amountBefore, Decimal(50), "Initial ₹500 spend at 10% must allocate ₹50")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Zomato Refund", amount: "500", category: "Food & Dining", reference: "REF-101-REV", isRefund: true)
            let activityText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(activityText.contains("Zomato Order"), "Original purchase must remain intact in Activity history")
            XCTAssertTrue(activityText.contains("Zomato Refund") || activityText.lowercased().contains("revers"), "Refund/reversal entry must appear in Activity")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let bucketAfter = E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            let amountAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(bucketAfter)) ?? -1
            XCTAssertLessThan(amountAfter, amountBefore, "Refund must strictly reduce net Pending Gold")
            XCTAssertEqual(amountAfter, Decimal(0), "Full reversal of ₹50 allocation must leave ₹0 Pending Gold")
        }

        XCTContext.runActivity(named: "T1-F08-05: Paused rule generates zero allocation for matching transactions") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Tarun Gill",
                email: "tarun.g@example.in",
                mobile: "9733333333",
                password: "Tarun@2026",
                monthlyBudget: "5000",
                cashBuffer: "500",
                dailyLimit: "500"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "30", activate: true)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Coffee 1", amount: "200", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let before = E2EUIFlowHelpers.extractINRDecimal(
                from: E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation))
            ) ?? -1
            XCTAssertEqual(before, Decimal(30), "Baseline allocation must be ₹30 before pausing")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Paused Test Merchant", amount: "450", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let after = E2EUIFlowHelpers.extractINRDecimal(
                from: E2EUIFlowHelpers.allTextInElement(E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation))
            ) ?? -1
            XCTAssertEqual(after, before, "Paused rules must generate ₹0 new allocation")
            XCTAssertEqual(after, Decimal(30))
        }
    }
}
