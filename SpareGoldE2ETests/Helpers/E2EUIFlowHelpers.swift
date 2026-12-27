import XCTest

@MainActor
enum E2EUIFlowHelpers {
    // MARK: - Element Lookup (Typed & ID-first + Label Fallback)

    static func element(
        _ app: XCUIApplication,
        id: String,
        labelFallback: String? = nil,
        timeout: TimeInterval = 3
    ) -> XCUIElement {
        let byID = app.descendants(matching: .any).matching(identifier: id).firstMatch
        if byID.waitForExistence(timeout: timeout) {
            return byID
        }
        if let fallback = labelFallback {
            let predicate = NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", fallback, fallback)
            let byLabel = app.descendants(matching: .any).matching(predicate).firstMatch
            if byLabel.waitForExistence(timeout: 1.5) {
                return byLabel
            }
        }
        return byID
    }

    static func textFieldElement(
        _ app: XCUIApplication,
        id: String? = nil,
        labelKeywords: [String],
        includeSecure: Bool = false,
        timeout: TimeInterval = 3
    ) -> XCUIElement {
        if let id {
            let byID = app.textFields[id]
            if byID.waitForExistence(timeout: timeout) {
                return byID
            }
            if includeSecure {
                let secureByID = app.secureTextFields[id]
                if secureByID.waitForExistence(timeout: 0.8) {
                    return secureByID
                }
            }
        }
        for keyword in labelKeywords {
            let predicate = NSPredicate(
                format: "identifier CONTAINS[c] %@ OR label CONTAINS[c] %@ OR placeholderValue CONTAINS[c] %@",
                keyword, keyword, keyword
            )
            let match = app.textFields.matching(predicate).firstMatch
            if match.waitForExistence(timeout: 1.0) {
                return match
            }
            if includeSecure {
                let secureMatch = app.secureTextFields.matching(predicate).firstMatch
                if secureMatch.waitForExistence(timeout: 0.6) {
                    return secureMatch
                }
            }
        }
        if let id {
            return app.textFields[id]
        }
        let fallbackKeyword = labelKeywords.first ?? ""
        return app.textFields.matching(
            NSPredicate(format: "label CONTAINS[c] %@ OR placeholderValue CONTAINS[c] %@", fallbackKeyword, fallbackKeyword)
        ).firstMatch
    }

    static func switchElement(
        _ app: XCUIApplication,
        id: String? = nil,
        labelKeywords: [String],
        timeout: TimeInterval = 3
    ) -> XCUIElement {
        if let id {
            let byID = app.switches[id]
            if byID.waitForExistence(timeout: timeout) {
                return byID
            }
        }
        for keyword in labelKeywords {
            let predicate = NSPredicate(format: "identifier CONTAINS[c] %@ OR label CONTAINS[c] %@", keyword, keyword)
            let match = app.switches.matching(predicate).firstMatch
            if match.waitForExistence(timeout: 1.0) {
                return match
            }
        }
        if let id {
            return app.switches[id]
        }
        let fallbackKeyword = labelKeywords.first ?? ""
        return app.switches.matching(NSPredicate(format: "label CONTAINS[c] %@", fallbackKeyword)).firstMatch
    }

    static func textElement(_ app: XCUIApplication, containing substring: String, timeout: TimeInterval = 3) -> XCUIElement {
        let predicate = NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", substring, substring)
        let match = app.descendants(matching: .any).matching(predicate).firstMatch
        _ = match.waitForExistence(timeout: timeout)
        return match
    }

