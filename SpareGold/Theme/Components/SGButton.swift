import SwiftUI

public enum SGButtonVariant: Sendable {
    case primary
    case secondary
    case accent
    case destructive
    case ghost
}

private struct SGPressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(SGAnimation.gentleSpring, value: configuration.isPressed)
    }
}

public struct SGButton: View {
    private let title: String
    private let variant: SGButtonVariant
    private let systemImage: String?
    private let isLoading: Bool
    private let isDisabled: Bool
    private let fullWidth: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        variant: SGButtonVariant = .primary,
        systemImage: String? = nil,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        fullWidth: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.variant = variant
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.fullWidth = fullWidth
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: SGSpacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(foregroundColor)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(SGFont.bodyMedium)
                }

                Text(title)
                    .font(SGFont.bodyMedium)
                    .lineLimit(1)
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, SGSpacing.md)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: 48)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous))
            .overlay {
                if variant == .secondary {
                    RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous)
                        .strokeBorder(SGColor.borderSubtle, lineWidth: 1)
                }
            }
        }
        .buttonStyle(SGPressableButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.5 : 1.0)
    }

    private var backgroundColor: Color {
        switch variant {
        case .primary:
            return SGColor.primary
        case .secondary:
            return SGColor.secondaryBackground
        case .accent:
            return SGColor.accent
        case .destructive:
            return SGColor.error
        case .ghost:
            return Color.clear
        }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primary:
            return SGColor.primaryBackground
        case .secondary:
            return SGColor.primary
        case .accent:
            return SGColor.textPrimary
        case .destructive:
            return SGColor.primaryBackground
        case .ghost:
            return SGColor.primary
        }
    }
}
