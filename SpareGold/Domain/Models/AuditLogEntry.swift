import Foundation

public enum AuditAction: String, Sendable, Codable, Equatable, Hashable, CaseIterable {
    case accountRegistered
    case userLoggedIn
    case otpVerified
    case riskAcknowledged
    case preferencesUpdated
    case ruleCreated
    case ruleUpdated
    case rulePaused
    case ruleResumed
    case ruleDeleted
    case globalRulesPausedToggled
    case transactionIngested
    case transactionDuplicateBlocked
    case transactionCategoryCorrected
    case transactionReportedIncorrect
    case orderCreated
    case orderStatusChanged
    case orderDuplicateBlocked
    case dataSourceConnected
    case dataSourceDisconnected
    case simulatedDataDeleted
    case userLoggedOut
    case accountDeleted
}

public struct AuditLogEntry: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID?
    public let action: AuditAction
    public let detail: String
    public let entityId: UUID?
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        userId: UUID? = nil,
        action: AuditAction,
        detail: String,
        entityId: UUID? = nil,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.action = action
        self.detail = detail
        self.entityId = entityId
        self.timestamp = timestamp
    }
}