    static func buttonElement(
        _ app: XCUIApplication,
        id: String? = nil,
        labelContains: String,
        excludeContains: String? = nil,
        timeout: TimeInterval = 3
    ) -> XCUIElement {
        if let id {
            let byID = app.buttons[id]
            if byID.waitForExistence(timeout: timeout) {
                return byID
            }
        }
        let predicate: NSPredicate
        if let excludeContains {
            predicate = NSPredicate(
                format: "label CONTAINS[c] %@ AND NOT (label CONTAINS[c] %@)",
                labelContains,
                excludeContains
            )
        } else {
            predicate = NSPredicate(format: "label CONTAINS[c] %@", labelContains)
        }
        let byLabel = app.buttons.matching(predicate).firstMatch
        _ = byLabel.waitForExistence(timeout: timeout)
        return byLabel
    }

    static func tabButton(_ app: XCUIApplication, id: String, title: String) -> XCUIElement {
        let byID = app.tabBars.buttons[id]
        if byID.waitForExistence(timeout: 0.5) {
            return byID
        }
        let byTitle = app.tabBars.buttons[title]
        if byTitle.waitForExistence(timeout: 0.5) {
            return byTitle
        }
        return app.tabBars.buttons.matching(
            NSPredicate(format: "identifier == %@ OR label CONTAINS[c] %@", id, title)
        ).firstMatch
    }

    static func listRowElement(
        in list: XCUIElement,
        containing substring: String? = nil,
        timeout: TimeInterval = 3
    ) -> XCUIElement {
        if let substring {
            let pred = NSPredicate(format: "label CONTAINS[c] %@", substring)
            let btnMatch = list.buttons.matching(pred).firstMatch
            if btnMatch.waitForExistence(timeout: 1.0) { return btnMatch }
            let cellMatch = list.cells.matching(pred).firstMatch
            if cellMatch.waitForExistence(timeout: 1.0) { return cellMatch }
            let textMatch = list.staticTexts.matching(pred).firstMatch
            _ = textMatch.waitForExistence(timeout: timeout)
            return textMatch
        }
        let firstBtn = list.buttons.firstMatch
        if firstBtn.waitForExistence(timeout: 1.0) {
            return firstBtn
        }
        let firstCell = list.cells.firstMatch
        _ = firstCell.waitForExistence(timeout: timeout)
        return firstCell
    }

    static func orderCount(in ordersList: XCUIElement) -> Int {
        if ordersList.cells.count > 0 {
            return ordersList.cells.count
        }
        if ordersList.buttons.count > 0 {
            return ordersList.buttons.count
        }
        let statusMatches = ordersList.staticTexts.matching(
            NSPredicate(format: "label CONTAINS[c] 'GOLDBEES' OR label CONTAINS[c] 'Order'")
        )
        return statusMatches.count
    }

    static func unreadBadgeCount(in app: XCUIApplication) -> Int {
        let bell = element(app, id: E2EID.btnNotifications, labelFallback: "Notification", timeout: 3)
        let bellText = allTextInElement(bell)
        if let badge = extractPositiveInteger(from: bellText) {
            return badge
        }
        let badgePredicate = NSPredicate(format: "identifier CONTAINS[c] 'badge' OR identifier CONTAINS[c] 'unread'")
        let badgeElem = app.descendants(matching: .any).matching(badgePredicate).firstMatch
        if badgeElem.waitForExistence(timeout: 0.5) {
            return extractPositiveInteger(from: allTextInElement(badgeElem)) ?? 0
        }
        return 0
    }

    private static func extractPositiveInteger(from text: String) -> Int? {
        let pattern = #"\b([1-9][0-9]*)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[range])
    }

    static func allTextInElement(_ root: XCUIElement) -> String {
        guard root.exists else { return "" }
        var parts: [String] = []
        if !root.label.isEmpty {
            parts.append(root.label)
        }
        if let val = root.value as? String, !val.isEmpty {
            parts.append(val)
        }
        let texts = root.staticTexts.allElementsBoundByIndex
        for t in texts {
            if !t.label.isEmpty { parts.append(t.label) }
            if let v = t.value as? String, !v.isEmpty { parts.append(v) }
        }
        let buttons = root.buttons.allElementsBoundByIndex
        for b in buttons where !b.label.isEmpty {
            parts.append(b.label)
        }
        return parts.joined(separator: " | ")
    }

