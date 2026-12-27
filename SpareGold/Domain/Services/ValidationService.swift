import Foundation

public extension Decimal {
    var isFiniteValue: Bool {
        !isNaN && NSDecimalNumber(decimal: self) != NSDecimalNumber.notANumber
    }
}

public enum DecimalCoding {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    public static func encode<K: CodingKey>(
        _ value: Decimal,
        to container: inout KeyedEncodingContainer<K>,
        forKey key: K
    ) throws {
        guard value.isFiniteValue else {
            throw EncodingError.invalidValue(
                value,
                EncodingError.Context(
                    codingPath: container.codingPath + [key],
                    debugDescription: "Cannot encode non-finite Decimal."
                )
            )
        }
        let stringValue = NSDecimalNumber(decimal: value).description(withLocale: posixLocale)
        try container.encode(stringValue, forKey: key)
    }

    public static func decode<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) throws -> Decimal {
        if let stringValue = try? container.decode(String.self, forKey: key),
           let parsed = Decimal(string: stringValue, locale: posixLocale),
           parsed.isFiniteValue {
            return parsed
        }
        let decimalValue = try container.decode(Decimal.self, forKey: key)
        guard decimalValue.isFiniteValue else {
            throw DecodingError.dataCorruptedError(
                forKey: key,
                in: container,
                debugDescription: "Decoded Decimal is non-finite."
            )
        }
        return decimalValue
    }
}

public enum ValidationError: Error, LocalizedError, Sendable, Equatable {
    case invalidFullName
    case invalidEmail
    case invalidMobileNumber
    case weakPassword
    case invalidOTP
    case termsNotAccepted
    case nonFiniteDecimal(field: String)
    case invalidPercentage
    case invalidFixedAllocation
    case missingRuleParameter(String)
    case invalidDailyCap
    case invalidMonthlyCap
    case dailyCapExceedsMonthlyCap
    case invalidMonthlyBudget
    case invalidCashBuffer
    case invalidDailyAllocationLimit
    case invalidTransactionAmount

    public var errorDescription: String? {
        switch self {
        case .invalidFullName:
            return "Enter your full name (at least 2 characters)."
        case .invalidEmail:
            return "Enter a valid email address."
        case .invalidMobileNumber:
            return "Enter a valid 10-digit Indian mobile number starting with 6–9."
        case .weakPassword:
            return "Password must be at least 8 characters with uppercase, lowercase, and a digit."
        case .invalidOTP:
            return "Enter the 6-digit verification code."
        case .termsNotAccepted:
            return "You must accept the Terms of Service and Privacy Policy to continue."
        case .nonFiniteDecimal(let field):
            return "Value for \(field) must be a valid finite decimal number."
        case .invalidPercentage:
            return "Percentage allocation must be greater than 0% and at most 100%."
        case .invalidFixedAllocation:
            return "Fixed allocation must be greater than ₹0 and at most ₹1,00,000."
        case .missingRuleParameter(let detail):
            return detail
        case .invalidDailyCap:
            return "Rule daily cap must be greater than ₹0."
        case .invalidMonthlyCap:
            return "Rule monthly cap must be greater than ₹0."
        case .dailyCapExceedsMonthlyCap:
            return "Rule daily cap cannot exceed its monthly cap."
        case .invalidMonthlyBudget:
            return "Monthly investment budget must be greater than ₹0 and at most ₹1,00,00,000."
        case .invalidCashBuffer:
            return "Minimum cash buffer must be ₹0 or greater and at most ₹10,00,00,000."
        case .invalidDailyAllocationLimit:
            return "Daily allocation limit must be greater than ₹0 and cannot exceed the monthly budget."
        case .invalidTransactionAmount:
            return "Transaction amount must be a finite value greater than ₹0."
        }
    }
}

