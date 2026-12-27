import Foundation
import SwiftUI

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

public enum SGColor {
    public static let primaryBackground = Color(hex: 0xF8F7F3)
    public static let secondaryBackground = Color(hex: 0xF0EDE5)
    public static let surfaceCard = Color(hex: 0xFFFFFF)

    public static let primary = Color(hex: 0x123D32)
    public static let primaryDark = Color(hex: 0x0D2C24)

    public static let accent = Color(hex: 0xC6A45B)
    public static let accentSoft = Color(hex: 0xF5EFE0)

    public static let textPrimary = Color(hex: 0x171A18)
    public static let textSecondary = Color(hex: 0x5E6460)
    public static let textTertiary = Color(hex: 0x8A8F8B)

    public static let borderSubtle = Color(hex: 0xE4DFD3)

    public static let success = Color(hex: 0x1E6B4B)
    public static let successBackground = Color(hex: 0xE7F2EC)

    public static let warning = Color(hex: 0x9E6B18)
    public static let warningBackground = Color(hex: 0xFBF3E2)

    public static let error = Color(hex: 0xB03A2E)
    public static let errorBackground = Color(hex: 0xF9EAE8)

    public static let info = Color(hex: 0x2B5B75)
    public static let infoBackground = Color(hex: 0xE9F1F5)
}

public enum SGFont {
    public static let displayHero: Font = .system(size: 32, weight: .bold, design: .default)
    public static let displayTitle: Font = .system(size: 24, weight: .bold, design: .default)
    public static let displayHeadline: Font = .system(size: 20, weight: .semibold, design: .default)

    public static let sectionTitle: Font = .system(size: 17, weight: .semibold, design: .default)
    public static let cardTitle: Font = .system(size: 15, weight: .semibold, design: .default)
    public static let body: Font = .system(size: 15, weight: .regular, design: .default)
    public static let bodyMedium: Font = .system(size: 15, weight: .medium, design: .default)
    public static let callout: Font = .system(size: 14, weight: .regular, design: .default)
    public static let caption: Font = .system(size: 12, weight: .regular, design: .default)
    public static let captionMedium: Font = .system(size: 12, weight: .medium, design: .default)

    public static let numericHero: Font = .system(size: 30, weight: .bold, design: .default).monospacedDigit()
    public static let numericTitle: Font = .system(size: 22, weight: .bold, design: .default).monospacedDigit()
    public static let numericBody: Font = .system(size: 15, weight: .semibold, design: .default).monospacedDigit()
}

public enum SGSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 20
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

public enum SGRadius {
    public static let sm: CGFloat = 10
    public static let md: CGFloat = 14
    public static let lg: CGFloat = 18
    public static let xl: CGFloat = 22
    public static let pill: CGFloat = 999
}

public enum SGAnimation {
    public static let gentleSpring: Animation = .spring(response: 0.35, dampingFraction: 0.85)
    public static let subtleFade: Animation = .easeInOut(duration: 0.22)
    public static let goldPulse: Animation = .easeInOut(duration: 1.8).repeatForever(autoreverses: true)
}

public enum SGFormat {
    private static let indianLocale = Locale(identifier: "en_IN")

    public static func inr(_ amount: Decimal) -> String {
        amount.formatted(
            Decimal.FormatStyle.Currency(code: "INR", locale: indianLocale)
                .precision(.fractionLength(0...2))
        )
    }

    public static func inrExact(_ amount: Decimal) -> String {
        amount.formatted(
            Decimal.FormatStyle.Currency(code: "INR", locale: indianLocale)
                .precision(.fractionLength(2))
        )
    }

    public static func units(_ units: Decimal) -> String {
        let formatted = units.formatted(
            Decimal.FormatStyle.number
                .locale(indianLocale)
                .precision(.fractionLength(0...4))
        )
        let suffix = units == Decimal(1) ? "unit" : "units"
        return "\(formatted) \(suffix)"
    }

    public static func percentage(_ value: Decimal) -> String {
        let formatted = value.formatted(
            Decimal.FormatStyle.number
                .locale(indianLocale)
                .precision(.fractionLength(0...2))
        )
        return "\(formatted)%"
    }
}
