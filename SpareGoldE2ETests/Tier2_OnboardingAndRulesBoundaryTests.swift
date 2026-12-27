import XCTest

final class Tier2_OnboardingAndRulesBoundaryTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - F01 Boundaries (T2-F01-01 .. T2-F01-05)

    @MainActor
    func testF01_SplashAndWelcomeBoundaries() throws {
        var app = E2ELaunchHelper.launchReset()

        XCTContext.runActivity(named: "T2-F01-01: Rapid back-and-forth navigation between Welcome, Get Started, and Already Have Account") { _ in
            for _ in 0..<2 {
                E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)
                XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"], timeout: 3).waitForExistence(timeout: 3))
                E2EUIFlowHelpers.popBack(in: app)

                E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnAlreadyHaveAccount, labelFallback: "Already Have an Account"), in: app)
                XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In", timeout: 3).waitForExistence(timeout: 3))
                E2EUIFlowHelpers.popBack(in: app)
            }
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started").waitForExistence(timeout: 3))
        }

        XCTContext.runActivity(named: "T2-F01-03: Welcome screen layout fits without clipping on iPhone viewport") { _ in
            let getStarted = E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started")
            let alreadyHave = E2EUIFlowHelpers.element(app, id: E2EID.btnAlreadyHaveAccount, labelFallback: "Already Have an Account")
            XCTAssertTrue(getStarted.isHittable)
            XCTAssertTrue(alreadyHave.isHittable)
            XCTAssertGreaterThan(getStarted.frame.height, 20)
            XCTAssertGreaterThan(alreadyHave.frame.height, 20)
        }

        XCTContext.runActivity(named: "T2-F01-04: Rapid double tap on Get Started does not push duplicate onboarding screens") { _ in
            let getStarted = E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started")
            getStarted.doubleTap()
            XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"], timeout: 3).waitForExistence(timeout: 3))
            E2EUIFlowHelpers.popBack(in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started", timeout: 3).waitForExistence(timeout: 3))
        }

        XCTContext.runActivity(named: "T2-F01-05: Unknown-account login submission handled gracefully without crash") { _ in
            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "unknown@example.in", password: "WrongPassword1!")
            let stillOnLogin = E2EUIFlowHelpers.element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In", timeout: 3).exists
            XCTAssertTrue(stillOnLogin, "Unknown account login must stay on login screen")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
            XCTAssertTrue(E2EUIFlowHelpers.hasValidationErrorText(in: app), "Unknown account login must surface an error message")
        }

        XCTContext.runActivity(named: "T2-F01-02: Re-launching with --uitest-reset after active session wipes state") { _ in
            app = E2ELaunchHelper.launchSeeded()
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
            app = E2ELaunchHelper.launchReset()
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started").exists)
        }
    }

    // MARK: - F02 Boundaries (T2-F02-01 .. T2-F02-05)

    @MainActor
    func testF02_AccountCreationAndOTPBoundaries() throws {
        let app = E2ELaunchHelper.launchReset()
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)

        let createBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account")

        XCTContext.runActivity(named: "T2-F02-01: Empty fields or whitespace-only full name rejected") { _ in
            E2EUIFlowHelpers.typeText("   ", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: app)
            E2EUIFlowHelpers.typeText("valid@example.in", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
            E2EUIFlowHelpers.typeText("9876543210", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
            E2EUIFlowHelpers.typeText("Strong@123", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(createBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 1.0).exists)
            XCTAssertTrue(!createBtn.isEnabled || E2EUIFlowHelpers.hasValidationErrorText(in: app))
        }

        XCTContext.runActivity(named: "T2-F02-02: Invalid email formats rejected") { _ in
            E2EUIFlowHelpers.typeText("Valid User", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: app)
            for badEmail in ["abc", "a@b", "@domain.com"] {
                E2EUIFlowHelpers.typeText(badEmail, into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
                E2EUIFlowHelpers.submitExpectingValidationRejection(createBtn, in: app)
                XCTAssertFalse(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 1.0).exists, "Invalid email \(badEmail) must be rejected")
                XCTAssertTrue(!createBtn.isEnabled || E2EUIFlowHelpers.hasValidationErrorText(in: app))
            }
        }

        XCTContext.runActivity(named: "T2-F02-03: Invalid Indian mobile numbers rejected") { _ in
            E2EUIFlowHelpers.typeText("valid.user@example.in", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
            for badMobile in ["98765", "98765432101", "1234567890", "abcdefghij"] {
                E2EUIFlowHelpers.typeText(badMobile, into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
                E2EUIFlowHelpers.submitExpectingValidationRejection(createBtn, in: app)
                XCTAssertFalse(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 1.0).exists, "Invalid mobile \(badMobile) must be rejected")
                XCTAssertTrue(!createBtn.isEnabled || E2EUIFlowHelpers.hasValidationErrorText(in: app))
            }
        }

        XCTContext.runActivity(named: "T2-F02-04: Weak password or unchecked Terms prevents account creation") { _ in
            E2EUIFlowHelpers.typeText("9876543210", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
            E2EUIFlowHelpers.typeText("123", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(createBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 1.0).exists)

            E2EUIFlowHelpers.typeText("Strong@123", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: false, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(createBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 1.0).exists)
        }

        XCTContext.runActivity(named: "T2-F02-05: Invalid simulated OTP rejected and wrong login password rejected") { _ in
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: app)
            E2EUIFlowHelpers.tapElement(createBtn, in: app)
            let otpField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 4)
            XCTAssertTrue(otpField.waitForExistence(timeout: 4))

            let verifyBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnVerifyOTP, labelFallback: "Verify")
            E2EUIFlowHelpers.submitExpectingValidationRejection(verifyBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge"], timeout: 1.0).exists)

            E2EUIFlowHelpers.typeText("000", into: otpField, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(verifyBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge"], timeout: 1.0).exists)
            XCTAssertTrue(!verifyBtn.isEnabled || E2EUIFlowHelpers.hasValidationErrorText(in: app))

            E2EUIFlowHelpers.typeText("123456", into: otpField, in: app)
            E2EUIFlowHelpers.tapElement(verifyBtn, in: app)
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge"]), desiredOn: true, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnContinueIntro, labelFallback: "Continue"), in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnLogout, labelFallback: "Log Out"), in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Log Out", "Confirm"])

            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "valid.user@example.in", password: "WrongPass!99")
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 2))
            XCTAssertTrue(E2EUIFlowHelpers.hasValidationErrorText(in: app), "Wrong login password must display error message")
        }
    }

    // MARK: - F03 Boundaries (T2-F03-01 .. T2-F03-05)

    @MainActor
    func testF03_IntroAndPreferencesBoundaries() throws {
        let app = E2ELaunchHelper.launchReset()
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)
        E2EUIFlowHelpers.typeText("Simran Kaur", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: app)
        E2EUIFlowHelpers.typeText("simran.k@example.in", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
        E2EUIFlowHelpers.typeText("9876501234", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
        E2EUIFlowHelpers.typeText("Simran@2026", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
        E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: app)
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account"), in: app)
        E2EUIFlowHelpers.typeText("123456", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"]), in: app)
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnVerifyOTP, labelFallback: "Verify"), in: app)

        let riskToggle = E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge", "risk"])
        let continueBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnContinueIntro, labelFallback: "Continue")

        XCTContext.runActivity(named: "T2-F03-01: btn_continue_intro blocked until toggle_risk_ack acknowledged") { _ in
            XCTAssertTrue(continueBtn.waitForExistence(timeout: 3))
            XCTAssertFalse(continueBtn.isEnabled, "Continue must be disabled before risk acknowledgement")
        }

        XCTContext.runActivity(named: "T2-F03-02: Toggling toggle_risk_ack on then off re-blocks progression") { _ in
            E2EUIFlowHelpers.toggleSwitch(riskToggle, desiredOn: true, in: app)
            XCTAssertTrue(continueBtn.isEnabled)
            E2EUIFlowHelpers.toggleSwitch(riskToggle, desiredOn: false, in: app)
            XCTAssertFalse(continueBtn.isEnabled)
            E2EUIFlowHelpers.toggleSwitch(riskToggle, desiredOn: true, in: app)
            E2EUIFlowHelpers.tapElement(continueBtn, in: app)
        }

        let saveBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save")
        XCTAssertTrue(saveBtn.waitForExistence(timeout: 4))
        let budgetField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
        let bufferField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.cashBufferID, labelKeywords: E2EFieldHints.cashBufferKeywords, timeout: 3)
        let dailyField = E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.dailyLimitID, labelKeywords: E2EFieldHints.dailyLimitKeywords, timeout: 3)

        XCTContext.runActivity(named: "T2-F03-03: Zero or negative budget / daily limit / cash buffer rejected") { _ in
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist")
            XCTAssertTrue(bufferField.waitForExistence(timeout: 3), "Cash buffer field must exist")
            XCTAssertTrue(dailyField.waitForExistence(timeout: 3), "Daily limit field must exist")

            for invalidBudget in ["0", "-100"] {
                E2EUIFlowHelpers.typeText(invalidBudget, into: budgetField, in: app)
                E2EUIFlowHelpers.submitExpectingValidationRejection(saveBtn, in: app)
                XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
            }

            E2EUIFlowHelpers.typeText("3000", into: budgetField, in: app)
            E2EUIFlowHelpers.typeText("0", into: dailyField, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(saveBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)

            E2EUIFlowHelpers.typeText("300", into: dailyField, in: app)
            E2EUIFlowHelpers.typeText("-500", into: bufferField, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(saveBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
        }

        XCTContext.runActivity(named: "T2-F03-04: Daily limit exceeding monthly budget shows validation error") { _ in
            E2EUIFlowHelpers.typeText("1000", into: budgetField, in: app)
            E2EUIFlowHelpers.typeText("500", into: bufferField, in: app)
            E2EUIFlowHelpers.typeText("5000", into: dailyField, in: app)
            E2EUIFlowHelpers.submitExpectingValidationRejection(saveBtn, in: app)
            XCTAssertFalse(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).exists)
            XCTAssertTrue(!saveBtn.isEnabled || E2EUIFlowHelpers.hasValidationErrorText(in: app))
        }

        XCTContext.runActivity(named: "T2-F03-05: Large boundary Decimal budget (100000) saves cleanly") { _ in
            E2EUIFlowHelpers.typeText("100000", into: budgetField, in: app)
            E2EUIFlowHelpers.typeText("2000", into: bufferField, in: app)
            E2EUIFlowHelpers.typeText("5000", into: dailyField, in: app)
            E2EUIFlowHelpers.tapElement(saveBtn, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).waitForExistence(timeout: 6))

            let monthlyCard = E2EUIFlowHelpers.element(app, id: E2EID.cardMonthlyActivity, labelFallback: "Monthly Activity")
            _ = E2EUIFlowHelpers.scrollToElement(monthlyCard, in: app)
            let cardText = E2EUIFlowHelpers.allTextInElement(monthlyCard)
            XCTAssertTrue(
                cardText.contains("1,00,000") || cardText.contains("100,000") || cardText.contains("100000"),
                "Large Decimal budget ₹1,00,000 must save without rounding drift"
            )
        }
    }

    // MARK: - F04 Boundaries (T2-F04-01 .. T2-F04-05)

    @MainActor
    func testF04_NavigationAndComplianceBoundaries() throws {
        let app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T2-F04-05: Tab labels remain exact across all 5 tabs") { _ in
            for (title, id) in zip(E2ETabs.allTitles, E2ETabs.allIDs) {
                let tab = E2EUIFlowHelpers.tabButton(app, id: id, title: title)
                XCTAssertTrue(tab.waitForExistence(timeout: 3))
                XCTAssertEqual(tab.label, title)
            }
        }

        XCTContext.runActivity(named: "T2-F04-01: Repeatedly tapping currently selected tab keeps root view stable") { _ in
            let homeTab = E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
            for _ in 0..<4 { homeTab.tap() }
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio").exists)
        }

        XCTContext.runActivity(named: "T2-F04-02: Deep navigation and tab switching preserves clean state") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let disclosures = E2EUIFlowHelpers.textElement(app, containing: "Disclosure")
            _ = E2EUIFlowHelpers.scrollToElement(disclosures, in: app)
            XCTAssertTrue(disclosures.waitForExistence(timeout: 3), "Disclosures row must exist in Profile")
            E2EUIFlowHelpers.tapElement(disclosures, in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending").waitForExistence(timeout: 3))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T2-F04-03: Disclosures view lists all required non-misrepresentation statements") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let disclosures = E2EUIFlowHelpers.textElement(app, containing: "Disclosure")
            _ = E2EUIFlowHelpers.scrollToElement(disclosures, in: app)
            XCTAssertTrue(disclosures.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(disclosures, in: app)

            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("simulat"), "Disclosures must mention simulated data")
            XCTAssertTrue(text.contains("not guaranteed") || text.contains("no guarantee"), "Disclosures must state returns are not guaranteed")
            XCTAssertTrue(text.contains("not owned gold") || text.contains("not own"), "Disclosures must state allocations are not owned gold")
            XCTAssertTrue(text.contains("not cash") || text.contains("cash held"), "Disclosures must state allocations are not cash held")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: text, context: "Disclosures view")
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T2-F04-04: Empty state after deleting simulated data renders cleanly across all 5 tabs") { _ in
            let deleteSim = E2EUIFlowHelpers.element(app, id: E2EID.btnDeleteSimulatedData, labelFallback: "Delete Simulated")
            XCTAssertTrue(deleteSim.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(deleteSim, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])

            for (title, id) in zip(E2ETabs.allTitles, E2ETabs.allIDs) {
                E2EUIFlowHelpers.selectTab(app, title: title, id: id)
                let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
                XCTAssertFalse(text.lowercased().contains("nan"), "Tab \(title) must never display NaN")
                XCTAssertFalse(text.contains("nil"), "Tab \(title) must never display nil")
            }
        }
    }

    // MARK: - F05 Boundaries (T2-F05-01 .. T2-F05-05)

    @MainActor
    func testF05_HomeDashboardBoundaries() throws {
        XCTContext.runActivity(named: "T2-F05-01: Fresh onboarded user Home shows ₹0.00 / empty states without NaN") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Arjun Rao",
                email: "arjun.rao@example.in",
                mobile: "9845012345",
                password: "Arjun@2026"
            )
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertFalse(text.lowercased().contains("nan") || text.contains("nil"))
            XCTAssertTrue(text.contains("₹0"), "Fresh onboarded Home must show ₹0 balances")
        }

        XCTContext.runActivity(named: "T2-F05-02: Home shows at most 5 latest transactions even when >5 exist") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(seeded, merchant: "Extra Tx 6", amount: "110", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(seeded, merchant: "Extra Tx 7", amount: "120", category: "Food & Dining")
            E2EUIFlowHelpers.selectTab(seeded, title: E2ETabs.home, id: E2EID.tabHome)

            let recentHeader = E2EUIFlowHelpers.textElement(seeded, containing: "Recent", timeout: 3)
            _ = E2EUIFlowHelpers.scrollToElement(recentHeader, in: seeded)
            let homeText = E2EUIFlowHelpers.fullVisibleScreenText(seeded)
            XCTAssertTrue(homeText.contains("Extra Tx 7") && homeText.contains("Extra Tx 6"), "Latest simulated transactions must appear on Home")
            let txRowsOnHome = seeded.buttons.matching(NSPredicate(format: "label CONTAINS '₹' AND NOT (identifier BEGINSWITH 'card_')")).count
            XCTAssertLessThanOrEqual(txRowsOnHome, 5, "Home must display at most 5 latest transactions")
        }

        XCTContext.runActivity(named: "T2-F05-03: btn_quick_pause_all pauses all rules from Home") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            let quickPause = E2EUIFlowHelpers.element(seeded, id: E2EID.btnQuickPauseAll, labelFallback: "Pause All")
            E2EUIFlowHelpers.tapElement(quickPause, in: seeded)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(seeded).lowercased()
            XCTAssertTrue(text.contains("paused"), "Home Active Rules compact cards must reflect Paused state")
        }

        XCTContext.runActivity(named: "T2-F05-04: Monthly Activity utilisation bar clamps gracefully at 100%") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(
                app,
                fullName: "Util Clamp",
                email: "utilclamp@example.in",
                mobile: "9845099887",
                password: "Util@2026",
                monthlyBudget: "100",
                cashBuffer: "100",
                dailyLimit: "100"
            )
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            E2EUIFlowHelpers.createRule(app, category: "Food & Dining", ruleType: "Fixed", value: "60", activate: true)
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Overspend 1", amount: "500", category: "Food & Dining")
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Overspend 2", amount: "500", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            let monthlyCard = E2EUIFlowHelpers.element(app, id: E2EID.cardMonthlyActivity, labelFallback: "Monthly Activity")
            _ = E2EUIFlowHelpers.scrollToElement(monthlyCard, in: app)
            XCTAssertTrue(monthlyCard.waitForExistence(timeout: 3))
            let pct = E2EUIFlowHelpers.extractPercentageDecimal(from: E2EUIFlowHelpers.allTextInElement(monthlyCard))
            XCTAssertEqual(pct, Decimal(100), "Monthly Activity utilisation must clamp at exactly 100%")
        }

        XCTContext.runActivity(named: "T2-F05-05: Notification unread badge clears when notifications cleared") { _ in
            let seeded = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(seeded, id: E2EID.btnNotifications, labelFallback: "Notification"), in: seeded)
            let clearBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Clear", timeout: 3)
            XCTAssertTrue(clearBtn.waitForExistence(timeout: 3), "Clear button must exist in Notification Centre")
            E2EUIFlowHelpers.tapElement(clearBtn, in: seeded)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: seeded, matchingKeywords: ["Clear", "Confirm"])

            let doneBtn = E2EUIFlowHelpers.buttonElement(seeded, labelContains: "Done", timeout: 2)
            if doneBtn.waitForExistence(timeout: 1.5) {
                doneBtn.tap()
            } else {
                E2EUIFlowHelpers.popBack(in: seeded)
            }
            XCTAssertTrue(E2EUIFlowHelpers.element(seeded, id: E2EID.btnNotifications, labelFallback: "Notification").waitForExistence(timeout: 3))
            XCTAssertEqual(E2EUIFlowHelpers.unreadBadgeCount(in: seeded), 0, "Unread badge must clear to 0 after clearing all notifications")
        }
    }

    // MARK: - F06 Boundaries (T2-F06-01 .. T2-F06-05)

    @MainActor
    func testF06_RuleStudioBoundaries() throws {
        XCTContext.runActivity(named: "T2-F06-01: Zero, negative, or >100% rule values rejected") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            if !E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                let addBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule", timeout: 3)
                XCTAssertTrue(addBtn.waitForExistence(timeout: 3))
                E2EUIFlowHelpers.tapElement(addBtn, in: app)
            }

            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Percent", "Amount"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3), "Rule value field must exist")
            let activateBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate")

            for invalid in ["0", "-5", "150"] {
                E2EUIFlowHelpers.typeText(invalid, into: valueField, in: app)
                E2EUIFlowHelpers.submitExpectingValidationRejection(activateBtn, in: app)
                XCTAssertTrue(valueField.exists, "Invalid rule value '\(invalid)' must keep Rule Editor open with error")
            }
        }

        XCTContext.runActivity(named: "T2-F06-02: Decimal percentage (2.5%) accepted and shown in preview") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            if !E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule"), in: app)
            }
            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Percent"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("2.5", into: valueField, in: app)
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertTrue(text.contains("2.5%"), "Pre-activation preview must accurately display 2.5%")
        }

        XCTContext.runActivity(named: "T2-F06-03: Pre-activation preview updates across Percentage, Fixed, and Round-Up") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            if !E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule"), in: app)
            }
            let typePicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleType, labelFallback: "Type")
            XCTAssertTrue(typePicker.waitForExistence(timeout: 3))

            let fixedSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Fixed'")).firstMatch
            XCTAssertTrue(fixedSeg.waitForExistence(timeout: 2))
            E2EUIFlowHelpers.tapElement(fixedSeg, in: app)
            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("35", into: valueField, in: app)
            let fixedPreview = E2EUIFlowHelpers.fullVisibleScreenText(app)

            let roundSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Round'")).firstMatch
            XCTAssertTrue(roundSeg.waitForExistence(timeout: 2))
            E2EUIFlowHelpers.tapElement(roundSeg, in: app)
            let roundText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            for denom in E2ECopy.roundUpDenominations {
                XCTAssertTrue(roundText.contains(denom), "Round-up options must expose ₹\(denom)")
            }

            let pctSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Percentage'")).firstMatch
            XCTAssertTrue(pctSeg.waitForExistence(timeout: 2))
            E2EUIFlowHelpers.tapElement(pctSeg, in: app)
            let pctValueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Percent"], timeout: 3)
            XCTAssertTrue(pctValueField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("5", into: pctValueField, in: app)
            let pctPreview = E2EUIFlowHelpers.fullVisibleScreenText(app)

            XCTAssertNotEqual(fixedPreview, roundText, "Pre-activation preview must update when switching Fixed -> Round-Up")
            XCTAssertNotEqual(roundText, pctPreview, "Pre-activation preview must update when switching Round-Up -> Percentage")
        }

        XCTContext.runActivity(named: "T2-F06-04: Category exclusion prevents rule from allocating for excluded category") { _ in
            let app = E2ELaunchHelper.launchReset()
            E2EUIFlowHelpers.completeOnboarding(app, fullName: "Exclude User", email: "exclude@example.in", mobile: "9845066677", password: "Exclude@1")
            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            if !E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule"), in: app)
            }

            let catPicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category")
            XCTAssertTrue(catPicker.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(catPicker, in: app)
            let foodOpt = E2EUIFlowHelpers.textElement(app, containing: "Food & Dining", timeout: 3)
            XCTAssertTrue(foodOpt.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.tapElement(foodOpt, in: app)

            let typePicker = E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleType, labelFallback: "Type")
            let fixedSeg = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Fixed'")).firstMatch
            XCTAssertTrue(fixedSeg.waitForExistence(timeout: 2))
            E2EUIFlowHelpers.tapElement(fixedSeg, in: app)

            let valueField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount"], timeout: 3)
            XCTAssertTrue(valueField.waitForExistence(timeout: 3))
            E2EUIFlowHelpers.typeText("25", into: valueField, in: app)

            let exclusionToggle = E2EUIFlowHelpers.switchElement(app, labelKeywords: E2EFieldHints.ruleExclusionKeywords, timeout: 3)
            _ = E2EUIFlowHelpers.scrollToElement(exclusionToggle, in: app)
            XCTAssertTrue(exclusionToggle.waitForExistence(timeout: 3), "Category exclusion toggle must exist inside Rule Editor")
            E2EUIFlowHelpers.toggleSwitch(exclusionToggle, desiredOn: true, in: app)

            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnActivateRule, labelFallback: "Activate"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            E2EUIFlowHelpers.simulateTransaction(app, merchant: "Excluded Diner", amount: "300", category: "Food & Dining")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let calc = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(calc, Decimal(0), "Excluded category must prevent allocation (₹0)")
        }

        XCTContext.runActivity(named: "T2-F06-05: Deleting an active rule preserves historical allocation ledger entries") { _ in
            let app = E2ELaunchHelper.launchSeeded()
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pendingBefore = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertGreaterThan(pendingBefore, Decimal(0))

            E2EUIFlowHelpers.openRuleStudioFromHome(app)
            if E2EUIFlowHelpers.element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1).waitForExistence(timeout: 1) {
                let cancelBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Cancel", timeout: 2)
                if cancelBtn.waitForExistence(timeout: 1) { cancelBtn.tap() } else { E2EUIFlowHelpers.popBack(in: app) }
            }
            let deleteCountBefore = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Delete'")).count
            let deleteBtn = E2EUIFlowHelpers.buttonElement(app, labelContains: "Delete", timeout: 3)
            XCTAssertTrue(deleteBtn.waitForExistence(timeout: 3), "Delete button must exist for active rule")
            E2EUIFlowHelpers.tapElement(deleteBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Delete", "Confirm"])
            XCTAssertEqual(
                app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Delete'")).count,
                deleteCountBefore - 1,
                "Deleted rule must be removed from Rule Studio"
            )

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pendingAfter = E2EUIFlowHelpers.extractINRDecimal(from: E2EUIFlowHelpers.allTextInElement(
                E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation)
            )) ?? -1
            XCTAssertEqual(pendingAfter, pendingBefore, "Deleting an active rule must preserve historical ledger entries")
        }
    }
}
