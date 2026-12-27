import SwiftUI

public enum SGBadgeTone: Sendable {
    case success
    case warning
    case error
    case info
    case gold
    case neutral
    case forest
}

public struct SGStatusBadge: View {
    private let title: String
    private let tone: SGBadgeTone
    private let systemImage: String?
    private let compact: Bool

    public init(
        _ title: String,
        tone: SGBadgeTone,
        systemImage: String? = nil,
        compact: Bool = false
    ) {
        self.title = title
        self.tone = tone
        self.systemImage = systemImage
        self.compact = compact
    }

    public var body: some View {
        HStack(spacing: SGSpacing.xxs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: compact ? 10 : 11, weight: .semibold))
            }
            Text(title)
                .font(SGFont.captionMedium)
                .lineLimit(1)
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, compact ? SGSpacing.xs : SGSpacing.sm)
        .padding(.vertical, compact ? 3 : 5)
        .background(backgroundColor)
        .clipShape(Capsule())
        .accessibilityLabel(title)
    }

    private var foregroundColor: Color {
        switch tone {
        case .success:
            return SGColor.success
        case .warning:
            return SGColor.warning
        case .error:
            return SGColor.error
        case .info:
            return SGColor.info
        case .gold:
            return SGColor.textPrimary
        case .neutral:
            return SGColor.textSecondary
        case .forest:
            return SGColor.primaryBackground
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .success:
            return SGColor.successBackground
        case .warning:
            return SGColor.warningBackground
        case .error:
            return SGColor.errorBackground
        case .info:
            return SGColor.infoBackground
        case .gold:
            return SGColor.accentSoft
        case .neutral:
            return SGColor.secondaryBackground
        case .forest:
            return SGColor.primary
        }
    }
}

public extension SGStatusBadge {
    init(ruleStatus: RuleStatus, compact: Bool = true) {
        let tone: SGBadgeTone
        switch ruleStatus {
        case .active:
            tone = .success
        case .paused:
            tone = .warning
        case .draft:
            tone = .neutral
        }
        self.init(ruleStatus.rawValue, tone: tone, compact: compact)
    }

    init(dataSource: DataSourceType, compact: Bool = true) {
        let tone: SGBadgeTone = dataSource == .simulated ? .gold : .info
        self.init(dataSource.rawValue, tone: tone, compact: compact)
    }

    init(orderStatus: OrderStatus, compact: Bool = true) {
        let tone: SGBadgeTone
        switch orderStatus {
        case .filled:
            tone = .success
        case .partiallyFilled, .acknowledged, .submitted:
            tone = .info
        case .created:
            tone = .neutral
        case .cancelled:
            tone = .warning
        case .rejected, .reversed:
            tone = .error
        }
        self.init(orderStatus.rawValue, tone: tone, compact: compact)
    }
}
