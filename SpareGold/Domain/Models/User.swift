import Foundation

public enum AllocationFrequency: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case perTransaction = "Per Transaction"
    case daily = "Daily"
    case weekly = "Weekly"

    public var id: String { rawValue }
}

public struct FinancialPreferences: Sendable, Codable, Equatable, Hashable {
    public var monthlyInvestmentBudget: Decimal
    public var minimumCashBuffer: Decimal
    public var dailyAllocationLimit: Decimal
    public var preferredAllocationFrequency: AllocationFrequency
    public var investmentGoal: String

    public init(
        monthlyInvestmentBudget: Decimal = Decimal(5000),
        minimumCashBuffer: Decimal = Decimal(2000),
        dailyAllocationLimit: Decimal = Decimal(500),
        preferredAllocationFrequency: AllocationFrequency = .perTransaction,
        investmentGoal: String = "Long-Term Gold Reserve"
    ) {
        self.monthlyInvestmentBudget = monthlyInvestmentBudget
        self.minimumCashBuffer = minimumCashBuffer
        self.dailyAllocationLimit = dailyAllocationLimit
        self.preferredAllocationFrequency = preferredAllocationFrequency
        self.investmentGoal = investmentGoal
    }
}

public struct User: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public var fullName: String
    public var email: String
    public var mobileNumber: String
    public var preferences: FinancialPreferences
    public var isOTPVerified: Bool
    public var acceptedTermsAndPrivacy: Bool
    public var acceptedTermsAt: Date?
    public var riskAcknowledged: Bool
    public var riskAcknowledgedAt: Date?
    public var dataSourceConnected: Bool
    public var dataSourceConsentGranted: Bool
    public var globalRulesPaused: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        fullName: String,
        email: String,
        mobileNumber: String,
        preferences: FinancialPreferences = FinancialPreferences(),
        isOTPVerified: Bool = false,
        acceptedTermsAndPrivacy: Bool = false,
        acceptedTermsAt: Date? = nil,
        riskAcknowledged: Bool = false,
        riskAcknowledgedAt: Date? = nil,
        dataSourceConnected: Bool = true,
        dataSourceConsentGranted: Bool = true,
        globalRulesPaused: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.fullName = fullName
        self.email = email
        self.mobileNumber = mobileNumber
        self.preferences = preferences
        self.isOTPVerified = isOTPVerified
        self.acceptedTermsAndPrivacy = acceptedTermsAndPrivacy
        self.acceptedTermsAt = acceptedTermsAt
        self.riskAcknowledged = riskAcknowledged
        self.riskAcknowledgedAt = riskAcknowledgedAt
        self.dataSourceConnected = dataSourceConnected
        self.dataSourceConsentGranted = dataSourceConsentGranted
        self.globalRulesPaused = globalRulesPaused
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
