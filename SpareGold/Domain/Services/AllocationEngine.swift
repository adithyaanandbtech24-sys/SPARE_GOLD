import Foundation

public struct AllocationPreview: Sendable, Equatable, Hashable {
    public let amount: Decimal
    public let formulaDescription: String

    public init(amount: Decimal, formulaDescription: String) {
        self.amount = amount
        self.formulaDescription = formulaDescription
    }
}

public struct AllocationEngine: Sendable {
    public static let istTimeZone: TimeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!

    public static var istCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = istTimeZone
        return calendar
    }

    public init() {}

    public static func roundToPaise(_ value: Decimal) -> Decimal {
        guard value.isFiniteValue else { return Decimal(0) }
        var source = value
        var result = Decimal()
        NSDecimalRound(&result, &source, 2, .plain)
        return result
    }

    public static func roundUpCeiling(_ value: Decimal) -> Decimal {
        guard value.isFiniteValue else { return Decimal(0) }
        var source = value
        var result = Decimal()
        let mode: NSDecimalNumber.RoundingMode = value >= Decimal(0) ? .up : .down
        NSDecimalRound(&result, &source, 0, mode)
        return result
    }

    public func previewAllocation(
        forTransactionAmount amount: Decimal,
        rule: AllocationRule
    ) -> AllocationPreview {
        guard amount.isFiniteValue, amount > Decimal(0) else {
            return AllocationPreview(amount: Decimal(0), formulaDescription: "Invalid transaction amount")
        }

        let normalizedAmount = Self.roundToPaise(amount)

        switch rule.ruleType {
        case .percentage:
            guard let percentage = rule.percentageValue, percentage.isFiniteValue, percentage > Decimal(0) else {
                return AllocationPreview(amount: Decimal(0), formulaDescription: "Missing or invalid percentage value")
            }
            let raw = Self.roundToPaise((normalizedAmount * percentage) / Decimal(100))
            let formula = "\(Self.formatDecimal(percentage))% of ₹\(Self.formatDecimal(normalizedAmount)) = ₹\(Self.formatDecimal(raw))"
            return AllocationPreview(amount: raw, formulaDescription: formula)

        case .fixed:
            guard let fixed = rule.fixedAmount, fixed.isFiniteValue, fixed > Decimal(0) else {
                return AllocationPreview(amount: Decimal(0), formulaDescription: "Missing or invalid fixed amount")
            }
            let raw = Self.roundToPaise(fixed)
            let formula = "Fixed ₹\(Self.formatDecimal(raw)) per transaction"
            return AllocationPreview(amount: raw, formulaDescription: formula)

        case .roundUp:
            guard let multiple = rule.roundUpMultiple else {
                return AllocationPreview(amount: Decimal(0), formulaDescription: "Missing round-up multiple")
            }
            let multipleValue = multiple.decimalValue
            let quotient = normalizedAmount / multipleValue
            let ceilQuotient = Self.roundUpCeiling(quotient)
            let nextMultiple = ceilQuotient * multipleValue
            let raw = Self.roundToPaise(nextMultiple - normalizedAmount)
            if raw == Decimal(0) {
                let formula = "₹\(Self.formatDecimal(normalizedAmount)) is an exact multiple of ₹\(multiple.rawValue) = ₹0"
                return AllocationPreview(amount: Decimal(0), formulaDescription: formula)
            } else {
                let formula = "Round-up ₹\(Self.formatDecimal(normalizedAmount)) to next ₹\(multiple.rawValue) = ₹\(Self.formatDecimal(raw))"
                return AllocationPreview(amount: raw, formulaDescription: formula)
            }
        }
    }

    public func dailyAllocatedAmount(
        on date: Date,
        userId: UUID,
        ruleId: UUID? = nil,
        in entries: [AllocationEntry]
    ) -> Decimal {
        let calendar = Self.istCalendar
        let entriesById = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let net = entries.reduce(Decimal(0)) { partial, entry in
            guard entry.userId == userId else { return partial }
            if let ruleId, entry.ruleId != ruleId { return partial }
            let attributionDate: Date
            if entry.entryType == .compensatingReversal,
               let linkedId = entry.linkedEntryId,
               let linkedOriginal = entriesById[linkedId] {
                attributionDate = linkedOriginal.timestamp
            } else {
                attributionDate = entry.timestamp
            }
            guard calendar.isDate(attributionDate, inSameDayAs: date) else { return partial }
            return partial + entry.amount
        }
        return max(Decimal(0), Self.roundToPaise(net))
    }

    public func monthlyAllocatedAmount(
        inMonthOf date: Date,
        userId: UUID,
        ruleId: UUID? = nil,
        in entries: [AllocationEntry]
    ) -> Decimal {
        let calendar = Self.istCalendar
        let entriesById = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let net = entries.reduce(Decimal(0)) { partial, entry in
            guard entry.userId == userId else { return partial }
            if let ruleId, entry.ruleId != ruleId { return partial }
            let attributionDate: Date
            if entry.entryType == .compensatingReversal,
               let linkedId = entry.linkedEntryId,
               let linkedOriginal = entriesById[linkedId] {
                attributionDate = linkedOriginal.timestamp
            } else {
                attributionDate = entry.timestamp
            }
            guard calendar.isDate(attributionDate, equalTo: date, toGranularity: .month) else { return partial }
            return partial + entry.amount
        }
        return max(Decimal(0), Self.roundToPaise(net))
    }

    public func evaluate(
        transaction: Transaction,
        user: User,
        rules: [AllocationRule],
        existingEntries: [AllocationEntry],
        allowReevaluationFromDeferred: Bool = false,
        evaluationDate: Date? = nil
    ) -> [AllocationEntry] {
        let effectiveTimestamp = evaluationDate ?? transaction.timestamp
        var nextSequence = (existingEntries.map(\.sequenceNumber).max() ?? 0) + 1

        func makeEntry(
            ruleId: UUID? = nil,
            ruleVersion: Int? = nil,
            entryType: EntryType,
            amount: Decimal,
            outcome: AllocationOutcome,
            formulaDescription: String,
            linkedEntryId: UUID? = nil
        ) -> AllocationEntry {
            let entry = AllocationEntry(
                sequenceNumber: nextSequence,
                userId: user.id,
                transactionId: transaction.id,
                transactionReference: transaction.externalReference,
                ruleId: ruleId,
                ruleVersion: ruleVersion,
                entryType: entryType,
                amount: amount,
                timestamp: effectiveTimestamp,
                outcome: outcome,
                formulaDescription: formulaDescription,
                linkedEntryId: linkedEntryId
            )
            nextSequence += 1
            return entry
        }

        // Guardrail 1: Transaction validity
        let trimmedReference = transaction.externalReference.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMerchant = transaction.merchantName.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasValidSnapshotBalance = transaction.availableBalanceSnapshot?.isFiniteValue ?? true
        let hasValidSourceConsent = transaction.source != .connected
            || (user.dataSourceConnected && user.dataSourceConsentGranted)

        guard transaction.userId == user.id,
              transaction.amount.isFiniteValue,
              transaction.amount > Decimal(0),
              !trimmedReference.isEmpty,
              !trimmedMerchant.isEmpty,
              transaction.currency.uppercased() == "INR",
              !transaction.reportedIncorrect,
              transaction.status != .failed,
              transaction.status != .cancelled,
              hasValidSnapshotBalance,
              hasValidSourceConsent else {
            let reason: String
            if !hasValidSourceConsent {
                reason = "Connected data source is disconnected or lacks consent"
            } else if transaction.reportedIncorrect {
                reason = "Transaction was reported incorrect"
            } else if transaction.status == .failed || transaction.status == .cancelled {
                reason = "Transaction status \(transaction.status.rawValue) is ineligible"
            } else {
                reason = "Transaction failed validity checks"
            }
            return [
                makeEntry(
                    entryType: .evaluationBlocked,
                    amount: Decimal(0),
                    outcome: .blockedInvalidTransaction,
                    formulaDescription: reason
                )
            ]
        }

        // Guardrail 2: Duplicate transaction protection
        let priorEntriesForTransaction = existingEntries.filter {
            $0.transactionReference == transaction.externalReference || $0.transactionId == transaction.id
        }
        let isCategoryUncertain = transaction.needsCategoryConfirmation
            || (transaction.categoryConfidence == .low && !transaction.userConfirmedCategory)

        if !priorEntriesForTransaction.isEmpty {
            let nonDuplicatePriors = priorEntriesForTransaction.filter { $0.outcome != .blockedDuplicate }
            let isAllowedDeferredReevaluation = allowReevaluationFromDeferred
                && transaction.status == .settled
                && !isCategoryUncertain
                && !nonDuplicatePriors.isEmpty
                && nonDuplicatePriors.allSatisfy {
                    $0.transactionId == transaction.id
                        && $0.transactionReference == transaction.externalReference
                        && $0.outcome == .blockedAwaitingCategoryConfirmation
                }

            let reversedIds = Set(existingEntries.compactMap {
                $0.entryType == .compensatingReversal ? $0.linkedEntryId : nil
            })
            let isAllowedInPlaceReversal = (transaction.status == .refunded || transaction.status == .reversed)
                && transaction.relatedTransactionReference == nil
                && !priorEntriesForTransaction.contains {
                    $0.entryType == .compensatingReversal || $0.outcome == .blockedRefundNoPriorAllocation
                }
                && priorEntriesForTransaction.contains {
                    $0.transactionReference == transaction.externalReference
                        && $0.entryType == .allocation
                        && $0.amount > Decimal(0)
                        && !reversedIds.contains($0.id)
                }

            if !isAllowedDeferredReevaluation && !isAllowedInPlaceReversal {
                return [
                    makeEntry(
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedDuplicate,
                        formulaDescription: "Duplicate transaction reference \(transaction.externalReference) blocked"
                    )
                ]
            }
        }

        // Guardrail 3: Refund / Reversal status
        if transaction.status == .refunded || transaction.status == .reversed {
            let targetReference = transaction.relatedTransactionReference ?? transaction.externalReference
            let alreadyReversedEntryIds = Set(existingEntries.compactMap {
                $0.entryType == .compensatingReversal ? $0.linkedEntryId : nil
            })

            let unreversedOriginals = existingEntries
                .filter { entry in
                    entry.userId == user.id
                        && entry.transactionReference == targetReference
                        && entry.entryType == .allocation
                        && entry.amount > Decimal(0)
                        && !alreadyReversedEntryIds.contains(entry.id)
                }
                .sorted { lhs, rhs in
                    if lhs.timestamp != rhs.timestamp {
                        return lhs.timestamp < rhs.timestamp
                    }
                    return lhs.sequenceNumber < rhs.sequenceNumber
                }

            guard !unreversedOriginals.isEmpty else {
                return [
                    makeEntry(
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedRefundNoPriorAllocation,
                        formulaDescription: "No unreversed prior allocation found for \(transaction.status.rawValue.lowercased()) reference \(targetReference)"
                    )
                ]
            }

            return unreversedOriginals.map { original in
                let reversalAmount = Self.roundToPaise(-original.amount)
                return makeEntry(
                    ruleId: original.ruleId,
                    ruleVersion: original.ruleVersion,
                    entryType: .compensatingReversal,
                    amount: reversalAmount,
                    outcome: .compensatingReversal,
                    formulaDescription: "Compensating reversal for \(transaction.status.rawValue.lowercased()) \(original.transactionReference) (-₹\(Self.formatDecimal(original.amount)))",
                    linkedEntryId: original.id
                )
            }
        }

        // Guardrail 4: Category eligibility (uncertain confirmation gate + deterministic rule matching)
        if isCategoryUncertain {
            return [
                makeEntry(
                    ruleId: nil,
                    ruleVersion: nil,
                    entryType: .evaluationBlocked,
                    amount: Decimal(0),
                    outcome: .blockedAwaitingCategoryConfirmation,
                    formulaDescription: "Uncertain spend category; awaiting user confirmation"
                )
            ]
        }

        let sortedRules = rules.sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt < rhs.createdAt
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }

        let matchingRules = sortedRules.filter { rule in
            rule.category == transaction.category
                && !rule.excludedCategories.contains(transaction.category)
        }

        guard !matchingRules.isEmpty else {
            return [
                makeEntry(
                    ruleId: nil,
                    ruleVersion: nil,
                    entryType: .evaluationBlocked,
                    amount: Decimal(0),
                    outcome: .blockedCategoryIneligible,
                    formulaDescription: "No allocation rule covers \(transaction.category.rawValue)"
                )
            ]
        }

        // Guardrails 5–9 evaluated sequentially across matching rules
        var producedEntries: [AllocationEntry] = []
        var allocatedInTransactionSoFar = Decimal(0)
        var allocatedByRuleInTransaction: [UUID: Decimal] = [:]

        let baseDailyUserUsed = dailyAllocatedAmount(on: effectiveTimestamp, userId: user.id, in: existingEntries)
        let baseMonthlyUserUsed = monthlyAllocatedAmount(inMonthOf: effectiveTimestamp, userId: user.id, in: existingEntries)

        for rule in matchingRules {
            // Guardrail 5: Rule activation & global pause
            if user.globalRulesPaused || rule.status != .active {
                let reason = user.globalRulesPaused
                    ? "Global rules pause is enabled"
                    : "Rule '\(rule.name)' is \(rule.status.rawValue.lowercased())"
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedRulePaused,
                        formulaDescription: reason
                    )
                )
                continue
            }

            let preview = previewAllocation(forTransactionAmount: transaction.amount, rule: rule)
            if rule.ruleType == .roundUp && preview.amount == Decimal(0) {
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .allocation,
                        amount: Decimal(0),
                        outcome: .zeroExactMultiple,
                        formulaDescription: preview.formulaDescription
                    )
                )
                continue
            }

            guard preview.amount > Decimal(0) else {
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedInvalidTransaction,
                        formulaDescription: preview.formulaDescription
                    )
                )
                continue
            }

            var candidateAmount = preview.amount
            var wasCapped = false
            var capReasons: [String] = []
            var lastCapOutcome: AllocationOutcome = .blockedCashBuffer

            // Guardrail 6: Daily limit (user dailyAllocationLimit + rule.dailyCap)
            let currentDailyUserUsed = baseDailyUserUsed + allocatedInTransactionSoFar
            let remainingDailyUser = user.preferences.dailyAllocationLimit - currentDailyUserUsed

            let dailyHeadroom: Decimal
            var remainingDailyRule: Decimal?
            if let ruleDailyCap = rule.dailyCap {
                let baseDailyRuleUsed = dailyAllocatedAmount(
                    on: effectiveTimestamp,
                    userId: user.id,
                    ruleId: rule.id,
                    in: existingEntries
                )
                let currentDailyRuleUsed = baseDailyRuleUsed + allocatedByRuleInTransaction[rule.id, default: Decimal(0)]
                let ruleRemaining = ruleDailyCap - currentDailyRuleUsed
                remainingDailyRule = ruleRemaining
                dailyHeadroom = min(remainingDailyUser, ruleRemaining)
            } else {
                dailyHeadroom = remainingDailyUser
            }

            if dailyHeadroom <= Decimal(0) {
                let limitDetail: String
                if let ruleDailyCap = rule.dailyCap, let remainingDailyRule, remainingDailyRule <= Decimal(0) {
                    limitDetail = "Daily rule cap reached (₹\(Self.formatDecimal(ruleDailyCap)) rule cap)"
                } else {
                    limitDetail = "Daily allocation limit reached (₹\(Self.formatDecimal(user.preferences.dailyAllocationLimit)) user limit)"
                }
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedDailyLimit,
                        formulaDescription: limitDetail
                    )
                )
                continue
            }

            if candidateAmount > dailyHeadroom {
                candidateAmount = dailyHeadroom
                wasCapped = true
                lastCapOutcome = .blockedDailyLimit
                capReasons.append("daily limit")
            }

            // Guardrail 7: Monthly rule limit (rule.monthlyCap)
            if let ruleMonthlyCap = rule.monthlyCap {
                let baseMonthlyRuleUsed = monthlyAllocatedAmount(
                    inMonthOf: effectiveTimestamp,
                    userId: user.id,
                    ruleId: rule.id,
                    in: existingEntries
                )
                let currentMonthlyRuleUsed = baseMonthlyRuleUsed + allocatedByRuleInTransaction[rule.id, default: Decimal(0)]
                let remainingMonthlyRule = ruleMonthlyCap - currentMonthlyRuleUsed

                if remainingMonthlyRule <= Decimal(0) {
                    producedEntries.append(
                        makeEntry(
                            ruleId: rule.id,
                            ruleVersion: rule.version,
                            entryType: .evaluationBlocked,
                            amount: Decimal(0),
                            outcome: .blockedMonthlyLimit,
                            formulaDescription: "Monthly cap reached for rule '\(rule.name)' (₹\(Self.formatDecimal(ruleMonthlyCap)))"
                        )
                    )
                    continue
                }

                if candidateAmount > remainingMonthlyRule {
                    candidateAmount = remainingMonthlyRule
                    wasCapped = true
                    lastCapOutcome = .blockedMonthlyLimit
                    capReasons.append("rule monthly cap")
                }
            }

            // Guardrail 8: Remaining monthly budget (user.preferences.monthlyInvestmentBudget)
            let currentMonthlyUserUsed = baseMonthlyUserUsed + allocatedInTransactionSoFar
            let remainingMonthlyBudget = user.preferences.monthlyInvestmentBudget - currentMonthlyUserUsed

            if remainingMonthlyBudget <= Decimal(0) {
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: .blockedMonthlyBudgetExhausted,
                        formulaDescription: "Monthly investment budget exhausted (₹\(Self.formatDecimal(user.preferences.monthlyInvestmentBudget)))"
                    )
                )
                continue
            }

            if candidateAmount > remainingMonthlyBudget {
                candidateAmount = remainingMonthlyBudget
                wasCapped = true
                lastCapOutcome = .blockedMonthlyBudgetExhausted
                capReasons.append("monthly budget")
            }

            // Guardrail 9: Cash-buffer policy (only when availableBalanceSnapshot is provided)
            if let availableBalance = transaction.availableBalanceSnapshot {
                let bufferHeadroom = availableBalance - allocatedInTransactionSoFar - user.preferences.minimumCashBuffer
                if bufferHeadroom <= Decimal(0) {
                    producedEntries.append(
                        makeEntry(
                            ruleId: rule.id,
                            ruleVersion: rule.version,
                            entryType: .evaluationBlocked,
                            amount: Decimal(0),
                            outcome: .blockedCashBuffer,
                            formulaDescription: "Minimum cash buffer ₹\(Self.formatDecimal(user.preferences.minimumCashBuffer)) leaves no headroom (balance ₹\(Self.formatDecimal(availableBalance)))"
                        )
                    )
                    continue
                }

                if candidateAmount > bufferHeadroom {
                    candidateAmount = bufferHeadroom
                    wasCapped = true
                    lastCapOutcome = .blockedCashBuffer
                    capReasons.append("cash buffer")
                }
            }

            let finalAmount = Self.roundToPaise(candidateAmount)
            guard finalAmount > Decimal(0) else {
                producedEntries.append(
                    makeEntry(
                        ruleId: rule.id,
                        ruleVersion: rule.version,
                        entryType: .evaluationBlocked,
                        amount: Decimal(0),
                        outcome: lastCapOutcome,
                        formulaDescription: "Remaining headroom rounded to ₹0.00"
                    )
                )
                continue
            }

            allocatedInTransactionSoFar += finalAmount
            allocatedByRuleInTransaction[rule.id, default: Decimal(0)] += finalAmount

            let outcome: AllocationOutcome = wasCapped ? .cappedPartial : .allocated
            let formula: String
            if wasCapped {
                let reasonText = capReasons.joined(separator: ", ")
                formula = "\(preview.formulaDescription); capped by \(reasonText) to ₹\(Self.formatDecimal(finalAmount))"
            } else {
                formula = preview.formulaDescription
            }

            producedEntries.append(
                makeEntry(
                    ruleId: rule.id,
                    ruleVersion: rule.version,
                    entryType: .allocation,
                    amount: finalAmount,
                    outcome: outcome,
                    formulaDescription: formula
                )
            )
        }

        return producedEntries
    }

    private static func formatDecimal(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value)
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_IN")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: number) ?? number.description
    }
}
