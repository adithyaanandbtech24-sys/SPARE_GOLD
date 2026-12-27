import Foundation

public enum OrderExecutionError: Error, LocalizedError, Sendable, Equatable {
    case marketDataUnavailable
    case invalidRequestedUnits
    case invalidQuotePrice
    case insufficientPendingGold(required: Decimal, available: Decimal)
    case insufficientAvailableFunding(required: Decimal, available: Decimal)
    case invalidStatusTransition(from: OrderStatus, to: OrderStatus)
    case invalidPartialFillUnits(requested: Decimal, currentFilled: Decimal, newFilled: Decimal)
    case orderNotFound

    public var errorDescription: String? {
        switch self {
        case .marketDataUnavailable:
            return "Gold BeES market data is temporarily unavailable. Simulated order execution is paused."
        case .invalidRequestedUnits:
            return "Requested units must be a whole integer of at least 1 unit."
        case .invalidQuotePrice:
            return "Market quote price must be positive and finite."
        case .insufficientPendingGold(let required, let available):
            return "Pending Gold ₹\(available) is less than required order total ₹\(required)."
        case .insufficientAvailableFunding(let required, let available):
            return "Available funding ₹\(available) is less than required order total ₹\(required)."
        case .invalidStatusTransition(let from, let to):
            return "Order cannot transition from \(from.rawValue) to \(to.rawValue)."
        case .invalidPartialFillUnits(let requested, let currentFilled, let newFilled):
            return "Partial fill units \(newFilled) must be a whole integer strictly between \(currentFilled) and \(requested)."
        case .orderNotFound:
            return "Investment order could not be found."
        }
    }
}

public struct OrderExecutionEngine: Sendable {
    public init() {}

    public static func defaultEstimatedCharges(forUnits units: Decimal, pricePerUnit: Decimal) -> Decimal {
        let minimumCharge = Decimal(string: "1.50")!
        guard units.isFiniteValue, pricePerUnit.isFiniteValue,
              units > Decimal(0), pricePerUnit > Decimal(0) else {
            return minimumCharge
        }
        let rawFee = (units * pricePerUnit) * Decimal(string: "0.0025")!
        let roundedFee = AllocationEngine.roundToPaise(rawFee)
        return max(minimumCharge, roundedFee)
    }

    public func oneUnitThreshold(for quote: GoldBeesQuote) -> Decimal {
        AllocationEngine.roundToPaise(quote.oneUnitThreshold)
    }

    public func maxAffordableWholeUnits(
        pendingGold: Decimal,
        availableFunding: Decimal,
        quote: GoldBeesQuote,
        chargesForUnits: (Decimal, Decimal) -> Decimal = OrderExecutionEngine.defaultEstimatedCharges
    ) -> Decimal {
        guard pendingGold.isFiniteValue,
              availableFunding.isFiniteValue,
              quote.pricePerUnit.isFiniteValue,
              quote.pricePerUnit > Decimal(0) else {
            return Decimal(0)
        }

        let effectiveBudget = min(pendingGold, availableFunding)
        let threshold = oneUnitThreshold(for: quote)
        guard effectiveBudget >= threshold else {
            return Decimal(0)
        }

        let upperBound = roundDownToWholeUnits(effectiveBudget / quote.pricePerUnit)
        guard upperBound >= Decimal(1) else {
            return Decimal(0)
        }

        if upperBound <= Decimal(200) {
            var candidate = upperBound
            while candidate >= Decimal(1) {
                let charges = AllocationEngine.roundToPaise(chargesForUnits(candidate, quote.pricePerUnit))
                let total = AllocationEngine.roundToPaise((candidate * quote.pricePerUnit) + charges)
                if total <= effectiveBudget {
                    return candidate
                }
                candidate -= Decimal(1)
            }
            return Decimal(0)
        }

        var low = Decimal(1)
        var high = upperBound
        var best = Decimal(0)
        while low <= high {
            let mid = roundDownToWholeUnits((low + high) / Decimal(2))
            let charges = AllocationEngine.roundToPaise(chargesForUnits(mid, quote.pricePerUnit))
            let total = AllocationEngine.roundToPaise((mid * quote.pricePerUnit) + charges)
            if total <= effectiveBudget {
                best = mid
                low = mid + Decimal(1)
            } else {
                high = mid - Decimal(1)
            }
        }
        return best
    }

