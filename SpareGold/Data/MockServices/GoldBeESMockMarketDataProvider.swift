import Foundation

public actor GoldBeESMockMarketDataProvider: MarketDataProviderProtocol {
    private var pricePerUnit: Decimal
    private var isUnavailable: Bool

    public init(
        initialPricePerUnit: Decimal = Decimal(string: "68.50")!,
        isUnavailable: Bool = false
    ) {
        self.pricePerUnit = initialPricePerUnit
        self.isUnavailable = isUnavailable
    }

    public func currentGoldBeesQuote() async throws -> GoldBeesQuote? {
        guard !isUnavailable else {
            return nil
        }
        let charges = await estimatedCharges(forUnits: Decimal(1), pricePerUnit: pricePerUnit)
        return GoldBeesQuote(
            symbol: "GOLDBEES",
            name: "Nippon India ETF Gold BeES",
            pricePerUnit: pricePerUnit,
            estimatedChargesForOneUnit: charges,
            timestamp: Date(),
            isSimulated: true
        )
    }

    public func estimatedCharges(forUnits units: Decimal, pricePerUnit: Decimal) async -> Decimal {
        let minimumCharge = Decimal(string: "1.50")!
        guard units > Decimal(0), pricePerUnit > Decimal(0) else {
            return minimumCharge
        }
        let rawFee = (units * pricePerUnit) * Decimal(string: "0.0025")!
        let roundedFee = Self.roundToTwoDecimals(rawFee)
        return max(minimumCharge, roundedFee)
    }

    public func historicalSeries(timeframe: PortfolioTimeframe) async throws -> [PortfolioDataPoint] {
        guard !isUnavailable else {
            return []
        }

        let pointCount: Int
        let dayStep: Int
        switch timeframe {
        case .oneWeek:
            pointCount = 7
            dayStep = 1
        case .oneMonth:
            pointCount = 30
            dayStep = 1
        case .threeMonths:
            pointCount = 13
            dayStep = 7
        case .sixMonths:
            pointCount = 26
            dayStep = 7
        case .oneYear:
            pointCount = 12
            dayStep = 30
        case .all:
            pointCount = 24
            dayStep = 30
        }

        let calendar = Calendar(identifier: .gregorian)
        let anchorDate = Date()
        let baseUnits = Decimal(5)
        let baseInvested = Decimal(string: "326.50")!
        let startPrice = pricePerUnit - Decimal(string: "4.20")!

        var points: [PortfolioDataPoint] = []
        points.reserveCapacity(pointCount)

        for idx in 0..<pointCount {
            let daysAgo = (pointCount - 1 - idx) * dayStep
            let date = calendar.date(byAdding: .day, value: -daysAgo, to: anchorDate) ?? anchorDate
            let progress = pointCount > 1
                ? Decimal(idx) / Decimal(pointCount - 1)
                : Decimal(1)
            let waveOffset = Self.deterministicWaveOffset(index: idx)
            let rawUnitPrice = startPrice + (Decimal(string: "4.20")! * progress) + waveOffset
            let unitPrice = Self.roundToTwoDecimals(max(Decimal(50), rawUnitPrice))
            let portfolioValue = Self.roundToTwoDecimals(unitPrice * baseUnits)

            points.append(
                PortfolioDataPoint(
                    date: date,
                    portfolioValue: portfolioValue,
                    investedValue: baseInvested,
                    unitPrice: unitPrice,
                    isSimulated: true
                )
            )
        }

        return points
    }

    public func setSimulatedUnavailable(_ unavailable: Bool) async {
        isUnavailable = unavailable
    }

    public func setSimulatedPrice(_ newPrice: Decimal) async {
        pricePerUnit = newPrice
    }

    private static func deterministicWaveOffset(index: Int) -> Decimal {
        switch index % 4 {
        case 0: return Decimal(string: "-0.35")!
        case 1: return Decimal(string: "0.20")!
        case 2: return Decimal(string: "0.45")!
        default: return Decimal(string: "-0.15")!
        }
    }

    private static func roundToTwoDecimals(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }
}
