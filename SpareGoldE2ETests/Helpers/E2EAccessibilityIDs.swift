import XCTest

enum E2ELaunchArg {
    static let reset = "--uitest-reset"
    static let seeded = "--uitest-seeded"
}

enum E2ETabs {
    static let home = "Home"
    static let activity = "Activity"
    static let pendingGold = "Pending Gold"
    static let portfolio = "Portfolio"
    static let profile = "Profile"

    static let allTitles: [String] = [home, activity, pendingGold, portfolio, profile]
    static let allIDs: [String] = [
        E2EID.tabHome,
        E2EID.tabActivity,
        E2EID.tabPendingGold,
        E2EID.tabPortfolio,
        E2EID.tabProfile
    ]
}

enum E2EID {
    // Tabs
    static let tabHome = "tab_home"
    static let tabActivity = "tab_activity"
    static let tabPendingGold = "tab_pending_gold"
    static let tabPortfolio = "tab_portfolio"
    static let tabProfile = "tab_profile"

    // Onboarding & Auth
    static let btnGetStarted = "btn_get_started"
    static let btnAlreadyHaveAccount = "btn_already_have_account"
    static let fieldFullName = "field_full_name"
    static let fieldEmail = "field_email"
    static let fieldMobile = "field_mobile"
    static let fieldPassword = "field_password"
    static let btnTogglePassword = "btn_toggle_password"
    static let toggleTerms = "toggle_terms"
    static let btnCreateAccount = "btn_create_account"
    static let fieldOTP = "field_otp"
    static let btnVerifyOTP = "btn_verify_otp"
    static let toggleRiskAck = "toggle_risk_ack"
    static let btnContinueIntro = "btn_continue_intro"
    static let btnSavePreferences = "btn_save_preferences"
    static let btnLoginSubmit = "btn_login_submit"

    // Home Dashboard
    static let cardPortfolioOverview = "card_portfolio_overview"
    static let cardPendingGold = "card_pending_gold"
    static let btnViewPendingGold = "btn_view_pending_gold"
    static let cardMonthlyActivity = "card_monthly_activity"
    static let btnQuickAddRule = "btn_quick_add_rule"
    static let btnQuickViewActivity = "btn_quick_view_activity"
    static let btnQuickPauseAll = "btn_quick_pause_all"
    static let btnQuickViewPortfolio = "btn_quick_view_portfolio"
    static let btnNotifications = "btn_notifications"

    // Rule Studio
    static let btnAddRule = "btn_add_rule"
    static let btnPauseAllRules = "btn_pause_all_rules"
    static let pickerRuleCategory = "picker_rule_category"
    static let pickerRuleType = "picker_rule_type"
    static let fieldRuleValue = "field_rule_value"
    static let btnActivateRule = "btn_activate_rule"
    static let btnSaveDraft = "btn_save_draft"

    // Activity Feed & Detail
    static let summaryActivity = "summary_activity"
    static let btnSimulateTx = "btn_simulate_tx"
    static let listTransactions = "list_transactions"
    static let btnCorrectCategory = "btn_correct_category"
    static let btnConfirmCategory = "btn_confirm_category"
    static let btnReportIncorrect = "btn_report_incorrect"

    // Pending Gold & Portfolio
    static let bucketCalculatedAllocation = "bucket_calculated_allocation"
    static let bucketAvailableFunding = "bucket_available_funding"
    static let bucketInvestedHoldings = "bucket_invested_holdings"
    static let btnReviewInvestment = "btn_review_investment"
    static let btnConfirmMockOrder = "btn_confirm_mock_order"
    static let pickerTimeframe = "picker_timeframe"
    static let listOrders = "list_orders"

    // Profile & Settings
    static let btnProfilePauseAll = "btn_profile_pause_all"
    static let btnDeleteSimulatedData = "btn_delete_simulated_data"
    static let btnDisconnectDataSource = "btn_disconnect_data_source"
    static let btnLogout = "btn_logout"
    static let btnDeleteAccount = "btn_delete_account"
}

enum E2EFieldHints {
    static let monthlyBudgetID = "field_monthly_budget"
    static let monthlyBudgetKeywords = ["Monthly Investment Budget", "Monthly Budget", "Monthly"]

    static let cashBufferID = "field_cash_buffer"
    static let cashBufferKeywords = ["Minimum Cash Buffer", "Cash Buffer", "Buffer"]

    static let dailyLimitID = "field_daily_limit"
    static let dailyLimitKeywords = ["Daily Allocation Limit", "Daily Limit", "Daily"]

    static let marketDataUnavailableID = "toggle_market_data_unavailable"
    static let marketDataUnavailableKeywords = ["Market Data", "Market", "Unavailable"]

    static let dailyCapKeywords = ["Daily Cap", "Daily Limit"]
    static let monthlyCapKeywords = ["Monthly Cap", "Monthly Limit"]
    static let ruleExclusionKeywords = ["Exclud", "Exclusion"]
}

enum E2ECopy {
    static let brandName = "SpareGold"
    static let tagline = "Small habits. Smarter gold investing."
    static let seededUserName = "Aarav Sharma"
    static let etfTicker = "GOLDBEES"
    static let etfDisplayName = "Gold BeES"

    static let categories: [String] = [
        "Food & Dining",
        "Groceries",
        "Shopping",
        "Transport",
        "Entertainment",
        "Travel",
        "Subscriptions",
        "Other"
    ]

    static let roundUpDenominations: [String] = ["10", "50", "100"]

    static let orderStatuses: [String] = [
        "Created",
        "Submitted",
        "Acknowledged",
        "Partially Filled",
        "Filled",
        "Rejected",
        "Cancelled",
        "Reversed"
    ]

    static let timeframes: [String] = ["1W", "1M", "3M", "6M", "1Y", "ALL"]

    static let bucketCalculatedAllocation = "Calculated Allocation"
    static let bucketAvailableFunding = "Available Funding"
    static let bucketInvestedHoldings = "Invested Holdings"

    static let notificationEventKeywords: [String] = [
        "allocation",
        "budget",
        "daily limit",
        "paused",
        "refund",
        "threshold",
        "submitted",
        "completed",
        "rejected",
        "market data"
    ]

    static let requiredDisclosureKeywords: [String] = [
        "not guaranteed",
        "not owned gold",
        "not cash",
        "simulat"
    ]

    static let forbiddenAffirmativeClaims: [String] = [
        "returns are guaranteed",
        "guaranteed returns",
        "guarantee returns",
        "guarantees returns",
        "owned gold",
        "cash held",
        "brokerage password",
        "real investment order",
        "actual upi transaction"
    ]
}
