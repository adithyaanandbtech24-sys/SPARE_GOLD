import SwiftUI
import UIKit

public enum SGHaptics {
    @MainActor
    public static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    @MainActor
    public static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }

    @MainActor
    public static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }
}

public struct SGGoldVaultEmblem: View {
    private let size: CGFloat

    public init(size: CGFloat = 72) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [SGColor.accent.opacity(0.2), SGColor.accent, SGColor.accent.opacity(0.35), SGColor.accent],
                        center: .center
                    ),
                    lineWidth: 2
                )
                .frame(width: size, height: size)

            Circle()
                .fill(SGColor.primary)
                .frame(width: size * 0.78, height: size * 0.78)
                .overlay {
                    Circle()
                        .strokeBorder(SGColor.accent.opacity(0.45), lineWidth: 1)
                }

            Image(systemName: "leaf.circle.fill")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundStyle(SGColor.accent)
        }
    }
}

public struct SGGoldProgressRing: View {
    private let progress: Double
    private let size: CGFloat
    private let lineWidth: CGFloat
    private let centerTitle: String
    private let centerSubtitle: String?

    public init(
        progress: Double,
        size: CGFloat = 72,
        lineWidth: CGFloat = 7,
        centerTitle: String,
        centerSubtitle: String? = nil
    ) {
        self.progress = min(1.0, max(0.0, progress))
        self.size = size
        self.lineWidth = lineWidth
        self.centerTitle = centerTitle
        self.centerSubtitle = centerSubtitle
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(SGColor.secondaryBackground, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    SGColor.accent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(SGAnimation.gentleSpring, value: progress)

            VStack(spacing: 1) {
                Text(centerTitle)
                    .font(.system(size: size * 0.22, weight: .bold, design: .default).monospacedDigit())
                    .foregroundStyle(SGColor.textPrimary)
                if let centerSubtitle {
                    Text(centerSubtitle)
                        .font(.system(size: max(9, size * 0.13), weight: .medium))
                        .foregroundStyle(SGColor.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

public struct SGMonthlyBudgetGauge: View {
    private let ratio: Double

    public init(ratio: Double) {
        self.ratio = min(1.0, max(0.0, ratio))
    }

    public var body: some View {
        GeometryReader { geo in
            let width = max(0, geo.size.width)
            let fillWidth = width * ratio
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(SGColor.surfaceCard)
                    .overlay {
                        Capsule()
                            .strokeBorder(SGColor.borderSubtle, lineWidth: 1)
                    }

                Capsule()
                    .fill(ratio >= 0.85 ? SGColor.warning : SGColor.primary)
                    .frame(width: max(ratio > 0 ? 10 : 0, fillWidth))
                    .animation(SGAnimation.gentleSpring, value: ratio)

                Rectangle()
                    .fill(SGColor.accent)
                    .frame(width: 2, height: 12)
                    .offset(x: width * 0.8)
            }
        }
        .frame(height: 10)
    }
}

public struct SGHoldingsSparkline: View {
    private let values: [Double]

    public init(values: [Double]) {
        self.values = values
    }

    public var body: some View {
        GeometryReader { geo in
            let pts = normalizedPoints(in: geo.size)
            if pts.count >= 2 {
                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: pts[0].x, y: geo.size.height))
                        for pt in pts {
                            path.addLine(to: pt)
                        }
                        path.addLine(to: CGPoint(x: pts[pts.count - 1].x, y: geo.size.height))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [SGColor.accent.opacity(0.28), SGColor.accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        path.move(to: pts[0])
                        for pt in pts.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(SGColor.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .frame(height: 36)
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard values.count >= 2, size.width > 0, size.height > 0 else { return [] }
        let minVal = values.min() ?? 0
        let maxVal = values.max() ?? 1
        let span = max(0.001, maxVal - minVal)
        return values.enumerated().map { idx, val in
            let x = size.width * CGFloat(idx) / CGFloat(values.count - 1)
            let normY = (val - minVal) / span
            let y = size.height - (CGFloat(normY) * (size.height - 6) + 3)
            return CGPoint(x: x, y: y)
        }
    }
}

public struct SGCategoryIcon: View {
    private let category: SpendCategory
    private let size: CGFloat

    public init(category: SpendCategory, size: CGFloat = 38) {
        self.category = category
        self.size = size
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(tintColor.opacity(0.14))
                .frame(width: size, height: size)

            Image(systemName: symbolName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(tintColor)
        }
    }

    private var symbolName: String {
        switch category {
        case .foodAndDining: return "fork.knife"
        case .groceries: return "basket.fill"
        case .shopping: return "bag.fill"
        case .transport: return "car.fill"
        case .entertainment: return "film.fill"
        case .travel: return "airplane"
        case .subscriptions: return "repeat.circle.fill"
        case .other: return "sparkles"
        }
    }

    private var tintColor: Color {
        switch category {
        case .foodAndDining: return Color(hex: 0xB86B2B)
        case .groceries: return SGColor.success
        case .shopping: return Color(hex: 0x6C4E8A)
        case .transport: return SGColor.info
        case .entertainment: return Color(hex: 0xA8435B)
        case .travel: return SGColor.primary
        case .subscriptions: return Color(hex: 0x3D6E70)
        case .other: return SGColor.warning
        }
    }
}

public struct SGFlowJourneyStrip: View {
    public init() {}

    public var body: some View {
        SGCard(style: .cream, padding: SGSpacing.sm) {
            HStack(spacing: SGSpacing.xs) {
                stepPill(icon: "slider.horizontal.3", title: "Rules", tone: SGColor.primary)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SGColor.accent)
                stepPill(icon: "sparkles", title: "Pending Gold", tone: SGColor.warning)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(SGColor.accent)
                stepPill(icon: "chart.pie.fill", title: "GOLDBEES", tone: SGColor.success)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func stepPill(icon: String, title: String, tone: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tone)
            Text(title)
                .font(SGFont.captionMedium)
                .foregroundStyle(SGColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(SGColor.surfaceCard)
        .clipShape(Capsule())
        .overlay {
            Capsule().strokeBorder(SGColor.borderSubtle, lineWidth: 1)
        }
    }
}

public extension View {
    func sgPrivacyBlur(_ isRedacted: Bool) -> some View {
        self
            .blur(radius: isRedacted ? 8 : 0)
            .animation(SGAnimation.subtleFade, value: isRedacted)
    }
}

public struct SGCompactDisclosureFooter: View {
    private let text: String
    @State private var isShowingAllDisclosures: Bool = false

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Button {
            SGHaptics.impact(.light)
            isShowingAllDisclosures = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(SGColor.textTertiary)
                Text(text)
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isShowingAllDisclosures) {
            NavigationStack {
                ScrollView {
                    SGAllDisclosuresCard()
                        .padding(SGSpacing.md)
                }
                .background(SGColor.primaryBackground.ignoresSafeArea())
                .navigationTitle("Disclosures")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isShowingAllDisclosures = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}
