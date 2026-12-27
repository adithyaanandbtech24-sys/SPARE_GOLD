import Foundation

public enum OrderStatus: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case created = "Created"
    case submitted = "Submitted"
    case acknowledged = "Acknowledged"
    case partiallyFilled = "Partially Filled"
    case filled = "Filled"
    case rejected = "Rejected"
    case cancelled = "Cancelled"
    case reversed = "Reversed"

    public var id: String { rawValue }
}

public struct OrderStatusEvent: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let status: OrderStatus
    public let timestamp: Date
    public let note: String?
    public let filledUnitsAtEvent: Decimal

    public init(
        id: UUID = UUID(),
        status: OrderStatus,
        timestamp: Date = Date(),
        note: String? = nil,
        filledUnitsAtEvent: Decimal = Decimal(0)
    ) {
        self.id = id
        self.status = status
        self.timestamp = timestamp
        self.note = note
        self.filledUnitsAtEvent = filledUnitsAtEvent
    }
}

public struct InvestmentOrder: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID
    public let idempotencyKey: String
    public let symbol: String
    public var requestedUnits: Decimal
    public var filledUnits: Decimal
    public var pricePerUnit: Decimal
    public var estimatedCharges: Decimal
    public var totalOrderAmount: Decimal
    public var filledAmount: Decimal
    public var reservedPendingAmount: Decimal
    public var status: OrderStatus
    public var statusHistory: [OrderStatusEvent]
    public var rejectionReason: String?
    public let isSimulated: Bool
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        userId: UUID,
        idempotencyKey: String,
        symbol: String = "GOLDBEES",
        requestedUnits: Decimal,
        filledUnits: Decimal = Decimal(0),
        pricePerUnit: Decimal,
        estimatedCharges: Decimal,
        totalOrderAmount: Decimal,
        filledAmount: Decimal = Decimal(0),
        reservedPendingAmount: Decimal,
        status: OrderStatus = .created,
        statusHistory: [OrderStatusEvent] = [],
        rejectionReason: String? = nil,
        isSimulated: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.idempotencyKey = idempotencyKey
        self.symbol = symbol
        self.requestedUnits = requestedUnits
        self.filledUnits = filledUnits
        self.pricePerUnit = pricePerUnit
        self.estimatedCharges = estimatedCharges
        self.totalOrderAmount = totalOrderAmount
        self.filledAmount = filledAmount
        self.reservedPendingAmount = reservedPendingAmount
        self.status = status
        self.statusHistory = statusHistory
        self.rejectionReason = rejectionReason
        self.isSimulated = isSimulated
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