    public func maxAffordableWholeUnits(
        pendingGold: Decimal,
        availableFunding: Decimal,
        quote: GoldBeesQuote,
        chargesForUnits: @Sendable (Decimal, Decimal) async -> Decimal
    ) async -> Decimal {
        guard pendingGold.isFiniteValue,
              availableFunding.isFiniteValue,
              quote.pricePerUnit.isFiniteValue,
              quote.pricePerUnit > Decimal(0) else {
            return Decimal(0)
        }

        let effectiveBudget = min(pendingGold, availableFunding)
        let threshold = oneUnitThreshold(for: quote)
        guard effectiveBudget >= threshold else {
            return Decimal(0)
        }

        let upperBound = roundDownToWholeUnits(effectiveBudget / quote.pricePerUnit)
        guard upperBound >= Decimal(1) else {
            return Decimal(0)
        }

        if upperBound <= Decimal(200) {
            var candidate = upperBound
            while candidate >= Decimal(1) {
                let charges = AllocationEngine.roundToPaise(await chargesForUnits(candidate, quote.pricePerUnit))
                let total = AllocationEngine.roundToPaise((candidate * quote.pricePerUnit) + charges)
                if total <= effectiveBudget {
                    return candidate
                }
                candidate -= Decimal(1)
            }
            return Decimal(0)
        }

        var low = Decimal(1)
        var high = upperBound
        var best = Decimal(0)
        while low <= high {
            let mid = roundDownToWholeUnits((low + high) / Decimal(2))
            let charges = AllocationEngine.roundToPaise(await chargesForUnits(mid, quote.pricePerUnit))
            let total = AllocationEngine.roundToPaise((mid * quote.pricePerUnit) + charges)
            if total <= effectiveBudget {
                best = mid
                low = mid + Decimal(1)
            } else {
                high = mid - Decimal(1)
            }
        }
        return best
    }

    public func createOrder(
        userId: UUID,
        idempotencyKey: String,
        requestedUnits: Decimal,
        quote: GoldBeesQuote?,
        estimatedCharges: Decimal,
        pendingGoldBalance: Decimal,
        availableFunding: Decimal,
        existingOrders: [InvestmentOrder],
        now: Date = Date()
    ) throws -> InvestmentOrder {
        if let existing = existingOrders.first(where: { $0.idempotencyKey == idempotencyKey }) {
            return existing
        }

        guard let quote else {
            throw OrderExecutionError.marketDataUnavailable
        }
        guard quote.pricePerUnit.isFiniteValue, quote.pricePerUnit > Decimal(0) else {
            throw OrderExecutionError.invalidQuotePrice
        }
        guard requestedUnits.isFiniteValue,
              requestedUnits >= Decimal(1),
              roundDownToWholeUnits(requestedUnits) == requestedUnits else {
            throw OrderExecutionError.invalidRequestedUnits
        }
        guard estimatedCharges.isFiniteValue, estimatedCharges >= Decimal(0) else {
            throw OrderExecutionError.invalidQuotePrice
        }

        let normalizedPrice = AllocationEngine.roundToPaise(quote.pricePerUnit)
        let normalizedCharges = AllocationEngine.roundToPaise(estimatedCharges)
        let totalAmount = AllocationEngine.roundToPaise((requestedUnits * normalizedPrice) + normalizedCharges)

        guard pendingGoldBalance.isFiniteValue, totalAmount <= pendingGoldBalance else {
            throw OrderExecutionError.insufficientPendingGold(
                required: totalAmount,
                available: pendingGoldBalance
            )
        }
        guard availableFunding.isFiniteValue, totalAmount <= availableFunding else {
            throw OrderExecutionError.insufficientAvailableFunding(
                required: totalAmount,
                available: availableFunding
            )
        }

        return InvestmentOrder(
            userId: userId,
            idempotencyKey: idempotencyKey,
            symbol: quote.symbol,
            requestedUnits: requestedUnits,
            filledUnits: Decimal(0),
            pricePerUnit: normalizedPrice,
            estimatedCharges: normalizedCharges,
            totalOrderAmount: totalAmount,
            filledAmount: Decimal(0),
            reservedPendingAmount: totalAmount,
            status: .created,
            statusHistory: [
                OrderStatusEvent(
                    status: .created,
                    timestamp: now,
                    note: "Mock order created for \(requestedUnits) whole unit(s)",
                    filledUnitsAtEvent: Decimal(0)
                )
            ],
            rejectionReason: nil,
            isSimulated: true,
            createdAt: now,
            updatedAt: now
        )
    }

