import Foundation

public struct BalanceSummary: Sendable, Codable, Equatable, Hashable {
    public let calculatedAllocation: Decimal
    public let rawPendingGold: Decimal
    public let totalAllocatedNet: Decimal
    public let totalReservedOrSettledOrders: Decimal
    public let availableFunding: Decimal
    public let investedHoldings: Decimal
    public let totalInvestedCost: Decimal
    public let totalUnitsHeld: Decimal
    public let gainLoss: Decimal
    public let gainLossPercentage: Decimal
    public let oneUnitThreshold: Decimal?
    public let isThresholdReached: Bool
    public let maxAffordableUnits: Decimal
    public let thresholdProgress: Decimal
    public let isMarketDataUnavailable: Bool

    public init(
        calculatedAllocation: Decimal,
        rawPendingGold: Decimal,
        totalAllocatedNet: Decimal,
        totalReservedOrSettledOrders: Decimal,
        availableFunding: Decimal,
        investedHoldings: Decimal,
        totalInvestedCost: Decimal,
        totalUnitsHeld: Decimal,
        gainLoss: Decimal,
        gainLossPercentage: Decimal,
        oneUnitThreshold: Decimal?,
        isThresholdReached: Bool,
        maxAffordableUnits: Decimal,
        thresholdProgress: Decimal,
        isMarketDataUnavailable: Bool
    ) {
        self.calculatedAllocation = calculatedAllocation
        self.rawPendingGold = rawPendingGold
        self.totalAllocatedNet = totalAllocatedNet
        self.totalReservedOrSettledOrders = totalReservedOrSettledOrders
        self.availableFunding = availableFunding
        self.investedHoldings = investedHoldings
        self.totalInvestedCost = totalInvestedCost
        self.totalUnitsHeld = totalUnitsHeld
        self.gainLoss = gainLoss
        self.gainLossPercentage = gainLossPercentage
        self.oneUnitThreshold = oneUnitThreshold
        self.isThresholdReached = isThresholdReached
        self.maxAffordableUnits = maxAffordableUnits
        self.thresholdProgress = thresholdProgress
        self.isMarketDataUnavailable = isMarketDataUnavailable
    }
}

public struct MonthlyActivitySummary: Sendable, Codable, Equatable, Hashable {
    public let totalSpending: Decimal
    public let eligibleSpending: Decimal
    public let calculatedAllocations: Decimal
    public let monthlyBudget: Decimal
    public let remainingBudget: Decimal
    public let budgetUtilisationRatio: Decimal
    public let dailyAllocatedToday: Decimal
    public let remainingDailyLimit: Decimal

    public init(
        totalSpending: Decimal,
        eligibleSpending: Decimal,
        calculatedAllocations: Decimal,
        monthlyBudget: Decimal,
        remainingBudget: Decimal,
        budgetUtilisationRatio: Decimal,
        dailyAllocatedToday: Decimal,
        remainingDailyLimit: Decimal
    ) {
        self.totalSpending = totalSpending
        self.eligibleSpending = eligibleSpending
        self.calculatedAllocations = calculatedAllocations
        self.monthlyBudget = monthlyBudget
        self.remainingBudget = remainingBudget
        self.budgetUtilisationRatio = budgetUtilisationRatio
        self.dailyAllocatedToday = dailyAllocatedToday
        self.remainingDailyLimit = remainingDailyLimit
    }
}

public struct BalanceSummaryService: Sendable {
    private let orderExecutionEngine: OrderExecutionEngine
    private let allocationEngine: AllocationEngine

    public init(
        orderExecutionEngine: OrderExecutionEngine = OrderExecutionEngine(),
        allocationEngine: AllocationEngine = AllocationEngine()
    ) {
        self.orderExecutionEngine = orderExecutionEngine
        self.allocationEngine = allocationEngine
    }