public enum ValidationService: Sendable {
    public static func validateFullName(_ name: String) throws -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            throw ValidationError.invalidFullName
        }
        return trimmed
    }

    public static func validateEmail(_ email: String) throws -> String {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        guard normalized.range(of: pattern, options: .regularExpression) != nil else {
            throw ValidationError.invalidEmail
        }

        let parts = normalized.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            throw ValidationError.invalidEmail
        }
        let localPart = parts[0]
        let domainPart = parts[1]

        guard !localPart.isEmpty,
              !localPart.hasPrefix("."),
              !localPart.hasSuffix("."),
              !localPart.contains(".."),
              !domainPart.isEmpty,
              !domainPart.hasPrefix("."),
              !domainPart.hasSuffix("."),
              !domainPart.contains("..") else {
            throw ValidationError.invalidEmail
        }

        let domainLabels = domainPart.split(separator: ".", omittingEmptySubsequences: false)
        guard domainLabels.count >= 2,
              domainLabels.allSatisfy({ label in
                  !label.isEmpty && !label.hasPrefix("-") && !label.hasSuffix("-")
              }) else {
            throw ValidationError.invalidEmail
        }

        return normalized
    }

    public static func normalizeAndValidateIndianMobile(_ raw: String) throws -> String {
        let stripped = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "(", with: "")
            .replacingOccurrences(of: ")", with: "")

        let normalized: String
        if stripped.hasPrefix("+91") {
            normalized = String(stripped.dropFirst(3))
        } else if stripped.count == 12 && stripped.hasPrefix("91") {
            normalized = String(stripped.dropFirst(2))
        } else if stripped.count == 11 && stripped.hasPrefix("0") {
            normalized = String(stripped.dropFirst(1))
        } else {
            normalized = stripped
        }

        let pattern = #"^[6-9]\d{9}$"#
        guard normalized.range(of: pattern, options: .regularExpression) != nil else {
            throw ValidationError.invalidMobileNumber
        }
        return normalized
    }

    public static func validatePassword(_ password: String) throws {
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed == password, trimmed.count >= 8 else {
            throw ValidationError.weakPassword
        }
        let hasUpper = trimmed.range(of: "[A-Z]", options: .regularExpression) != nil
        let hasLower = trimmed.range(of: "[a-z]", options: .regularExpression) != nil
        let hasDigit = trimmed.range(of: "[0-9]", options: .regularExpression) != nil
        guard hasUpper && hasLower && hasDigit else {
            throw ValidationError.weakPassword
        }
    }

    public static func validateOTP(_ code: String) throws -> String {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.range(of: #"^\d{6}$"#, options: .regularExpression) != nil else {
            throw ValidationError.invalidOTP
        }
        return trimmed
    }

    public static func validateFiniteDecimal(_ value: Decimal, field: String) throws {
        guard value.isFiniteValue else {
            throw ValidationError.nonFiniteDecimal(field: field)
        }
    }

    public static func validatePercentage(_ value: Decimal) throws {
        try validateFiniteDecimal(value, field: "percentage")
        guard value > Decimal(0) && value <= Decimal(100) else {
            throw ValidationError.invalidPercentage
        }
    }

    public static func validateFixedAllocation(_ value: Decimal) throws {
        try validateFiniteDecimal(value, field: "fixedAllocation")
        guard value > Decimal(0) && value <= Decimal(100_000) else {
            throw ValidationError.invalidFixedAllocation
        }
    }

    public static func validateFinancialPreferences(_ prefs: FinancialPreferences) throws {
        try validateFiniteDecimal(prefs.monthlyInvestmentBudget, field: "monthlyInvestmentBudget")
        try validateFiniteDecimal(prefs.minimumCashBuffer, field: "minimumCashBuffer")
        try validateFiniteDecimal(prefs.dailyAllocationLimit, field: "dailyAllocationLimit")

        guard prefs.monthlyInvestmentBudget > Decimal(0),
              prefs.monthlyInvestmentBudget <= Decimal(10_000_000) else {
            throw ValidationError.invalidMonthlyBudget
        }
        guard prefs.minimumCashBuffer >= Decimal(0),
              prefs.minimumCashBuffer <= Decimal(100_000_000) else {
            throw ValidationError.invalidCashBuffer
        }
        guard prefs.dailyAllocationLimit > Decimal(0),
              prefs.dailyAllocationLimit <= prefs.monthlyInvestmentBudget else {
            throw ValidationError.invalidDailyAllocationLimit
        }
    }

    public static func validateRule(_ rule: AllocationRule) throws {
        switch rule.ruleType {
        case .percentage:
            guard let percentage = rule.percentageValue else {
                throw ValidationError.missingRuleParameter("Percentage value is required for a percentage rule.")
            }
            try validatePercentage(percentage)
        case .fixed:
            guard let fixed = rule.fixedAmount else {
                throw ValidationError.missingRuleParameter("Fixed amount is required for a fixed rule.")
            }
            try validateFixedAllocation(fixed)
        case .roundUp:
            guard rule.roundUpMultiple != nil else {
                throw ValidationError.missingRuleParameter("Round-up multiple (₹10, ₹50, or ₹100) is required.")
            }
        }

        if let dailyCap = rule.dailyCap {
            try validateFiniteDecimal(dailyCap, field: "dailyCap")
            guard dailyCap > Decimal(0) else {
                throw ValidationError.invalidDailyCap
            }
        }

        if let monthlyCap = rule.monthlyCap {
            try validateFiniteDecimal(monthlyCap, field: "monthlyCap")
            guard monthlyCap > Decimal(0) else {
                throw ValidationError.invalidMonthlyCap
            }
        }

        if let dailyCap = rule.dailyCap, let monthlyCap = rule.monthlyCap {
            guard dailyCap <= monthlyCap else {
                throw ValidationError.dailyCapExceedsMonthlyCap
            }
        }
    }

    public static func validateTransactionAmount(_ amount: Decimal) throws {
        try validateFiniteDecimal(amount, field: "transactionAmount")
        guard amount > Decimal(0) else {
            throw ValidationError.invalidTransactionAmount
        }
    }

    public static func parseDecimal(_ raw: String) -> Decimal? {
        let cleaned = raw
            .replacingOccurrences(of: "₹", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let value = Decimal(string: cleaned), value.isFiniteValue else {
            return nil
        }
        return value
    }
}
