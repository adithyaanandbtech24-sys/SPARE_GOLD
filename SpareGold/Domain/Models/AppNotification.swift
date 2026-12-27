import Foundation

public enum NotificationEventType: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case newAllocation = "New Allocation"
    case budgetNearingLimit = "Budget Nearing Limit"
    case dailyLimitReached = "Daily Limit Reached"
    case rulePaused = "Rule Paused"
    case refundDetected = "Refund Detected"
    case investmentThresholdReached = "Investment Threshold Reached"
    case mockOrderSubmitted = "Mock Order Submitted"
    case orderCompleted = "Order Completed"
    case orderRejected = "Order Rejected"
    case marketDataUnavailable = "Market Data Unavailable"

    public var id: String { rawValue }
}

public struct AppNotification: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID
    public let eventType: NotificationEventType
    public let title: String
    public let message: String
    public let timestamp: Date
    public var isRead: Bool
    public let relatedEntityId: UUID?

    public init(
        id: UUID = UUID(),
        userId: UUID,
        eventType: NotificationEventType,
        title: String,
        message: String,
        timestamp: Date = Date(),
        isRead: Bool = false,
        relatedEntityId: UUID? = nil
    ) {
        self.id = id
        self.userId = userId
        self.eventType = eventType
        self.title = title
        self.message = message
        self.timestamp = timestamp
        self.isRead = isRead
        self.relatedEntityId = relatedEntityId
    }
}

public struct NotificationPreferences: Sendable, Codable, Equatable, Hashable {
    public var enabledEvents: Set<NotificationEventType>

    public init(enabledEvents: Set<NotificationEventType> = Set(NotificationEventType.allCases)) {
        self.enabledEvents = enabledEvents
    }

    public func isEnabled(_ event: NotificationEventType) -> Bool {
        enabledEvents.contains(event)
    }
}
