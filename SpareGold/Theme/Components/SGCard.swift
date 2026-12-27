import SwiftUI

public enum SGCardStyle: Sendable {
    case elevated
    case cream
    case outlined
    case forest
}

public struct SGCard<Content: View>: View {
    private let style: SGCardStyle
    private let padding: CGFloat
    private let cornerRadius: CGFloat
    private let content: Content

    public init(
        style: SGCardStyle = .elevated,
        padding: CGFloat = SGSpacing.md,
        cornerRadius: CGFloat = SGRadius.lg,
        @ViewBuilder content: () -> Content
    ) {
        self.style = style
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                if let borderColor {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 1)
                }
            }
            .shadow(
                color: style == .forest ? SGColor.primary.opacity(0.18) : (style == .elevated ? Color.black.opacity(0.04) : .clear),
                radius: style == .forest ? 14 : (style == .elevated ? 10 : 0),
                x: 0,
                y: style == .forest ? 6 : (style == .elevated ? 3 : 0)
            )
    }

    private var backgroundColor: Color {
        switch style {
        case .elevated:
            return SGColor.surfaceCard
        case .cream:
            return SGColor.secondaryBackground
        case .outlined:
            return SGColor.primaryBackground
        case .forest:
            return SGColor.primary
        }
    }

    private var borderColor: Color? {
        switch style {
        case .elevated, .cream, .outlined:
            return SGColor.borderSubtle
        case .forest:
            return SGColor.accent.opacity(0.28)
        }
    }
}
