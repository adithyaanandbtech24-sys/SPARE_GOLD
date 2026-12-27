import Foundation

public enum RuleType: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case percentage = "Percentage"
    case fixed = "Fixed"
    case roundUp = "Round-Up"

    public var id: String { rawValue }
}

public enum RuleStatus: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case draft = "Draft"
    case active = "Active"
    case paused = "Paused"
}

public enum RoundUpMultiple: Int, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case ten = 10
    case fifty = 50
    case hundred = 100

    public var id: Int { rawValue }
    public var decimalValue: Decimal { Decimal(rawValue) }
    public var displayLabel: String { "Next ₹\(rawValue)" }
}

public struct AllocationRule: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID
    public var name: String
    public var category: SpendCategory
    public var ruleType: RuleType
    public var percentageValue: Decimal?
    public var fixedAmount: Decimal?
    public var roundUpMultiple: RoundUpMultiple?
    public var dailyCap: Decimal?
    public var monthlyCap: Decimal?
    public var excludedCategories: Set<SpendCategory>
    public var status: RuleStatus
    public var version: Int
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        userId: UUID,
        name: String,
        category: SpendCategory,
        ruleType: RuleType,
        percentageValue: Decimal? = nil,
        fixedAmount: Decimal? = nil,
        roundUpMultiple: RoundUpMultiple? = nil,
        dailyCap: Decimal? = nil,
        monthlyCap: Decimal? = nil,
        excludedCategories: Set<SpendCategory> = [],
        status: RuleStatus = .active,
        version: Int = 1,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.name = name
        self.category = category
        self.ruleType = ruleType
        self.percentageValue = percentageValue
        self.fixedAmount = fixedAmount
        self.roundUpMultiple = roundUpMultiple
        self.dailyCap = dailyCap
        self.monthlyCap = monthlyCap
        self.excludedCategories = excludedCategories
        self.status = status
        self.version = version
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func hasParameterChanges(comparedTo other: AllocationRule) -> Bool {
        category != other.category
            || ruleType != other.ruleType
            || percentageValue != other.percentageValue
            || fixedAmount != other.fixedAmount
            || roundUpMultiple != other.roundUpMultiple
            || dailyCap != other.dailyCap
            || monthlyCap != other.monthlyCap
            || excludedCategories != other.excludedCategories
    }
}
