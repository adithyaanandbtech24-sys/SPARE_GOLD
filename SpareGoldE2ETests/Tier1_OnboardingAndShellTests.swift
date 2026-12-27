import XCTest

final class Tier1_OnboardingAndShellTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - F01: Splash & Welcome Screen (T1-F01-01 .. T1-F01-05)

    @MainActor
    func testF01_SplashAndWelcomeScreen() throws {
        let app = E2ELaunchHelper.launchReset()

        XCTContext.runActivity(named: "T1-F01-01: Brand name and tagline visible on --uitest-reset launch") { _ in
            let brand = E2EUIFlowHelpers.textElement(app, containing: E2ECopy.brandName)
            let tagline = E2EUIFlowHelpers.textElement(app, containing: E2ECopy.tagline)
            XCTAssertTrue(brand.exists, "Welcome screen must display SpareGold brand name")
            XCTAssertTrue(tagline.exists, "Welcome screen must display required tagline")
        }

        XCTContext.runActivity(named: "T1-F01-02: Brand logo/visual mark and headline/supporting copy rendered") { _ in
            let screenText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            XCTAssertFalse(screenText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertGreaterThanOrEqual(app.staticTexts.count, 2, "Welcome screen must render headline and supporting copy")
            XCTAssertTrue(
                app.images.count > 0 || screenText.lowercased().contains("gold"),
                "Welcome screen must render brand logo/visual mark and gold investing copy"
            )
        }

        XCTContext.runActivity(named: "T1-F01-05: Welcome screen avoids prohibited claims") { _ in
            let screenText = E2EUIFlowHelpers.fullVisibleScreenText(app)
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: screenText, context: "Welcome screen")
        }

        XCTContext.runActivity(named: "T1-F01-04: Already Have an Account button navigates to login flow") { _ in
            let loginBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnAlreadyHaveAccount, labelFallback: "Already Have an Account")
            XCTAssertTrue(loginBtn.waitForExistence(timeout: 3) && loginBtn.isHittable, "btn_already_have_account must exist and be hittable")
            loginBtn.tap()
            let loginSubmit = E2EUIFlowHelpers.element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In", timeout: 4)
            XCTAssertTrue(loginSubmit.waitForExistence(timeout: 4), "Tapping Already Have an Account must open Login screen")
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T1-F01-03: Get Started button exists, is hittable, and navigates to registration") { _ in
            let getStarted = E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started")
            XCTAssertTrue(getStarted.waitForExistence(timeout: 3) && getStarted.isHittable, "btn_get_started must exist and be hittable")
            getStarted.tap()
            let nameField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"], timeout: 4)
            XCTAssertTrue(nameField.waitForExistence(timeout: 4), "Tapping Get Started must open Registration form")
        }
    }

    // MARK: - F02: Account Creation, Login & Simulated OTP (T1-F02-01 .. T1-F02-05)

    @MainActor
    func testF02_AccountCreationOTPAndLogin() throws {
        let app = E2ELaunchHelper.launchReset()
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)

        XCTContext.runActivity(named: "T1-F02-01: Registration form renders all required fields and controls") { _ in
            XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]).waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]).waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]).waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true).waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnTogglePassword, labelFallback: "Show").waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]).waitForExistence(timeout: 3))
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account").waitForExistence(timeout: 3))
        }

        XCTContext.runActivity(named: "T1-F02-02: Password visibility toggle switches masked/visible entry") { _ in
            let passwordField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true)
            XCTAssertEqual(passwordField.elementType, .secureTextField, "Password field must initially be masked (secureTextField)")
            E2EUIFlowHelpers.typeText("SecurePass#1", into: passwordField, in: app)

            let toggleBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnTogglePassword, labelFallback: "Show")
            XCTAssertTrue(toggleBtn.waitForExistence(timeout: 3), "Password toggle button must exist")
            E2EUIFlowHelpers.tapElement(toggleBtn, in: app)

            let revealedField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: false, timeout: 3)
            XCTAssertTrue(
                app.textFields[E2EID.fieldPassword].exists || (revealedField.value as? String)?.contains("SecurePass#1") == true,
                "Toggling password visibility must reveal text input"
            )
        }

        XCTContext.runActivity(named: "T1-F02-03: Valid registration advances to Simulated OTP view") { _ in
            E2EUIFlowHelpers.typeText("Ananya Verma", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: app)
            E2EUIFlowHelpers.typeText("ananya.verma@example.in", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
            E2EUIFlowHelpers.typeText("9876543210", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
            E2EUIFlowHelpers.typeText("SecurePass#1", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account"), in: app)

            let otpField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"], timeout: 5)
            XCTAssertTrue(otpField.waitForExistence(timeout: 5), "Valid registration must advance to Simulated OTP view")
        }

        XCTContext.runActivity(named: "T1-F02-04: Simulated OTP verification advances to Investment Intro") { _ in
            let otpField = E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"])
            E2EUIFlowHelpers.typeText("123456", into: otpField, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnVerifyOTP, labelFallback: "Verify"), in: app)

            let introRiskToggle = E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge", "risk"], timeout: 5)
            XCTAssertTrue(introRiskToggle.waitForExistence(timeout: 5), "Verified simulated OTP must advance to Investment Intro")
        }

        XCTContext.runActivity(named: "T1-F02-05: Existing account login signs in registered user") { _ in
            E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge", "risk"]), desiredOn: true, in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnContinueIntro, labelFallback: "Continue"), in: app)
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save"), in: app)

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let logoutBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnLogout, labelFallback: "Log Out")
            E2EUIFlowHelpers.tapElement(logoutBtn, in: app)
            E2EUIFlowHelpers.dismissOptionalConfirmationAlert(in: app, matchingKeywords: ["Log Out", "Confirm"])

            let alreadyHave = E2EUIFlowHelpers.element(app, id: E2EID.btnAlreadyHaveAccount, labelFallback: "Already Have an Account", timeout: 5)
            let loginSubmit = E2EUIFlowHelpers.element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In", timeout: 3)
            XCTAssertTrue(alreadyHave.exists || loginSubmit.exists, "Logout must return to Welcome or Login screen")

            E2EUIFlowHelpers.loginExistingUser(app, emailOrMobile: "ananya.verma@example.in", password: "SecurePass#1")
            let homeTab = E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
            XCTAssertTrue(homeTab.waitForExistence(timeout: 6), "Existing account login must sign in to 5-tab Home")
            XCTAssertTrue(E2EUIFlowHelpers.fullVisibleScreenText(app).contains("Ananya"), "Signed-in Home must show Ananya's profile greeting")
        }
    }

    // MARK: - F03: Investment Intro, Risk Ack & Preferences (T1-F03-01 .. T1-F03-05)

    @MainActor
    func testF03_InvestmentIntroRiskAckAndPreferences() throws {
        let app = E2ELaunchHelper.launchReset()
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started"), in: app)
        E2EUIFlowHelpers.typeText("Rohan Mehta", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name"]), in: app)
        E2EUIFlowHelpers.typeText("rohan.mehta@example.in", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app)
        E2EUIFlowHelpers.typeText("9812345678", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile"]), in: app)
        E2EUIFlowHelpers.typeText("Rohan@2026", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app)
        E2EUIFlowHelpers.toggleSwitch(E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"]), desiredOn: true, in: app)
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account"), in: app)
        E2EUIFlowHelpers.typeText("123456", into: E2EUIFlowHelpers.textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP"]), in: app)
        E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnVerifyOTP, labelFallback: "Verify"), in: app)

        XCTContext.runActivity(named: "T1-F03-01: Investment Intro explains Gold BeES and how SpareGold works") { _ in
            let screenText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(screenText.contains("gold bees") || screenText.contains("goldbees"), "Intro must explain Gold BeES")
            XCTAssertTrue(screenText.contains("sparegold") && screenText.contains("simulat"), "Intro must explain how SpareGold simulation works")
        }

        XCTContext.runActivity(named: "T1-F03-02: Intro displays market risk disclosures, non-guaranteed returns, and non-owned gold notice") { _ in
            let screenText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(screenText.contains("market") && screenText.contains("risk"), "Intro must disclose market risks")
            XCTAssertTrue(screenText.contains("not guaranteed") || screenText.contains("no guarantee"), "Intro must state returns are not guaranteed")
            XCTAssertTrue(screenText.contains("not owned gold") || screenText.contains("not own"), "Intro must clarify calculated allocations are not owned gold")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: screenText, context: "Investment Intro")
        }

        XCTContext.runActivity(named: "T1-F03-03: Toggling toggle_risk_ack enables btn_continue_intro to Preferences Setup") { _ in
            let riskToggle = E2EUIFlowHelpers.switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge", "risk"])
            E2EUIFlowHelpers.toggleSwitch(riskToggle, desiredOn: true, in: app)
            let continueBtn = E2EUIFlowHelpers.element(app, id: E2EID.btnContinueIntro, labelFallback: "Continue")
            XCTAssertTrue(continueBtn.waitForExistence(timeout: 3) && continueBtn.isEnabled, "btn_continue_intro must be enabled after risk acknowledgement")
            E2EUIFlowHelpers.tapElement(continueBtn, in: app)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save", timeout: 4).waitForExistence(timeout: 4))
        }

        XCTContext.runActivity(named: "T1-F03-04: Preferences Setup displays all 5 editable financial preference controls") { _ in
            XCTAssertGreaterThanOrEqual(app.textFields.count, 3, "Preferences must expose editable numeric fields for budget, buffer, and daily limit")
            XCTAssertTrue(
                E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3).waitForExistence(timeout: 3),
                "Monthly budget text field must exist"
            )
            XCTAssertTrue(
                E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.cashBufferID, labelKeywords: E2EFieldHints.cashBufferKeywords, timeout: 3).waitForExistence(timeout: 3),
                "Minimum cash buffer text field must exist"
            )
            XCTAssertTrue(
                E2EUIFlowHelpers.textFieldElement(app, id: E2EFieldHints.dailyLimitID, labelKeywords: E2EFieldHints.dailyLimitKeywords, timeout: 3).waitForExistence(timeout: 3),
                "Daily allocation limit text field must exist"
            )
            let text = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(text.contains("frequency"), "Preferences must include allocation frequency")
            XCTAssertTrue(text.contains("goal"), "Preferences must include investment goal")
        }

        XCTContext.runActivity(named: "T1-F03-05: Saving valid preferences lands on 5-tab Home Dashboard") { _ in
            E2EUIFlowHelpers.tapElement(E2EUIFlowHelpers.element(app, id: E2EID.btnSavePreferences, labelFallback: "Save"), in: app)
            let homeTab = E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
            XCTAssertTrue(homeTab.waitForExistence(timeout: 6), "Saving preferences must land on 5-tab Home Dashboard")
        }
    }

    // MARK: - F04: 5-Tab Navigation & Compliance Disclosures (T1-F04-01 .. T1-F04-05)

    @MainActor
    func testF04_FiveTabNavigationAndDisclosures() throws {
        let app = E2ELaunchHelper.launchSeeded()

        XCTContext.runActivity(named: "T1-F04-01: All 5 native bottom tabs exist with expected titles & IDs") { _ in
            for (title, id) in zip(E2ETabs.allTitles, E2ETabs.allIDs) {
                let tab = E2EUIFlowHelpers.tabButton(app, id: id, title: title)
                XCTAssertTrue(tab.waitForExistence(timeout: 4), "Tab '\(title)' (\(id)) must exist")
            }
        }

        XCTContext.runActivity(named: "T1-F04-02: Tapping each of the 5 tabs displays its distinct root screen") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.summaryActivity, labelFallback: "Spending", timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.bucketCalculatedAllocation, labelFallback: E2ECopy.bucketCalculatedAllocation, timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.pickerTimeframe, labelFallback: "1M", timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.btnProfilePauseAll, labelFallback: "Pause All", timeout: 4).waitForExistence(timeout: 4))

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
            XCTAssertTrue(E2EUIFlowHelpers.element(app, id: E2EID.cardPortfolioOverview, labelFallback: "Portfolio", timeout: 4).waitForExistence(timeout: 4))
        }

        XCTContext.runActivity(named: "T1-F04-03: Non-misrepresentation disclosures visible in-app") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.pendingGold, id: E2EID.tabPendingGold)
            let pendingText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(pendingText.contains("not owned gold") || pendingText.contains("not own"), "Pending Gold must state allocations are not owned gold")
            XCTAssertTrue(pendingText.contains("not cash") || pendingText.contains("cash held"), "Pending Gold must state allocations are not cash held")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: pendingText, context: "Pending Gold tab")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
            let portfolioText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(portfolioText.contains("simulat") || portfolioText.contains("historical"), "Portfolio must label simulated/historical data")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: portfolioText, context: "Portfolio tab")

            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let disclosures = E2EUIFlowHelpers.textElement(app, containing: "Disclosure", timeout: 3)
            _ = E2EUIFlowHelpers.scrollToElement(disclosures, in: app)
            XCTAssertTrue(disclosures.waitForExistence(timeout: 3), "Profile Disclosures link must exist")
            E2EUIFlowHelpers.tapElement(disclosures, in: app)

            let discText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertTrue(discText.contains("not guaranteed") || discText.contains("no guarantee"), "Disclosures must state returns are not guaranteed")
            XCTAssertTrue(discText.contains("not actual upi") || discText.contains("simulat"), "Disclosures must state simulated transactions are not actual UPI")
            E2EUIFlowHelpers.assertNoProhibitedClaims(in: discText, context: "Profile Disclosures view")
            E2EUIFlowHelpers.popBack(in: app)
        }

        XCTContext.runActivity(named: "T1-F04-04: No brokerage password fields anywhere in Profile") { _ in
            E2EUIFlowHelpers.selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile)
            let profileText = E2EUIFlowHelpers.fullVisibleScreenText(app).lowercased()
            XCTAssertFalse(profileText.contains("brokerage password"), "App must never request or store brokerage passwords")
            XCTAssertEqual(app.secureTextFields.count, 0, "Profile should not expose brokerage password secure fields")
        }

        XCTContext.runActivity(named: "T1-F04-05: Tab selection state switches deterministically across repeated hops") { _ in
            for _ in 0..<2 {
                E2EUIFlowHelpers.selectTab(app, title: E2ETabs.activity, id: E2EID.tabActivity)
                XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabActivity, title: E2ETabs.activity).isSelected)
                E2EUIFlowHelpers.selectTab(app, title: E2ETabs.portfolio, id: E2EID.tabPortfolio)
                XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabPortfolio, title: E2ETabs.portfolio).isSelected)
                E2EUIFlowHelpers.selectTab(app, title: E2ETabs.home, id: E2EID.tabHome)
                XCTAssertTrue(E2EUIFlowHelpers.tabButton(app, id: E2EID.tabHome, title: E2ETabs.home).isSelected)
            }
        }
    }
}