    public func isValidTransition(from currentStatus: OrderStatus, to targetStatus: OrderStatus) -> Bool {
        switch (currentStatus, targetStatus) {
        case (.created, .submitted),
             (.created, .rejected),
             (.created, .cancelled):
            return true
        case (.submitted, .acknowledged),
             (.submitted, .partiallyFilled),
             (.submitted, .filled),
             (.submitted, .rejected),
             (.submitted, .cancelled):
            return true
        case (.acknowledged, .partiallyFilled),
             (.acknowledged, .filled),
             (.acknowledged, .rejected),
             (.acknowledged, .cancelled):
            return true
        case (.partiallyFilled, .partiallyFilled),
             (.partiallyFilled, .filled),
             (.partiallyFilled, .cancelled),
             (.partiallyFilled, .reversed):
            return true
        case (.filled, .reversed):
            return true
        default:
            return false
        }
    }

    public func transition(
        order: InvestmentOrder,
        to targetStatus: OrderStatus,
        filledUnits: Decimal? = nil,
        reason: String? = nil,
        note: String? = nil,
        now: Date = Date()
    ) throws -> InvestmentOrder {
        guard isValidTransition(from: order.status, to: targetStatus) else {
            throw OrderExecutionError.invalidStatusTransition(from: order.status, to: targetStatus)
        }

        var updated = order
        var eventNote = note

        switch targetStatus {
        case .created:
            throw OrderExecutionError.invalidStatusTransition(from: order.status, to: targetStatus)

        case .submitted:
            updated.status = .submitted
            eventNote = eventNote ?? "Mock order submitted"

        case .acknowledged:
            updated.status = .acknowledged
            eventNote = eventNote ?? "Mock order acknowledged"

        case .partiallyFilled:
            guard let newFilled = filledUnits,
                  newFilled.isFiniteValue,
                  roundDownToWholeUnits(newFilled) == newFilled,
                  newFilled > order.filledUnits,
                  newFilled < order.requestedUnits else {
                throw OrderExecutionError.invalidPartialFillUnits(
                    requested: order.requestedUnits,
                    currentFilled: order.filledUnits,
                    newFilled: filledUnits ?? Decimal(-1)
                )
            }
            let proportionalCharges = AllocationEngine.roundToPaise(
                (order.estimatedCharges * newFilled) / order.requestedUnits
            )
            let computedFilledAmount = AllocationEngine.roundToPaise(
                (newFilled * order.pricePerUnit) + proportionalCharges
            )
            updated.filledUnits = newFilled
            updated.filledAmount = min(order.totalOrderAmount, computedFilledAmount)
            updated.reservedPendingAmount = order.totalOrderAmount
            updated.status = .partiallyFilled
            eventNote = eventNote ?? "Partially filled \(newFilled) of \(order.requestedUnits) unit(s)"

        case .filled:
            if let specifiedUnits = filledUnits, specifiedUnits != order.requestedUnits {
                throw OrderExecutionError.invalidPartialFillUnits(
                    requested: order.requestedUnits,
                    currentFilled: order.filledUnits,
                    newFilled: specifiedUnits
                )
            }
            updated.filledUnits = order.requestedUnits
            updated.filledAmount = order.totalOrderAmount
            updated.reservedPendingAmount = order.totalOrderAmount
            updated.status = .filled
            eventNote = eventNote ?? "Mock order filled (\(order.requestedUnits) unit(s))"

        case .rejected:
            updated.status = .rejected
            updated.reservedPendingAmount = Decimal(0)
            updated.filledUnits = Decimal(0)
            updated.filledAmount = Decimal(0)
            let rejectionDetail = reason ?? note ?? "Mock order rejected"
            updated.rejectionReason = rejectionDetail
            eventNote = eventNote ?? rejectionDetail

        case .cancelled:
            updated.status = .cancelled
            if updated.filledUnits > Decimal(0) {
                updated.reservedPendingAmount = updated.filledAmount
                eventNote = eventNote ?? "Cancelled remaining unfilled units; \(updated.filledUnits) unit(s) retained"
            } else {
                updated.reservedPendingAmount = Decimal(0)
                eventNote = eventNote ?? "Mock order cancelled"
            }

        case .reversed:
            guard order.filledUnits > Decimal(0) else {
                throw OrderExecutionError.invalidStatusTransition(from: order.status, to: targetStatus)
            }
            updated.status = .reversed
            updated.reservedPendingAmount = Decimal(0)
            updated.filledUnits = Decimal(0)
            updated.filledAmount = Decimal(0)
            eventNote = eventNote ?? reason ?? "Filled order reversed"
        }

        updated.updatedAt = now
        updated.statusHistory.append(
            OrderStatusEvent(
                status: targetStatus,
                timestamp: now,
                note: eventNote,
                filledUnitsAtEvent: updated.filledUnits
            )
        )
        return updated
    }

