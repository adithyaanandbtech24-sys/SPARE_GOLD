import Foundation

public enum EntryType: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case allocation = "Allocation"
    case evaluationBlocked = "Evaluation Blocked"
    case compensatingReversal = "Compensating Reversal"
}

public enum AllocationOutcome: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case allocated = "Allocated"
    case cappedPartial = "Capped Partial"
    case zeroExactMultiple = "Zero (Exact Round-Up Multiple)"
    case compensatingReversal = "Compensating Reversal"
    case blockedInvalidTransaction = "Blocked: Invalid Transaction"
    case blockedDuplicate = "Blocked: Duplicate Transaction"
    case blockedRefundNoPriorAllocation = "Blocked: Refund Without Prior Allocation"
    case blockedAwaitingCategoryConfirmation = "Deferred: Awaiting Category Confirmation"
    case blockedCategoryIneligible = "Blocked: Category Ineligible"
    case blockedRulePaused = "Blocked: Rule or Global Pause"
    case blockedDailyLimit = "Blocked: Daily Limit Reached"
    case blockedMonthlyLimit = "Blocked: Monthly Rule Limit Reached"
    case blockedMonthlyBudgetExhausted = "Blocked: Monthly Budget Exhausted"
    case blockedCashBuffer = "Blocked: Minimum Cash Buffer"
}

public struct AllocationEntry: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let sequenceNumber: Int64
    public let userId: UUID
    public let transactionId: UUID
    public let transactionReference: String
    public let ruleId: UUID?
    public let ruleVersion: Int?
    public let entryType: EntryType
    public let amount: Decimal
    public let timestamp: Date
    public let outcome: AllocationOutcome
    public let formulaDescription: String
    public let linkedEntryId: UUID?
    public var reservedOrderId: UUID?

    public init(
        id: UUID = UUID(),
        sequenceNumber: Int64 = 0,
        userId: UUID,
        transactionId: UUID,
        transactionReference: String,
        ruleId: UUID? = nil,
        ruleVersion: Int? = nil,
        entryType: EntryType,
        amount: Decimal,
        timestamp: Date = Date(),
        outcome: AllocationOutcome,
        formulaDescription: String,
        linkedEntryId: UUID? = nil,
        reservedOrderId: UUID? = nil
    ) {
        self.id = id
        self.sequenceNumber = sequenceNumber
        self.userId = userId
        self.transactionId = transactionId
        self.transactionReference = transactionReference
        self.ruleId = ruleId
        self.ruleVersion = ruleVersion
        self.entryType = entryType
        self.amount = amount
        self.timestamp = timestamp
        self.outcome = outcome
        self.formulaDescription = formulaDescription
        self.linkedEntryId = linkedEntryId
        self.reservedOrderId = reservedOrderId
    }

    public func withSequenceNumber(_ sequence: Int64) -> AllocationEntry {
        AllocationEntry(
            id: id,
            sequenceNumber: sequence,
            userId: userId,
            transactionId: transactionId,
            transactionReference: transactionReference,
            ruleId: ruleId,
            ruleVersion: ruleVersion,
            entryType: entryType,
            amount: amount,
            timestamp: timestamp,
            outcome: outcome,
            formulaDescription: formulaDescription,
            linkedEntryId: linkedEntryId,
            reservedOrderId: reservedOrderId
        )
    }
}
