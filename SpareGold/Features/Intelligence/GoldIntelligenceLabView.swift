import Charts
import CryptoKit
import SwiftUI

public struct GoldIntelligenceLabView: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    private enum LabMode: String, CaseIterable, Identifiable {
        case vault = "24K Vault & Audit"
        case timeMachine = "Time Machine"
        var id: String { rawValue }
    }

    @State private var selectedMode: LabMode = .vault

    // 3D Bullion Tilt State
    @State private var dragTranslation: CGSize = .zero
    @State private var isDraggingIngot: Bool = false

    // Live 30-Day Stress Test State
    @State private var isRunningSimulation: Bool = false
    @State private var simulationStatusText: String? = nil
    @State private var simulationProgress: Double = 0

    // Time Machine State
    @State private var monthlySpend: Double = 18000
    @State private var allocationRate: Double = 5
    @State private var horizonYears: Int = 5
    @State private var scrubbedYearPoint: TimeMachinePoint? = nil

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                Picker("Mode", selection: $selectedMode) {
                    ForEach(LabMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedMode) { _, _ in
                    SGHaptics.selection()
                }

                if selectedMode == .vault {
                    interactiveBullionCard
                    liveStressSimulatorCard
                    cryptographicAuditCard
                } else {
                    timeMachineHeroCard
                    timeMachineControlsCard
                }

                SGCompactDisclosureFooter(
                    "Illustrative simulation only • Returns are not guaranteed and allocations are not owned gold."
                )
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Gold Intelligence")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                ShareLink(item: auditReportText) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(SGColor.primary)
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    // MARK: - 1. Interactive 3D Tilt-Reactive 24K Gold Bullion Card

    private var interactiveBullionCard: some View {
        let pitch = Double(-dragTranslation.height / 14).clamped(to: -14...14)
        let yaw = Double(dragTranslation.width / 14).clamped(to: -16...16)
        let sheenShift = CGFloat(dragTranslation.width / 160).clamped(to: -0.45...0.45)
        let grams = String(format: "%.2f", NSDecimalNumber(decimal: vm.estimatedGoldGrams).doubleValue)

        return VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.85, green: 0.71, blue: 0.38),
                                Color(red: 0.96, green: 0.88, blue: 0.63),
                                Color(red: 0.73, green: 0.56, blue: 0.24),
                                Color(red: 0.90, green: 0.77, blue: 0.44)
                            ],
                            startPoint: UnitPoint(x: 0.15 + sheenShift, y: 0.0),
                            endPoint: UnitPoint(x: 0.85 - sheenShift, y: 1.0)
                        )
                    )

                // Specular foil highlight band that moves with finger tilt
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                .white.opacity(0.0),
                                .white.opacity(isDraggingIngot ? 0.42 : 0.22),
                                .white.opacity(0.0)
                            ],
                            startPoint: UnitPoint(x: 0.2 + sheenShift, y: 0.0),
                            endPoint: UnitPoint(x: 0.6 + sheenShift, y: 1.0)
                        )
                    )

                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.45), lineWidth: 1)

                VStack(alignment: .leading, spacing: SGSpacing.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("SPAREGOLD DIGITAL VAULT")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .tracking(1.2)
                                .foregroundStyle(Color.black.opacity(0.62))
                            Text("GOLDBEES • 995.0 FINENESS")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Color.black.opacity(0.48))
                        }
                        Spacer()
                        Image(systemName: "seal.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(SGColor.primary.opacity(0.85))
                    }

                    Spacer(minLength: 8)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(grams) g")
                            .font(.system(size: 38, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(red: 0.08, green: 0.12, blue: 0.10))
                            .contentTransition(.numericText())
                        Text("\(SGFormat.units(vm.balanceSummary.totalUnitsHeld)) • \(SGFormat.inrExact(vm.balanceSummary.investedHoldings)) simulated value")
                            .font(SGFont.captionMedium)
                            .foregroundStyle(Color.black.opacity(0.68))
                    }

                    HStack {
                        Text("SHA-256 • \(shortLedgerHash)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.58))
                        Spacer()
                        Text("DRAG TO TILT")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.45))
                    }
                }
                .padding(SGSpacing.lg)
            }
            .frame(height: 205)
            .shadow(color: SGColor.accent.opacity(0.32), radius: 18, x: CGFloat(yaw * 0.6), y: 10 + CGFloat(pitch * 0.4))
            .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
            .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !isDraggingIngot {
                            isDraggingIngot = true
                            SGHaptics.impact(.light)
                        }
                        dragTranslation = value.translation
                    }
                    .onEnded { _ in
                        isDraggingIngot = false
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) {
                            dragTranslation = .zero
                        }
                    }
            )
        }
    }

    // MARK: - 2. 1-Tap "30 Days of UPI Life" Live Streaming Stress Test

    private var liveStressSimulatorCard: some View {
        SGCard(style: .elevated) {
            VStack(alignment: .leading, spacing: SGSpacing.sm) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("30-Day UPI Stress Simulator")
                            .font(SGFont.cardTitle)
                            .foregroundStyle(SGColor.textPrimary)
                        Text("Streams realistic spends, a refund reversal, and auto-invests unlocked GOLDBEES units.")
                            .font(SGFont.caption)
                            .foregroundStyle(SGColor.textSecondary)
                    }
                    Spacer()
                }

                if let simulationStatusText {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(simulationStatusText)
                                .font(SGFont.captionMedium)
                                .foregroundStyle(SGColor.primary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(Int(simulationProgress * 100))%")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(SGColor.textSecondary)
                        }
                        ProgressView(value: simulationProgress)
                            .tint(SGColor.primary)
                    }
                }

                SGButton(
                    isRunningSimulation ? "Streaming UPI Spends..." : "Run 30-Day Live Simulation",
                    variant: .primary,
                    systemImage: "bolt.fill",
                    isLoading: isRunningSimulation
                ) {
                    runLiveStressTest()
                }
                .accessibilityIdentifier("btn_run_stress_simulation")
            }
        }
    }

    // MARK: - 3. Cryptographic SHA-256 Ledger & Invariant Proof

    private var cryptographicAuditCard: some View {
        let grossPositive = vm.ledgerEntries
            .filter { $0.amount > Decimal(0) }
            .reduce(Decimal(0)) { $0 + $1.amount }
        let reversals = vm.ledgerEntries
            .filter { $0.amount < Decimal(0) }
            .reduce(Decimal(0)) { $0 + abs($1.amount) }
        let reservedOrFilled = vm.balanceSummary.totalReservedOrSettledOrders
        let netPending = vm.balanceSummary.calculatedAllocation
        let computedNet = max(Decimal(0), AllocationEngine.roundToPaise(grossPositive - reversals - reservedOrFilled))
        let isInvariantExact = (computedNet == netPending)

        return SGCard(style: .elevated, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Label("Ledger Integrity Proof", systemImage: "checkmark.shield.fill")
                        .font(SGFont.cardTitle)
                        .foregroundStyle(SGColor.primary)
                    Spacer()
                    Text(isInvariantExact ? "VERIFIED" : "CHECK")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(isInvariantExact ? SGColor.success : SGColor.warning)
                }
                .padding(SGSpacing.md)

                Divider()

                auditRow("Gross Allocations", "+\(SGFormat.inrExact(grossPositive))")
                Divider().padding(.leading, SGSpacing.md)
                auditRow("Refund Reversals", "-\(SGFormat.inrExact(reversals))")
                Divider().padding(.leading, SGSpacing.md)
                auditRow("Consumed in Mock Orders", "-\(SGFormat.inrExact(reservedOrFilled))")
                Divider().padding(.leading, SGSpacing.md)
                auditRow("Net Pending Gold", SGFormat.inrExact(netPending), highlight: true)
                Divider().padding(.leading, SGSpacing.md)

                VStack(alignment: .leading, spacing: 4) {
                    Text("SHA-256 Chain Digest (\(vm.ledgerEntries.count) entries)")
                        .font(SGFont.caption)
                        .foregroundStyle(SGColor.textSecondary)
                    Text(fullLedgerHash)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(SGColor.textPrimary)
                        .lineLimit(2)
                }
                .padding(SGSpacing.md)
            }
        }
    }

    private func auditRow(_ label: String, _ value: String, highlight: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(highlight ? SGFont.bodyMedium : SGFont.callout)
                .foregroundStyle(highlight ? SGColor.textPrimary : SGColor.textSecondary)
            Spacer()
            Text(value)
                .font(highlight ? SGFont.numericBody : SGFont.callout)
                .monospacedDigit()
                .foregroundStyle(highlight ? SGColor.primary : SGColor.textPrimary)
        }
        .padding(.horizontal, SGSpacing.md)
        .padding(.vertical, 11)
    }

    // MARK: - 4. Habit Time Machine (Compound Gold Projector)

    private struct TimeMachinePoint: Identifiable {
        let id: Int
        let year: Int
        let contributed: Double
        let projectedValue: Double
    }

    private var projectionSeries: [TimeMachinePoint] {
        let monthlyContribution = monthlySpend * (allocationRate / 100.0)
        let annualRate = 0.115 // Illustrative historical domestic gold CAGR (~11.5%)
        let monthlyRate = annualRate / 12.0

        return (0...horizonYears).map { year in
            let months = year * 12
            let principal = monthlyContribution * Double(months)
            let fv: Double
            if months == 0 {
                fv = 0
            } else {
                fv = monthlyContribution * ((pow(1.0 + monthlyRate, Double(months)) - 1.0) / monthlyRate) * (1.0 + monthlyRate)
            }
            return TimeMachinePoint(id: year, year: year, contributed: principal, projectedValue: fv)
        }
    }

    private var timeMachineHeroCard: some View {
        let activePoint = scrubbedYearPoint ?? projectionSeries.last ?? TimeMachinePoint(id: horizonYears, year: horizonYears, contributed: 0, projectedValue: 0)
        let unitPrice = NSDecimalNumber(decimal: vm.quote?.pricePerUnit ?? Decimal(string: "68.50")!).doubleValue
        let estUnits = Int((activePoint.projectedValue / max(1.0, unitPrice)).rounded(.down))
        let estGrams = Double(estUnits) * 0.01

        return SGCard(style: .elevated, padding: SGSpacing.md) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(scrubbedYearPoint != nil ? "Year \(activePoint.year) Projection" : "\(horizonYears)-Year Illustrative Habit Projection")
                        .font(SGFont.captionMedium)
                        .foregroundStyle(SGColor.textSecondary)

                    Text(SGFormat.inr(Decimal(Int(activePoint.projectedValue.rounded()))))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(SGColor.primary)
                        .contentTransition(.numericText())

                    Text("~\(estUnits) GOLDBEES (\(String(format: "%.1f", estGrams))g 24K) • Principal \(SGFormat.inr(Decimal(Int(activePoint.contributed.rounded()))))")
                        .font(SGFont.captionMedium)
                        .foregroundStyle(SGColor.textSecondary)
                }

                Chart {
                    ForEach(projectionSeries) { pt in
                        AreaMark(
                            x: .value("Year", pt.year),
                            y: .value("Projected", pt.projectedValue)
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [SGColor.accent.opacity(0.32), SGColor.accent.opacity(0.02)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                        LineMark(
                            x: .value("Year", pt.year),
                            y: .value("Principal", pt.contributed),
                            series: .value("Series", "Principal")
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(SGColor.textTertiary)
                        .lineStyle(StrokeStyle(lineWidth: 1.8, dash: [4, 4]))

                        LineMark(
                            x: .value("Year", pt.year),
                            y: .value("Projected", pt.projectedValue),
                            series: .value("Series", "Projected")
                        )
                        .interpolationMethod(.catmullRom)
                        .foregroundStyle(SGColor.primary)
                        .lineStyle(StrokeStyle(lineWidth: 2.8, lineCap: .round))
                    }

                    if let scrubbedYearPoint {
                        RuleMark(x: .value("Year", scrubbedYearPoint.year))
                            .foregroundStyle(SGColor.accent)
                            .lineStyle(StrokeStyle(lineWidth: 1.5))

                        PointMark(
                            x: .value("Year", scrubbedYearPoint.year),
                            y: .value("Projected", scrubbedYearPoint.projectedValue)
                        )
                        .symbolSize(80)
                        .foregroundStyle(SGColor.primary)
                    }
                }
                .frame(height: 185)
                .chartOverlay { proxy in
                    GeometryReader { geo in
                        Rectangle()
                            .fill(.clear)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        guard let plotFrame = proxy.plotFrame else { return }
                                        let x = value.location.x - geo[plotFrame].origin.x
                                        guard x >= 0, x <= geo[plotFrame].width else { return }
                                        if let yr: Double = proxy.value(atX: x) {
                                            let clampedYear = Int(yr.rounded()).clamped(to: 0...horizonYears)
                                            if scrubbedYearPoint?.year != clampedYear,
                                               let match = projectionSeries.first(where: { $0.year == clampedYear }) {
                                                SGHaptics.selection()
                                                scrubbedYearPoint = match
                                            }
                                        }
                                    }
                                    .onEnded { _ in
                                        scrubbedYearPoint = nil
                                    }
                            )
                    }
                }

                Picker("Horizon", selection: $horizonYears) {
                    Text("1Y").tag(1)
                    Text("3Y").tag(3)
                    Text("5Y").tag(5)
                    Text("10Y").tag(10)
                }
                .pickerStyle(.segmented)
                .onChange(of: horizonYears) { _, _ in
                    SGHaptics.selection()
                    scrubbedYearPoint = nil
                }
            }
        }
    }

    private var timeMachineControlsCard: some View {
        SGCard(style: .elevated) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Monthly UPI Spend")
                            .font(SGFont.body)
                            .foregroundStyle(SGColor.textSecondary)
                        Spacer()
                        Text(SGFormat.inr(Decimal(Int(monthlySpend))))
                            .font(SGFont.numericBody)
                            .foregroundStyle(SGColor.textPrimary)
                    }
                    Slider(value: $monthlySpend, in: 5000...100000, step: 2500)
                        .tint(SGColor.primary)
                }

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Average Rule Allocation")
                            .font(SGFont.body)
                            .foregroundStyle(SGColor.textSecondary)
                        Spacer()
                        Text("\(Int(allocationRate))% (\(SGFormat.inr(Decimal(Int(monthlySpend * allocationRate / 100.0))))/mo)")
                            .font(SGFont.numericBody)
                            .foregroundStyle(SGColor.primary)
                    }
                    Slider(value: $allocationRate, in: 1...15, step: 1)
                        .tint(SGColor.accent)
                }
            }
        }
    }

    // MARK: - Helpers

    private var fullLedgerHash: String {
        let sorted = vm.ledgerEntries.sorted { $0.sequenceNumber < $1.sequenceNumber }
        let canonical = sorted.map { entry in
            "\(entry.sequenceNumber)|\(entry.transactionReference)|\(entry.amount)|\(entry.outcome.rawValue)|\(entry.ruleVersion ?? 0)"
        }.joined(separator: ";")
        let digest = SHA256.hash(data: Data(canonical.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private var shortLedgerHash: String {
        let hash = fullLedgerHash
        return "\(hash.prefix(8))...\(hash.suffix(6))".uppercased()
    }

    private var auditReportText: String {
        """
        SPAREGOLD SIMULATION AUDIT REPORT
        Generated: \(Date().formatted(date: .abbreviated, time: .shortened))
        Instrument: Nippon India ETF Gold BeES (GOLDBEES)
        Holdings: \(SGFormat.units(vm.balanceSummary.totalUnitsHeld)) (~\(vm.estimatedGoldGrams)g 24K eq.)
        Invested Value: \(SGFormat.inrExact(vm.balanceSummary.investedHoldings))
        Net Pending Gold: \(SGFormat.inrExact(vm.balanceSummary.calculatedAllocation))
        Available Funding: \(SGFormat.inrExact(vm.balanceSummary.availableFunding))
        Ledger Entries: \(vm.ledgerEntries.count)
        SHA-256 Digest: \(fullLedgerHash)
        Note: Simulation mode only. Allocations are not owned gold and returns are not guaranteed.
        """
    }

    private func runLiveStressTest() {
        guard !isRunningSimulation else { return }
        isRunningSimulation = true
        simulationProgress = 0
        Task {
            await vm.runThirtyDaySimulation { stepText, progress in
                SGHaptics.selection()
                withAnimation(SGAnimation.subtleFade) {
                    simulationStatusText = stepText
                    simulationProgress = progress
                }
            }
            SGHaptics.success()
            isRunningSimulation = false
        }
    }
}

private extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self {
        min(max(self, limits.lowerBound), limits.upperBound)
    }
}
