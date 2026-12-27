import Foundation

public enum SpendCategory: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case foodAndDining = "Food & Dining"
    case groceries = "Groceries"
    case shopping = "Shopping"
    case transport = "Transport"
    case entertainment = "Entertainment"
    case travel = "Travel"
    case subscriptions = "Subscriptions"
    case other = "Other"

    public var id: String { rawValue }
}

public enum TransactionStatus: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case settled = "Settled"
    case refunded = "Refunded"
    case reversed = "Reversed"
    case failed = "Failed"
    case cancelled = "Cancelled"
}

public enum CategoryConfidence: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case high = "High"
    case medium = "Medium"
    case low = "Low"
}

public enum DataSourceType: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case simulated = "Simulated"
    case connected = "Connected"
}

public struct Transaction: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID
    public let externalReference: String
    public var merchantName: String
    public var amount: Decimal
    public var currency: String
    public var timestamp: Date
    public var category: SpendCategory
    public var categoryConfidence: CategoryConfidence
    public var needsCategoryConfirmation: Bool
    public var userConfirmedCategory: Bool
    public var status: TransactionStatus
    public var relatedTransactionReference: String?
    public var source: DataSourceType
    public var availableBalanceSnapshot: Decimal?
    public var reportedIncorrect: Bool
    public var incorrectReportReason: String?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        userId: UUID,
        externalReference: String,
        merchantName: String,
        amount: Decimal,
        currency: String = "INR",
        timestamp: Date = Date(),
        category: SpendCategory,
        categoryConfidence: CategoryConfidence = .high,
        needsCategoryConfirmation: Bool = false,
        userConfirmedCategory: Bool = true,
        status: TransactionStatus = .settled,
        relatedTransactionReference: String? = nil,
        source: DataSourceType = .simulated,
        availableBalanceSnapshot: Decimal? = nil,
        reportedIncorrect: Bool = false,
        incorrectReportReason: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.externalReference = externalReference
        self.merchantName = merchantName
        self.amount = amount
        self.currency = currency
        self.timestamp = timestamp
        self.category = category
        self.categoryConfidence = categoryConfidence
        self.needsCategoryConfirmation = needsCategoryConfirmation
        self.userConfirmedCategory = userConfirmedCategory
        self.status = status
        self.relatedTransactionReference = relatedTransactionReference
        self.source = source
        self.availableBalanceSnapshot = availableBalanceSnapshot
        self.reportedIncorrect = reportedIncorrect
        self.incorrectReportReason = incorrectReportReason
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