    static func fullVisibleScreenText(_ app: XCUIApplication) -> String {
        allTextInElement(app)
    }

    // MARK: - Interaction Helpers

    @discardableResult
    static func scrollToElement(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) -> Bool {
        if element.exists && element.isHittable {
            return true
        }
        let scrollContainer: XCUIElement
        if app.scrollViews.firstMatch.waitForExistence(timeout: 0.3) {
            scrollContainer = app.scrollViews.firstMatch
        } else if app.tables.firstMatch.waitForExistence(timeout: 0.2) {
            scrollContainer = app.tables.firstMatch
        } else {
            scrollContainer = app
        }
        for _ in 0..<maxSwipes {
            scrollContainer.swipeUp()
            if element.exists && element.isHittable {
                return true
            }
        }
        for _ in 0..<maxSwipes {
            scrollContainer.swipeDown()
            if element.exists && element.isHittable {
                return true
            }
        }
        return element.exists
    }

    static func tapElement(
        _ element: XCUIElement,
        in app: XCUIApplication,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        if !element.waitForExistence(timeout: timeout) {
            _ = scrollToElement(element, in: app)
        } else if !element.isHittable {
            _ = scrollToElement(element, in: app)
        }
        XCTAssertTrue(element.exists, "Expected element to exist before tapping: \(element)", file: file, line: line)
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    static func typeText(
        _ text: String,
        into element: XCUIElement,
        in app: XCUIApplication,
        clearExisting: Bool = true,
        dismissKeyboard: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        tapElement(element, in: app, file: file, line: line)
        if clearExisting, let current = element.value as? String, !current.isEmpty,
           current != element.placeholderValue {
            let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count + 2)
            element.typeText(deleteString)
        }
        element.typeText(text)
        if dismissKeyboard {
            if app.keyboards.buttons["Return"].exists {
                app.keyboards.buttons["Return"].tap()
            } else if app.keyboards.buttons["Done"].exists {
                app.keyboards.buttons["Done"].tap()
            }
        }
    }

    static func toggleSwitch(
        _ element: XCUIElement,
        desiredOn: Bool,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        _ = scrollToElement(element, in: app)
        XCTAssertTrue(element.waitForExistence(timeout: 3), "Expected switch element to exist: \(element)", file: file, line: line)
        let target: XCUIElement
        if element.elementType == .switch {
            target = element
        } else if element.switches.firstMatch.waitForExistence(timeout: 0.5) {
            target = element.switches.firstMatch
        } else {
            target = element
        }
        let rawVal = (target.value as? String)?.lowercased() ?? ""
        let isCurrentlyOn = (rawVal == "1" || rawVal == "true" || rawVal == "on" || target.isSelected)
        if isCurrentlyOn != desiredOn {
            if target.elementType == .switch && !target.switches.firstMatch.waitForExistence(timeout: 0.2) {
                target.tap()
            } else {
                tapElement(target, in: app, file: file, line: line)
            }
        }
    }

    static func selectTab(
        _ app: XCUIApplication,
        title: String,
        id: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let tab = tabButton(app, id: id, title: title)
        XCTAssertTrue(tab.waitForExistence(timeout: 5), "Expected tab \(title) (\(id)) to exist", file: file, line: line)
        tab.tap()
    }

    static func popBack(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let backBtn = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(backBtn.waitForExistence(timeout: 3), "Expected navigation bar Back button", file: file, line: line)
        backBtn.tap()
    }

    static func tapRequiredAlertButton(
        in app: XCUIApplication,
        matchingKeywords keywords: [String],
        timeout: TimeInterval = 3,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let predicates = keywords.map { NSPredicate(format: "label CONTAINS[c] %@", $0) }
        let compound = NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
        let alertBtn = app.alerts.buttons.matching(compound).firstMatch
        if alertBtn.waitForExistence(timeout: timeout) {
            alertBtn.tap()
            return
        }
        let sheetBtn = app.sheets.buttons.matching(compound).firstMatch
        XCTAssertTrue(sheetBtn.waitForExistence(timeout: 1.5), "Expected confirmation alert/sheet button matching \(keywords)", file: file, line: line)
        sheetBtn.tap()
    }

