import Foundation

public enum LocalStoreError: Error, LocalizedError, Sendable, Equatable {
    case nonFiniteDecimal(field: String)
    case corruptedPersistenceFile(String)
    case ioFailure(String)

    public var errorDescription: String? {
        switch self {
        case .nonFiniteDecimal(let field):
            return "Cannot persist non-finite Decimal value for \(field)."
        case .corruptedPersistenceFile(let detail):
            return "Persistence file is corrupted: \(detail)"
        case .ioFailure(let detail):
            return "Local persistence I/O error: \(detail)"
        }
    }
}

public struct AppDatabaseSnapshot: Sendable, Codable, Equatable {
    public var schemaVersion: Int
    public var user: User?
    public var rules: [AllocationRule]
    public var transactions: [Transaction]
    public var ledgerEntries: [AllocationEntry]
    public var nextLedgerSequence: Int64
    public var orders: [InvestmentOrder]
    public var holding: Holding?
    public var simulatedFundingBalance: Decimal
    public var notifications: [AppNotification]
    public var notificationPreferences: NotificationPreferences
    public var auditLogs: [AuditLogEntry]
    public var lastUpdatedAt: Date

    public init(
        schemaVersion: Int = 1,
        user: User? = nil,
        rules: [AllocationRule] = [],
        transactions: [Transaction] = [],
        ledgerEntries: [AllocationEntry] = [],
        nextLedgerSequence: Int64 = 1,
        orders: [InvestmentOrder] = [],
        holding: Holding? = nil,
        simulatedFundingBalance: Decimal = Decimal(10000),
        notifications: [AppNotification] = [],
        notificationPreferences: NotificationPreferences = NotificationPreferences(),
        auditLogs: [AuditLogEntry] = [],
        lastUpdatedAt: Date = Date()
    ) {
        self.schemaVersion = schemaVersion
        self.user = user
        self.rules = rules
        self.transactions = transactions
        self.ledgerEntries = ledgerEntries
        self.nextLedgerSequence = nextLedgerSequence
        self.orders = orders
        self.holding = holding
        self.simulatedFundingBalance = simulatedFundingBalance
        self.notifications = notifications
        self.notificationPreferences = notificationPreferences
        self.auditLogs = auditLogs
        self.lastUpdatedAt = lastUpdatedAt
    }

    public static var empty: AppDatabaseSnapshot {
        AppDatabaseSnapshot()
    }

    public func validateAllDecimalsFinite() throws {
        if let user {
            try checkFinite(user.preferences.monthlyInvestmentBudget, field: "user.preferences.monthlyInvestmentBudget")
            try checkFinite(user.preferences.minimumCashBuffer, field: "user.preferences.minimumCashBuffer")
            try checkFinite(user.preferences.dailyAllocationLimit, field: "user.preferences.dailyAllocationLimit")
        }

        for (index, rule) in rules.enumerated() {
            if let pct = rule.percentageValue {
                try checkFinite(pct, field: "rules[\(index)].percentageValue")
            }
            if let fixed = rule.fixedAmount {
                try checkFinite(fixed, field: "rules[\(index)].fixedAmount")
            }
            if let dailyCap = rule.dailyCap {
                try checkFinite(dailyCap, field: "rules[\(index)].dailyCap")
            }
            if let monthlyCap = rule.monthlyCap {
                try checkFinite(monthlyCap, field: "rules[\(index)].monthlyCap")
            }
        }

        for (index, tx) in transactions.enumerated() {
            try checkFinite(tx.amount, field: "transactions[\(index)].amount")
            if let balance = tx.availableBalanceSnapshot {
                try checkFinite(balance, field: "transactions[\(index)].availableBalanceSnapshot")
            }
        }

        for (index, entry) in ledgerEntries.enumerated() {
            try checkFinite(entry.amount, field: "ledgerEntries[\(index)].amount")
        }

        for (index, order) in orders.enumerated() {
            try checkFinite(order.requestedUnits, field: "orders[\(index)].requestedUnits")
            try checkFinite(order.filledUnits, field: "orders[\(index)].filledUnits")
            try checkFinite(order.pricePerUnit, field: "orders[\(index)].pricePerUnit")
            try checkFinite(order.estimatedCharges, field: "orders[\(index)].estimatedCharges")
            try checkFinite(order.totalOrderAmount, field: "orders[\(index)].totalOrderAmount")
            try checkFinite(order.filledAmount, field: "orders[\(index)].filledAmount")
            try checkFinite(order.reservedPendingAmount, field: "orders[\(index)].reservedPendingAmount")
            for (eventIdx, event) in order.statusHistory.enumerated() {
                try checkFinite(event.filledUnitsAtEvent, field: "orders[\(index)].statusHistory[\(eventIdx)].filledUnitsAtEvent")
            }
        }

        if let holding {
            try checkFinite(holding.totalUnits, field: "holding.totalUnits")
            try checkFinite(holding.averagePurchasePrice, field: "holding.averagePurchasePrice")
            try checkFinite(holding.totalInvestedCost, field: "holding.totalInvestedCost")
            try checkFinite(holding.currentMarketPrice, field: "holding.currentMarketPrice")
        }

        try checkFinite(simulatedFundingBalance, field: "simulatedFundingBalance")
    }

    private func checkFinite(_ value: Decimal, field: String) throws {
        guard value.isFiniteValue else {
            throw LocalStoreError.nonFiniteDecimal(field: field)
        }
    }
}
