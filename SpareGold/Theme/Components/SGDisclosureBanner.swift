import SwiftUI

public enum SGDisclosureKind: String, CaseIterable, Identifiable, Sendable {
    case simulatedTransactions
    case allocationsNotOwnedGold
    case noRealInvestmentOrders
    case marketRiskNoGuarantee
    case simulatedPortfolioData
    case noBrokerageCredentials

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .simulatedTransactions:
            return "Simulated Activity Only"
        case .allocationsNotOwnedGold:
            return "Calculated Allocations Only"
        case .noRealInvestmentOrders:
            return "Mock Execution Only"
        case .marketRiskNoGuarantee:
            return "Market Risk & Non-Guaranteed Returns"
        case .simulatedPortfolioData:
            return "Simulated & Historical Data"
        case .noBrokerageCredentials:
            return "No Brokerage Credentials Stored"
        }
    }

    public var message: String {
        switch self {
        case .simulatedTransactions:
            return "Transactions displayed in simulation mode are simulated for planning and are not actual UPI or bank transactions."
        case .allocationsNotOwnedGold:
            return "Calculated allocations (Pending Gold) are not cash held by SpareGold and do not represent owned gold or ETF units."
        case .noRealInvestmentOrders:
            return "SpareGold does not execute real investment or brokerage orders in this MVP."
        case .marketRiskNoGuarantee:
            return "Nippon India ETF Gold BeES (GOLDBEES) investments are subject to market risk. ETF returns are not guaranteed."
        case .simulatedPortfolioData:
            return "Portfolio performance series and valuations shown here use clearly labelled simulated or historical reference data."
        case .noBrokerageCredentials:
            return "SpareGold never asks for or stores brokerage passwords. Account secrets remain protected in iOS Keychain."
        }
    }

    public var systemImage: String {
        switch self {
        case .noBrokerageCredentials:
            return "shield.checkered"
        case .marketRiskNoGuarantee:
            return "exclamationmark.triangle"
        default:
            return "info.circle"
        }
    }
}

public struct SGDisclosureBanner: View {
    private let kind: SGDisclosureKind
    private let compact: Bool

    public init(kind: SGDisclosureKind, compact: Bool = false) {
        self.kind = kind
        self.compact = compact
    }

    public var body: some View {
        HStack(alignment: .top, spacing: SGSpacing.sm) {
            Image(systemName: kind.systemImage)
                .font(.system(size: compact ? 14 : 16, weight: .semibold))
                .foregroundStyle(iconColor)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: SGSpacing.xxs) {
                Text(kind.title)
                    .font(compact ? SGFont.captionMedium : SGFont.cardTitle)
                    .foregroundStyle(SGColor.textPrimary)

                Text(kind.message)
                    .font(compact ? SGFont.caption : SGFont.callout)
                    .foregroundStyle(SGColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(compact ? SGSpacing.sm : SGSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous)
                .strokeBorder(SGColor.borderSubtle, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("disclosure_\(kind.rawValue)")
    }

    private var backgroundColor: Color {
        switch kind {
        case .marketRiskNoGuarantee:
            return SGColor.warningBackground
        default:
            return SGColor.secondaryBackground
        }
    }

    private var iconColor: Color {
        switch kind {
        case .marketRiskNoGuarantee:
            return SGColor.warning
        default:
            return SGColor.primary
        }
    }
}

public struct SGAllDisclosuresCard: View {
    public init() {}

    public var body: some View {
        SGCard(style: .elevated) {
            VStack(alignment: .leading, spacing: SGSpacing.sm) {
                Text("Important Compliance Disclosures")
                    .font(SGFont.sectionTitle)
                    .foregroundStyle(SGColor.textPrimary)

                ForEach(SGDisclosureKind.allCases) { kind in
                    SGDisclosureBanner(kind: kind, compact: true)
                }
            }
        }
    }
}