    static func dismissOptionalConfirmationAlert(
        in app: XCUIApplication,
        matchingKeywords keywords: [String]
    ) {
        let predicates = keywords.map { NSPredicate(format: "label CONTAINS[c] %@", $0) }
        let compound = NSCompoundPredicate(orPredicateWithSubpredicates: predicates)
        let alertBtn = app.alerts.buttons.matching(compound).firstMatch
        if alertBtn.waitForExistence(timeout: 1.0) {
            alertBtn.tap()
            return
        }
        let sheetBtn = app.sheets.buttons.matching(compound).firstMatch
        if sheetBtn.waitForExistence(timeout: 0.5) {
            sheetBtn.tap()
        }
    }

    static func submitExpectingValidationRejection(
        _ button: XCUIElement,
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(button.waitForExistence(timeout: 3), "Expected submit button to exist", file: file, line: line)
        if button.isEnabled {
            tapElement(button, in: app, file: file, line: line)
        }
    }

    static func hasValidationErrorText(in app: XCUIApplication) -> Bool {
        if app.alerts.count > 0 { return true }
        let text = fullVisibleScreenText(app).lowercased()
        let errorIndicators = ["invalid", "required", "must", "cannot", "can't", "error", "enter a", "valid", "at least", "exceed", "weak", "agree", "incorrect", "not found"]
        return errorIndicators.contains { text.contains($0) }
    }

    // MARK: - Domain UI Flows

    static func completeOnboarding(
        _ app: XCUIApplication,
        fullName: String,
        email: String,
        mobile: String,
        password: String,
        otp: String = "123456",
        monthlyBudget: String? = nil,
        cashBuffer: String? = nil,
        dailyLimit: String? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let getStarted = element(app, id: E2EID.btnGetStarted, labelFallback: "Get Started")
        tapElement(getStarted, in: app, file: file, line: line)

        typeText(fullName, into: textFieldElement(app, id: E2EID.fieldFullName, labelKeywords: ["Full Name", "Name"]), in: app, file: file, line: line)
        typeText(email, into: textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email"]), in: app, file: file, line: line)
        typeText(mobile, into: textFieldElement(app, id: E2EID.fieldMobile, labelKeywords: ["Mobile", "Phone"]), in: app, file: file, line: line)
        typeText(password, into: textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true), in: app, file: file, line: line)

        let termsToggle = switchElement(app, id: E2EID.toggleTerms, labelKeywords: ["Terms", "Privacy"])
        toggleSwitch(termsToggle, desiredOn: true, in: app, file: file, line: line)

        let createAccount = element(app, id: E2EID.btnCreateAccount, labelFallback: "Create Account")
        tapElement(createAccount, in: app, file: file, line: line)

        let otpField = textFieldElement(app, id: E2EID.fieldOTP, labelKeywords: ["OTP", "Code"], timeout: 5)
        XCTAssertTrue(otpField.waitForExistence(timeout: 5), "OTP field must appear after registration", file: file, line: line)
        typeText(otp, into: otpField, in: app, file: file, line: line)
        tapElement(element(app, id: E2EID.btnVerifyOTP, labelFallback: "Verify"), in: app, file: file, line: line)

        let riskToggle = switchElement(app, id: E2EID.toggleRiskAck, labelKeywords: ["acknowledge", "risk"], timeout: 5)
        toggleSwitch(riskToggle, desiredOn: true, in: app, file: file, line: line)
        tapElement(element(app, id: E2EID.btnContinueIntro, labelFallback: "Continue"), in: app, file: file, line: line)

        let savePrefs = element(app, id: E2EID.btnSavePreferences, labelFallback: "Save", timeout: 5)
        XCTAssertTrue(savePrefs.waitForExistence(timeout: 5), "Preferences setup screen must appear", file: file, line: line)

        if let monthlyBudget {
            let budgetField = textFieldElement(app, id: E2EFieldHints.monthlyBudgetID, labelKeywords: E2EFieldHints.monthlyBudgetKeywords, timeout: 3)
            _ = scrollToElement(budgetField, in: app)
            XCTAssertTrue(budgetField.waitForExistence(timeout: 3), "Monthly budget field must exist", file: file, line: line)
            typeText(monthlyBudget, into: budgetField, in: app, file: file, line: line)
        }
        if let cashBuffer {
            let bufferField = textFieldElement(app, id: E2EFieldHints.cashBufferID, labelKeywords: E2EFieldHints.cashBufferKeywords, timeout: 3)
            _ = scrollToElement(bufferField, in: app)
            XCTAssertTrue(bufferField.waitForExistence(timeout: 3), "Minimum cash buffer field must exist", file: file, line: line)
            typeText(cashBuffer, into: bufferField, in: app, file: file, line: line)
        }
        if let dailyLimit {
            let dailyField = textFieldElement(app, id: E2EFieldHints.dailyLimitID, labelKeywords: E2EFieldHints.dailyLimitKeywords, timeout: 3)
            _ = scrollToElement(dailyField, in: app)
            XCTAssertTrue(dailyField.waitForExistence(timeout: 3), "Daily allocation limit field must exist", file: file, line: line)
            typeText(dailyLimit, into: dailyField, in: app, file: file, line: line)
        }

        tapElement(savePrefs, in: app, file: file, line: line)

        let homeTab = tabButton(app, id: E2EID.tabHome, title: E2ETabs.home)
        XCTAssertTrue(homeTab.waitForExistence(timeout: 8), "Expected onboarding completion to land on 5-tab Home", file: file, line: line)
    }