    public func summarize(
        ledgerEntries: [AllocationEntry],
        orders: [InvestmentOrder],
        holding: Holding?,
        quote: GoldBeesQuote?,
        baseAvailableFunding: Decimal,
        chargesForUnits: (Decimal, Decimal) -> Decimal = OrderExecutionEngine.defaultEstimatedCharges
    ) -> BalanceSummary {
        let totalAllocatedNet = AllocationEngine.roundToPaise(
            ledgerEntries.reduce(Decimal(0)) { $0 + $1.amount }
        )
        let totalReservedOrSettled = AllocationEngine.roundToPaise(
            orders.reduce(Decimal(0)) { $0 + $1.reservedPendingAmount }
        )
        let rawPending = AllocationEngine.roundToPaise(totalAllocatedNet - totalReservedOrSettled)
        let calculatedAllocation = max(Decimal(0), rawPending)

        // Available funding is maintained directly by UserPreferencesRepository (debited/credited
        // on order creation/rejection/cancellation/reversal), so do not double-subtract reservedPendingAmount.
        let availableFunding = max(Decimal(0), AllocationEngine.roundToPaise(baseAvailableFunding))

        let totalUnitsHeld = holding?.totalUnits ?? Decimal(0)
        let totalInvestedCost = AllocationEngine.roundToPaise(holding?.totalInvestedCost ?? Decimal(0))
        let effectivePrice = quote?.pricePerUnit ?? holding?.currentMarketPrice ?? Decimal(0)
        let investedHoldings = AllocationEngine.roundToPaise(totalUnitsHeld * effectivePrice)
        let gainLoss = AllocationEngine.roundToPaise(investedHoldings - totalInvestedCost)
        let gainLossPercentage: Decimal
        if totalInvestedCost > Decimal(0) {
            gainLossPercentage = AllocationEngine.roundToPaise((gainLoss / totalInvestedCost) * Decimal(100))
        } else {
            gainLossPercentage = Decimal(0)
        }

        let oneUnitThreshold = quote.map { orderExecutionEngine.oneUnitThreshold(for: $0) }
        let isThresholdReached: Bool
        let maxAffordableUnits: Decimal
        let thresholdProgress: Decimal

        if let quote, let threshold = oneUnitThreshold, threshold > Decimal(0) {
            isThresholdReached = calculatedAllocation >= threshold && availableFunding >= threshold
            maxAffordableUnits = orderExecutionEngine.maxAffordableWholeUnits(
                pendingGold: calculatedAllocation,
                availableFunding: availableFunding,
                quote: quote,
                chargesForUnits: chargesForUnits
            )
            thresholdProgress = min(Decimal(1), max(Decimal(0), calculatedAllocation / threshold))
        } else {
            isThresholdReached = false
            maxAffordableUnits = Decimal(0)
            thresholdProgress = Decimal(0)
        }

        return BalanceSummary(
            calculatedAllocation: calculatedAllocation,
            rawPendingGold: rawPending,
            totalAllocatedNet: totalAllocatedNet,
            totalReservedOrSettledOrders: totalReservedOrSettled,
            availableFunding: availableFunding,
            investedHoldings: investedHoldings,
            totalInvestedCost: totalInvestedCost,
            totalUnitsHeld: totalUnitsHeld,
            gainLoss: gainLoss,
            gainLossPercentage: gainLossPercentage,
            oneUnitThreshold: oneUnitThreshold,
            isThresholdReached: isThresholdReached,
            maxAffordableUnits: maxAffordableUnits,
            thresholdProgress: thresholdProgress,
            isMarketDataUnavailable: quote == nil
        )
    }

