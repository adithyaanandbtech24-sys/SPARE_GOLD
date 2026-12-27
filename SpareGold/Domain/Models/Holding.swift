import Foundation

public enum PortfolioTimeframe: String, Sendable, Codable, Equatable, Hashable, CaseIterable, Identifiable {
    case oneWeek = "1W"
    case oneMonth = "1M"
    case threeMonths = "3M"
    case sixMonths = "6M"
    case oneYear = "1Y"
    case all = "ALL"

    public var id: String { rawValue }
}

public struct GoldBeesQuote: Sendable, Codable, Equatable, Hashable {
    public let symbol: String
    public let name: String
    public let pricePerUnit: Decimal
    public let estimatedChargesForOneUnit: Decimal
    public let timestamp: Date
    public let isSimulated: Bool

    public var oneUnitThreshold: Decimal {
        pricePerUnit + estimatedChargesForOneUnit
    }

    public init(
        symbol: String = "GOLDBEES",
        name: String = "Nippon India ETF Gold BeES",
        pricePerUnit: Decimal,
        estimatedChargesForOneUnit: Decimal,
        timestamp: Date = Date(),
        isSimulated: Bool = true
    ) {
        self.symbol = symbol
        self.name = name
        self.pricePerUnit = pricePerUnit
        self.estimatedChargesForOneUnit = estimatedChargesForOneUnit
        self.timestamp = timestamp
        self.isSimulated = isSimulated
    }
}

public struct PortfolioDataPoint: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let date: Date
    public let portfolioValue: Decimal
    public let investedValue: Decimal
    public let unitPrice: Decimal
    public let isSimulated: Bool

    public init(
        id: UUID = UUID(),
        date: Date,
        portfolioValue: Decimal,
        investedValue: Decimal,
        unitPrice: Decimal,
        isSimulated: Bool = true
    ) {
        self.id = id
        self.date = date
        self.portfolioValue = portfolioValue
        self.investedValue = investedValue
        self.unitPrice = unitPrice
        self.isSimulated = isSimulated
    }
}

public struct Holding: Identifiable, Sendable, Codable, Equatable, Hashable {
    public let id: UUID
    public let userId: UUID
    public let symbol: String
    public let name: String
    public var totalUnits: Decimal
    public var averagePurchasePrice: Decimal
    public var totalInvestedCost: Decimal
    public var currentMarketPrice: Decimal
    public var lastUpdatedAt: Date
    public let isSimulated: Bool

    public var currentMarketValue: Decimal {
        totalUnits * currentMarketPrice
    }

    public var gainLoss: Decimal {
        currentMarketValue - totalInvestedCost
    }

    public var gainLossPercentage: Decimal {
        guard totalInvestedCost > Decimal(0) else { return Decimal(0) }
        return (gainLoss / totalInvestedCost) * Decimal(100)
    }

    public init(
        id: UUID = UUID(),
        userId: UUID,
        symbol: String = "GOLDBEES",
        name: String = "Nippon India ETF Gold BeES",
        totalUnits: Decimal,
        averagePurchasePrice: Decimal,
        totalInvestedCost: Decimal,
        currentMarketPrice: Decimal,
        lastUpdatedAt: Date = Date(),
        isSimulated: Bool = true
    ) {
        self.id = id
        self.userId = userId
        self.symbol = symbol
        self.name = name
        self.totalUnits = totalUnits
        self.averagePurchasePrice = averagePurchasePrice
        self.totalInvestedCost = totalInvestedCost
        self.currentMarketPrice = currentMarketPrice
        self.lastUpdatedAt = lastUpdatedAt
        self.isSimulated = isSimulated
    }
}