    static func loginExistingUser(
        _ app: XCUIApplication,
        emailOrMobile: String,
        password: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let alreadyHave = element(app, id: E2EID.btnAlreadyHaveAccount, labelFallback: "Already Have an Account", timeout: 2)
        if alreadyHave.waitForExistence(timeout: 2) {
            tapElement(alreadyHave, in: app, file: file, line: line)
        }

        let loginIdentifier = textFieldElement(app, id: E2EID.fieldEmail, labelKeywords: ["Email", "Mobile", "Phone"], timeout: 4)
        XCTAssertTrue(loginIdentifier.waitForExistence(timeout: 4), "Login email/mobile field must exist", file: file, line: line)
        typeText(emailOrMobile, into: loginIdentifier, in: app, file: file, line: line)

        let passwordField = textFieldElement(app, id: E2EID.fieldPassword, labelKeywords: ["Password"], includeSecure: true, timeout: 4)
        XCTAssertTrue(passwordField.waitForExistence(timeout: 4), "Login password field must exist", file: file, line: line)
        typeText(password, into: passwordField, in: app, file: file, line: line)

        tapElement(element(app, id: E2EID.btnLoginSubmit, labelFallback: "Sign In"), in: app, file: file, line: line)
    }

    static func openRuleStudioFromHome(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        selectTab(app, title: E2ETabs.home, id: E2EID.tabHome, file: file, line: line)
        let quickAdd = element(app, id: E2EID.btnQuickAddRule, labelFallback: "Add Rule")
        tapElement(quickAdd, in: app, file: file, line: line)
    }