    public func summarize(
        ledgerEntries: [AllocationEntry],
        orders: [InvestmentOrder],
        holding: Holding?,
        quote: GoldBeesQuote?,
        baseAvailableFunding: Decimal,
        chargesForUnits: @Sendable (Decimal, Decimal) async -> Decimal
    ) async -> BalanceSummary {
        let totalAllocatedNet = AllocationEngine.roundToPaise(
            ledgerEntries.reduce(Decimal(0)) { $0 + $1.amount }
        )
        let totalReservedOrSettled = AllocationEngine.roundToPaise(
            orders.reduce(Decimal(0)) { $0 + $1.reservedPendingAmount }
        )
        let rawPending = AllocationEngine.roundToPaise(totalAllocatedNet - totalReservedOrSettled)
        let calculatedAllocation = max(Decimal(0), rawPending)
        let availableFunding = max(Decimal(0), AllocationEngine.roundToPaise(baseAvailableFunding))

        let totalUnitsHeld = holding?.totalUnits ?? Decimal(0)
        let totalInvestedCost = AllocationEngine.roundToPaise(holding?.totalInvestedCost ?? Decimal(0))
        let effectivePrice = quote?.pricePerUnit ?? holding?.currentMarketPrice ?? Decimal(0)
        let investedHoldings = AllocationEngine.roundToPaise(totalUnitsHeld * effectivePrice)
        let gainLoss = AllocationEngine.roundToPaise(investedHoldings - totalInvestedCost)
        let gainLossPercentage: Decimal
        if totalInvestedCost > Decimal(0) {
            gainLossPercentage = AllocationEngine.roundToPaise((gainLoss / totalInvestedCost) * Decimal(100))
        } else {
            gainLossPercentage = Decimal(0)
        }

        let oneUnitThreshold = quote.map { orderExecutionEngine.oneUnitThreshold(for: $0) }
        let isThresholdReached: Bool
        let maxAffordableUnits: Decimal
        let thresholdProgress: Decimal

        if let quote, let threshold = oneUnitThreshold, threshold > Decimal(0) {
            isThresholdReached = calculatedAllocation >= threshold && availableFunding >= threshold
            maxAffordableUnits = await orderExecutionEngine.maxAffordableWholeUnits(
                pendingGold: calculatedAllocation,
                availableFunding: availableFunding,
                quote: quote,
                chargesForUnits: chargesForUnits
            )
            thresholdProgress = min(Decimal(1), max(Decimal(0), calculatedAllocation / threshold))
        } else {
            isThresholdReached = false
            maxAffordableUnits = Decimal(0)
            thresholdProgress = Decimal(0)
        }

        return BalanceSummary(
            calculatedAllocation: calculatedAllocation,
            rawPendingGold: rawPending,
            totalAllocatedNet: totalAllocatedNet,
            totalReservedOrSettledOrders: totalReservedOrSettled,
            availableFunding: availableFunding,
            investedHoldings: investedHoldings,
            totalInvestedCost: totalInvestedCost,
            totalUnitsHeld: totalUnitsHeld,
            gainLoss: gainLoss,
            gainLossPercentage: gainLossPercentage,
            oneUnitThreshold: oneUnitThreshold,
            isThresholdReached: isThresholdReached,
            maxAffordableUnits: maxAffordableUnits,
            thresholdProgress: thresholdProgress,
            isMarketDataUnavailable: quote == nil
        )
    }

    public func monthlyActivitySummary(
        user: User,
        transactions: [Transaction],
        rules: [AllocationRule],
        ledgerEntries: [AllocationEntry],
        referenceDate: Date = Date()
    ) -> MonthlyActivitySummary {
        let calendar = AllocationEngine.istCalendar

        let monthTransactions = transactions.filter { tx in
            tx.userId == user.id
                && calendar.isDate(tx.timestamp, equalTo: referenceDate, toGranularity: .month)
                && tx.status == .settled
                && !tx.reportedIncorrect
        }

        let totalSpending = AllocationEngine.roundToPaise(
            monthTransactions.reduce(Decimal(0)) { $0 + $1.amount }
        )

        let activeCategories = Set(
            rules
                .filter { $0.status == .active && !$0.excludedCategories.contains($0.category) }
                .map(\.category)
        )
        let eligibleSpending = AllocationEngine.roundToPaise(
            monthTransactions
                .filter { tx in
                    let isCategoryUncertain = tx.needsCategoryConfirmation
                        || (tx.categoryConfidence == .low && !tx.userConfirmedCategory)
                    return activeCategories.contains(tx.category) && !isCategoryUncertain
                }
                .reduce(Decimal(0)) { $0 + $1.amount }
        )

        let calculatedAllocations = allocationEngine.monthlyAllocatedAmount(
            inMonthOf: referenceDate,
            userId: user.id,
            in: ledgerEntries
        )
        let monthlyBudget = user.preferences.monthlyInvestmentBudget
        let remainingBudget = max(Decimal(0), AllocationEngine.roundToPaise(monthlyBudget - calculatedAllocations))
        let utilisationRatio: Decimal
        if monthlyBudget > Decimal(0) {
            utilisationRatio = min(Decimal(1), max(Decimal(0), calculatedAllocations / monthlyBudget))
        } else {
            utilisationRatio = Decimal(0)
        }

        let dailyAllocatedToday = allocationEngine.dailyAllocatedAmount(
            on: referenceDate,
            userId: user.id,
            in: ledgerEntries
        )
        let remainingDailyLimit = max(
            Decimal(0),
            AllocationEngine.roundToPaise(user.preferences.dailyAllocationLimit - dailyAllocatedToday)
        )

        return MonthlyActivitySummary(
            totalSpending: totalSpending,
            eligibleSpending: eligibleSpending,
            calculatedAllocations: calculatedAllocations,
            monthlyBudget: monthlyBudget,
            remainingBudget: remainingBudget,
            budgetUtilisationRatio: utilisationRatio,
            dailyAllocatedToday: dailyAllocatedToday,
            remainingDailyLimit: remainingDailyLimit
        )
    }
}
