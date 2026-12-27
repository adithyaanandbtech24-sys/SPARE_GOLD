import XCTest

final class SmokeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOnboardingAndLoginFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-reset"]
        app.launch()

        XCTAssertTrue(app.staticTexts["SpareGold"].waitForExistence(timeout: 5))
        app.buttons["btn_get_started"].tap()

        let nameField = app.textFields["field_full_name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 4))
        nameField.tap()
        nameField.typeText("Adi Sharma")

        let emailField = app.textFields["field_email"]
        emailField.tap()
        emailField.typeText("adi@sparegold.in")

        let mobileField = app.textFields["field_mobile"]
        mobileField.tap()
        mobileField.typeText("9876543210")

        let passwordField = app.secureTextFields["field_password"]
        passwordField.tap()
        passwordField.typeText("SpareGold@1")

        let termsSwitch = app.switches["toggle_terms"]
        termsSwitch.tap()

        app.buttons["btn_create_account"].tap()

        let otpField = app.textFields["field_otp"]
        XCTAssertTrue(otpField.waitForExistence(timeout: 4))
        otpField.tap()
        otpField.typeText("123456")
        app.buttons["btn_verify_otp"].tap()

        let riskSwitch = app.switches["toggle_risk_ack"]
        XCTAssertTrue(riskSwitch.waitForExistence(timeout: 4))
        riskSwitch.tap()
        app.buttons["btn_continue_intro"].tap()

        let savePrefs = app.buttons["btn_save_preferences"]
        XCTAssertTrue(savePrefs.waitForExistence(timeout: 4))
        savePrefs.tap()

        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 6))

        // Logout and verify Login flow
        app.tabBars.buttons["Profile"].tap()
        let logoutBtn = app.buttons["btn_logout"]
        logoutBtn.tap()

        let alreadyHave = app.buttons["btn_already_have_account"]
        XCTAssertTrue(alreadyHave.waitForExistence(timeout: 4))
        alreadyHave.tap()

        let loginEmail = app.textFields["field_email"]
        XCTAssertTrue(loginEmail.waitForExistence(timeout: 4))
        loginEmail.tap()
        loginEmail.typeText("adi@sparegold.in")

        let loginPass = app.secureTextFields["field_password"]
        loginPass.tap()
        loginPass.typeText("SpareGold@1")
        app.buttons["btn_login_submit"].tap()

        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 6))
    }

    @MainActor
    func testSeededRulesTransactionsPendingGoldPortfolioAndPauseAll() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitest-seeded"]
        app.launch()

        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 6))

        // Rule Studio: create and edit rule
        app.buttons["btn_quick_add_rule"].tap()
        XCTAssertTrue(app.buttons["btn_add_rule"].waitForExistence(timeout: 4))
        app.buttons["btn_add_rule"].tap()

        let valueField = app.textFields["field_rule_value"]
        XCTAssertTrue(valueField.waitForExistence(timeout: 4))
        valueField.tap()
        valueField.typeText("0") // turns default 5 into 50 or sets value
        app.buttons["btn_activate_rule"].tap()

        let editBtn = app.buttons.matching(NSPredicate(format: "label == 'Edit'")).firstMatch
        XCTAssertTrue(editBtn.waitForExistence(timeout: 4))
        editBtn.tap()
        XCTAssertTrue(app.buttons["btn_activate_rule"].waitForExistence(timeout: 4))
        app.buttons["btn_activate_rule"].tap()

        // Activity
        app.tabBars.buttons["Activity"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["list_transactions"].waitForExistence(timeout: 4))

        // Pending Gold + Mock Investment Confirmation
        app.tabBars.buttons["Pending Gold"].tap()
        let reviewBtn = app.buttons["btn_review_investment"]
        XCTAssertTrue(reviewBtn.waitForExistence(timeout: 4))
        reviewBtn.tap()

        let confirmOrder = app.buttons["btn_confirm_mock_order"]
        XCTAssertTrue(confirmOrder.waitForExistence(timeout: 4))
        confirmOrder.tap()

        // Portfolio & Holdings
        app.tabBars.buttons["Portfolio"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["picker_timeframe"].waitForExistence(timeout: 4))

        // Pause All Rules
        app.tabBars.buttons["Profile"].tap()
        let pauseAll = app.buttons["btn_profile_pause_all"]
        XCTAssertTrue(pauseAll.waitForExistence(timeout: 4))
        pauseAll.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Resume'")).firstMatch.waitForExistence(timeout: 4))
    }
}