    static func createRule(
        _ app: XCUIApplication,
        category: String,
        ruleType: String,
        value: String,
        dailyCap: String? = nil,
        monthlyCap: String? = nil,
        activate: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        var categoryPicker = element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 1.5)
        if !categoryPicker.waitForExistence(timeout: 1.5) {
            let addButton = element(app, id: E2EID.btnAddRule, labelFallback: "Add Rule", timeout: 3)
            XCTAssertTrue(addButton.waitForExistence(timeout: 3), "Add Rule button must exist to open Rule Editor", file: file, line: line)
            tapElement(addButton, in: app, file: file, line: line)
            categoryPicker = element(app, id: E2EID.pickerRuleCategory, labelFallback: "Category", timeout: 3)
        }
        XCTAssertTrue(categoryPicker.waitForExistence(timeout: 3), "Rule category picker must exist", file: file, line: line)
        tapElement(categoryPicker, in: app, file: file, line: line)

        let catOption = textElement(app, containing: category, timeout: 3)
        XCTAssertTrue(catOption.waitForExistence(timeout: 3), "Category option '\(category)' must exist", file: file, line: line)
        tapElement(catOption, in: app, file: file, line: line)

        let typePicker = element(app, id: E2EID.pickerRuleType, labelFallback: "Type", timeout: 3)
        XCTAssertTrue(typePicker.waitForExistence(timeout: 3), "Rule type picker must exist", file: file, line: line)
        let segment = typePicker.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", ruleType)).firstMatch
        if segment.waitForExistence(timeout: 1.5) {
            tapElement(segment, in: app, file: file, line: line)
        } else {
            tapElement(typePicker, in: app, file: file, line: line)
            let option = textElement(app, containing: ruleType, timeout: 3)
            XCTAssertTrue(option.waitForExistence(timeout: 3), "Rule type option '\(ruleType)' must exist", file: file, line: line)
            tapElement(option, in: app, file: file, line: line)
        }

        let valueField = textFieldElement(app, id: E2EID.fieldRuleValue, labelKeywords: ["Value", "Amount", "Percent", "Rule Value"], timeout: 2)
        if ruleType.localizedCaseInsensitiveContains("round") && !valueField.waitForExistence(timeout: 1.0) {
            let denomBtn = buttonElement(app, labelContains: value, timeout: 3)
            XCTAssertTrue(denomBtn.waitForExistence(timeout: 3), "Round-up denomination '\(value)' button must exist", file: file, line: line)
            tapElement(denomBtn, in: app, file: file, line: line)
        } else {
            XCTAssertTrue(valueField.waitForExistence(timeout: 3), "Rule value field must exist", file: file, line: line)
            typeText(value, into: valueField, in: app, file: file, line: line)
        }