    public func reconcileHolding(
        existingHolding: Holding?,
        previousOrder: InvestmentOrder,
        updatedOrder: InvestmentOrder,
        currentMarketPrice: Decimal,
        now: Date = Date()
    ) -> Holding? {
        let deltaUnits = updatedOrder.filledUnits - previousOrder.filledUnits
        let deltaCost = updatedOrder.filledAmount - previousOrder.filledAmount
        let normalizedMarketPrice = AllocationEngine.roundToPaise(currentMarketPrice)

        guard deltaUnits != Decimal(0) || deltaCost != Decimal(0) else {
            return existingHolding
        }

        if deltaUnits > Decimal(0) {
            let oldUnits = existingHolding?.totalUnits ?? Decimal(0)
            let oldAvgPrice = existingHolding?.averagePurchasePrice ?? Decimal(0)
            let oldCost = existingHolding?.totalInvestedCost ?? Decimal(0)

            let newUnits = oldUnits + deltaUnits
            let newTotalCost = AllocationEngine.roundToPaise(oldCost + deltaCost)
            let newAvgPrice: Decimal
            if newUnits > Decimal(0) {
                let weightedNumerator = (oldUnits * oldAvgPrice) + (deltaUnits * updatedOrder.pricePerUnit)
                newAvgPrice = AllocationEngine.roundToPaise(weightedNumerator / newUnits)
            } else {
                newAvgPrice = Decimal(0)
            }

            if var holding = existingHolding {
                holding.totalUnits = newUnits
                holding.averagePurchasePrice = newAvgPrice
                holding.totalInvestedCost = newTotalCost
                holding.currentMarketPrice = normalizedMarketPrice
                holding.lastUpdatedAt = now
                return holding
            } else {
                return Holding(
                    userId: updatedOrder.userId,
                    symbol: updatedOrder.symbol,
                    totalUnits: newUnits,
                    averagePurchasePrice: newAvgPrice,
                    totalInvestedCost: newTotalCost,
                    currentMarketPrice: normalizedMarketPrice,
                    lastUpdatedAt: now,
                    isSimulated: updatedOrder.isSimulated
                )
            }
        } else {
            // Reversal path: deltaUnits < 0
            guard var holding = existingHolding else { return nil }
            let reversedUnits = -deltaUnits
            let reversedCost = -deltaCost

            let newUnits = max(Decimal(0), holding.totalUnits - reversedUnits)
            if newUnits == Decimal(0) {
                holding.totalUnits = Decimal(0)
                holding.averagePurchasePrice = Decimal(0)
                holding.totalInvestedCost = Decimal(0)
            } else {
                let newCost = max(Decimal(0), AllocationEngine.roundToPaise(holding.totalInvestedCost - reversedCost))
                let numerator = max(
                    Decimal(0),
                    (holding.totalUnits * holding.averagePurchasePrice) - (reversedUnits * updatedOrder.pricePerUnit)
                )
                holding.totalUnits = newUnits
                holding.totalInvestedCost = newCost
                holding.averagePurchasePrice = AllocationEngine.roundToPaise(numerator / newUnits)
            }
            holding.currentMarketPrice = normalizedMarketPrice
            holding.lastUpdatedAt = now
            return holding
        }
    }

    private func roundDownToWholeUnits(_ value: Decimal) -> Decimal {
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 0, .down)
        return result
    }
}