        if let dailyCap {
            let field = textFieldElement(app, labelKeywords: E2EFieldHints.dailyCapKeywords, timeout: 3)
            _ = scrollToElement(field, in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 3), "Daily Cap text field must exist", file: file, line: line)
            typeText(dailyCap, into: field, in: app, file: file, line: line)
        }
        if let monthlyCap {
            let field = textFieldElement(app, labelKeywords: E2EFieldHints.monthlyCapKeywords, timeout: 3)
            _ = scrollToElement(field, in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 3), "Monthly Cap text field must exist", file: file, line: line)
            typeText(monthlyCap, into: field, in: app, file: file, line: line)
        }

        if activate {
            let activateBtn = element(app, id: E2EID.btnActivateRule, labelFallback: "Activate Rule", timeout: 3)
            XCTAssertTrue(activateBtn.waitForExistence(timeout: 3), "Activate Rule button must exist", file: file, line: line)
            tapElement(activateBtn, in: app, file: file, line: line)
        } else {
            let draftBtn = element(app, id: E2EID.btnSaveDraft, labelFallback: "Save as Draft", timeout: 3)
            XCTAssertTrue(draftBtn.waitForExistence(timeout: 3), "Save as Draft button must exist", file: file, line: line)
            tapElement(draftBtn, in: app, file: file, line: line)
        }
    }

    static func simulateTransaction(
        _ app: XCUIApplication,
        merchant: String? = nil,
        amount: String? = nil,
        category: String? = nil,
        reference: String? = nil,
        isRefund: Bool = false,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let simButton = element(app, id: E2EID.btnSimulateTx, labelFallback: "Simulate", timeout: 4)
        tapElement(simButton, in: app, file: file, line: line)

        var needsSubmit = false

        if let merchant {
            needsSubmit = true
            let merchantField = textFieldElement(app, labelKeywords: ["Merchant", "Description", "Title"], timeout: 3)
            XCTAssertTrue(merchantField.waitForExistence(timeout: 3), "Simulated tx merchant field must exist", file: file, line: line)
            typeText(merchant, into: merchantField, in: app, file: file, line: line)
        }
        if let amount {
            needsSubmit = true
            let amountField = textFieldElement(app, labelKeywords: ["Amount", "Spend", "INR"], timeout: 3)
            XCTAssertTrue(amountField.waitForExistence(timeout: 3), "Simulated tx amount field must exist", file: file, line: line)
            typeText(amount, into: amountField, in: app, file: file, line: line)
        }
        if let category {
            needsSubmit = true
            let catPicker = element(app, id: "picker_tx_category", labelFallback: "Category", timeout: 3)
            XCTAssertTrue(catPicker.waitForExistence(timeout: 3), "Simulated tx category picker must exist", file: file, line: line)
            tapElement(catPicker, in: app, file: file, line: line)
            let catOption = textElement(app, containing: category, timeout: 3)
            XCTAssertTrue(catOption.waitForExistence(timeout: 3), "Category option '\(category)' must exist", file: file, line: line)
            tapElement(catOption, in: app, file: file, line: line)
        }
        if let reference {
            needsSubmit = true
            let refField = textFieldElement(app, labelKeywords: ["Reference", "Ref", "UTR"], timeout: 3)
            XCTAssertTrue(refField.waitForExistence(timeout: 3), "Simulated tx reference field must exist", file: file, line: line)
            typeText(reference, into: refField, in: app, file: file, line: line)
        }
        if isRefund {
            needsSubmit = true
            let refundToggle = switchElement(app, labelKeywords: ["Refund", "Reversal"], timeout: 3)
            XCTAssertTrue(refundToggle.waitForExistence(timeout: 3), "Simulated tx refund/reversal switch must exist", file: file, line: line)
            toggleSwitch(refundToggle, desiredOn: true, in: app, file: file, line: line)
        }

        if needsSubmit {
            let confirmSim = app.buttons.matching(
                NSPredicate(format: "label CONTAINS[c] 'Simulate' OR label CONTAINS[c] 'Add Transaction' OR label CONTAINS[c] 'Submit' OR label CONTAINS[c] 'Save'")
            ).firstMatch
            XCTAssertTrue(confirmSim.waitForExistence(timeout: 3), "Simulate transaction submit button must exist", file: file, line: line)
            tapElement(confirmSim, in: app, file: file, line: line)
        }

        let list = element(app, id: E2EID.listTransactions, labelFallback: "Transactions", timeout: 5)
        XCTAssertTrue(list.waitForExistence(timeout: 5), "Transactions list must be visible after simulation", file: file, line: line)
    }

    static func setMarketDataUnavailable(
        _ app: XCUIApplication,
        unavailable: Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        selectTab(app, title: E2ETabs.profile, id: E2EID.tabProfile, file: file, line: line)
        let toggle = switchElement(
            app,
            id: E2EFieldHints.marketDataUnavailableID,
            labelKeywords: E2EFieldHints.marketDataUnavailableKeywords,
            timeout: 3
        )
        _ = scrollToElement(toggle, in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 3), "Market data unavailable toggle must exist in Profile", file: file, line: line)
        toggleSwitch(toggle, desiredOn: unavailable, in: app, file: file, line: line)
    }

    // MARK: - Pure Decimal Parsing & Financial Assertions

    static func extractINRDecimal(from text: String) -> Decimal? {
        extractAllINRDecimals(from: text).first
    }

    static func extractAllINRDecimals(from text: String) -> [Decimal] {
        var results: [Decimal] = []
        let pattern = #"(-?\s*₹\s*[0-9,]+(?:\.[0-9]+)?|₹\s*-\s*[0-9,]+(?:\.[0-9]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return results }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: nsRange)

        for match in matches {
            guard let range = Range(match.range, in: text) else { continue }
            let rawToken = String(text[range])
            let cleaned = rawToken
                .replacingOccurrences(of: "₹", with: "")
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: " ", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty,
               let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) {
                results.append(decimal)
            }
        }
        return results
    }

    static func extractLabeledINRDecimal(from text: String, labelKeywords: [String]) -> Decimal? {
        let segments = text
            .components(separatedBy: CharacterSet(charactersIn: "|\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for keyword in labelKeywords {
            let loweredKeyword = keyword.lowercased()
            for segment in segments {
                if segment.lowercased().contains(loweredKeyword),
                   let amount = extractAllINRDecimals(from: segment).first {
                    return amount
                }
            }
        }

        for keyword in labelKeywords {
            let loweredKeyword = keyword.lowercased()
            for index in segments.indices {
                if segments[index].lowercased().contains(loweredKeyword),
                   index + 1 < segments.count,
                   let amount = extractAllINRDecimals(from: segments[index + 1]).first {
                    return amount
                }
            }
        }
        return nil
    }

    static func extractUnitsDecimal(from text: String) -> Decimal? {
        let patterns = [
            #"([0-9,]+(?:\.[0-9]+)?)\s*(?:units?|GOLDBEES)"#,
            #"units?(?:\s+held)?\s*:?\s*([0-9,]+(?:\.[0-9]+)?)"#
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
            if let match = regex.firstMatch(in: text, range: nsRange),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: text) {
                let cleaned = String(text[range])
                    .replacingOccurrences(of: ",", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) {
                    return decimal
                }
            }
        }
        return nil
    }

    static func extractPercentageDecimal(from text: String) -> Decimal? {
        let pattern = #"([+-]?[0-9,]+(?:\.[0-9]+)?)\s*%"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        let cleaned = String(text[range])
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "+", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func assertNoProhibitedClaims(
        in text: String,
        context: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let segments = text
            .lowercased()
            .components(separatedBy: CharacterSet(charactersIn: "|\n.!?;:"))

        let negationPattern = #"\b(not|never|no|cannot|can't|won't|will not|does not|doesn't|do not|don't|without|neither|nor|prohibited)\b"#
        guard let negationRegex = try? NSRegularExpression(pattern: negationPattern) else { return }

        for segment in segments {
            let clauses = splitCompoundClauses(segment)
            for clause in clauses {
                for claim in E2ECopy.forbiddenAffirmativeClaims {
                    var searchStart = clause.startIndex
                    while let matchRange = clause.range(of: claim, range: searchStart..<clause.endIndex) {
                        let prefix = String(clause[..<matchRange.lowerBound])
                        let prefixWords = prefix
                            .split(whereSeparator: { $0.isWhitespace })
                            .suffix(6)
                            .joined(separator: " ")
                        let nsRange = NSRange(prefixWords.startIndex..<prefixWords.endIndex, in: prefixWords)
                        let isNegated = negationRegex.firstMatch(in: prefixWords, range: nsRange) != nil
                        if !isNegated {
                            XCTFail(
                                "Compliance violation in \(context): found unnegated prohibited claim '\(claim)' in clause '\(clause.trimmingCharacters(in: .whitespaces))'.",
                                file: file,
                                line: line
                            )
                        }
                        searchStart = matchRange.upperBound
                    }
                }
            }
        }
    }

    private static func splitCompoundClauses(_ segment: String) -> [String] {
        var result = [segment]
        for separator in [" and ", " & ", " but ", ","] {
            result = result.flatMap { $0.components(separatedBy: separator) }
        }
        return result
    }
}
