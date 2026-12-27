import Charts
import SwiftUI

public struct PortfolioView: View {
    @Bindable var vm: AppViewModel

    @State private var inspectedOrder: InvestmentOrder? = nil
    @State private var scrubbedPoint: PortfolioDataPoint? = nil

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                unifiedStocksHeroCard
                positionSummaryCard
                ordersSection

                SGCompactDisclosureFooter(
                    "Simulated & historical GOLDBEES data • Returns are not guaranteed."
                )
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Portfolio")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $inspectedOrder) { order in
            NavigationStack {
                OrderDetailSheet(vm: vm, orderId: order.id)
            }
        }
    }

    // MARK: - Unified Apple-Stocks Hero + Scrubbable Chart

    private var unifiedStocksHeroCard: some View {
        let displayValue = scrubbedPoint?.portfolioValue ?? vm.balanceSummary.investedHoldings
        let goldGramsString = String(format: "%.2f", NSDecimalNumber(decimal: vm.estimatedGoldGrams).doubleValue)

        return SGCard(style: .elevated, padding: SGSpacing.md) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("GOLDBEES • \(SGFormat.units(vm.balanceSummary.totalUnitsHeld)) (~\(goldGramsString)g)")
                        .font(SGFont.captionMedium)
                        .foregroundStyle(SGColor.textSecondary)

                    Text(SGFormat.inrExact(displayValue))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(SGColor.textPrimary)
                        .contentTransition(.numericText())
                        .sgPrivacyBlur(vm.isPrivacyModeEnabled)

                    if let scrubbedPoint {
                        Text("\(scrubbedPoint.date.formatted(date: .abbreviated, time: .omitted)) • NAV \(SGFormat.inrExact(scrubbedPoint.unitPrice))")
                            .font(SGFont.captionMedium)
                            .foregroundStyle(SGColor.textSecondary)
                    } else {
                        Text("\(signedINR(vm.balanceSummary.gainLoss)) (\(SGFormat.percentage(vm.balanceSummary.gainLossPercentage)))")
                            .font(SGFont.callout)
                            .foregroundStyle(vm.balanceSummary.gainLoss >= 0 ? SGColor.success : SGColor.error)
                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                    }
                }

                if vm.isMarketDataUnavailable || vm.historicalPoints.isEmpty {
                    Text("Market chart temporarily unavailable.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 150)
                } else {
                    Chart {
                        ForEach(vm.historicalPoints) { point in
                            AreaMark(
                                x: .value("Date", point.date),
                                y: .value("Value", NSDecimalNumber(decimal: point.portfolioValue).doubleValue)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [SGColor.primary.opacity(0.18), SGColor.primary.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )

                            LineMark(
                                x: .value("Date", point.date),
                                y: .value("Value", NSDecimalNumber(decimal: point.portfolioValue).doubleValue)
                            )
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(SGColor.primary)
                            .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
                        }

                        if let scrubbedPoint {
                            RuleMark(x: .value("Date", scrubbedPoint.date))
                                .foregroundStyle(SGColor.accent)
                                .lineStyle(StrokeStyle(lineWidth: 1.5))

                            PointMark(
                                x: .value("Date", scrubbedPoint.date),
                                y: .value("Value", NSDecimalNumber(decimal: scrubbedPoint.portfolioValue).doubleValue)
                            )
                            .symbolSize(70)
                            .foregroundStyle(SGColor.primary)
                        }
                    }
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .frame(height: 165)
                    .chartOverlay { proxy in
                        GeometryReader { geo in
                            Rectangle()
                                .fill(.clear)
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            guard let plotFrame = proxy.plotFrame else { return }
                                            let origin = geo[plotFrame].origin
                                            let locationX = value.location.x - origin.x
                                            guard locationX >= 0, locationX <= geo[plotFrame].width else { return }
                                            if let date: Date = proxy.value(atX: locationX),
                                               let nearest = nearestPoint(to: date),
                                               scrubbedPoint?.id != nearest.id {
                                                SGHaptics.selection()
                                                scrubbedPoint = nearest
                                            }
                                        }
                                        .onEnded { _ in
                                            withAnimation(SGAnimation.subtleFade) {
                                                scrubbedPoint = nil
                                            }
                                        }
                                )
                        }
                    }
                }

                Picker("Timeframe", selection: Binding(
                    get: { vm.selectedTimeframe },
                    set: { newValue in
                        SGHaptics.selection()
                        scrubbedPoint = nil
                        Task { await vm.selectTimeframe(newValue) }
                    }
                )) {
                    ForEach(PortfolioTimeframe.allCases) { tf in
                        Text(tf.rawValue).tag(tf)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("picker_timeframe")
            }
        }
    }

    private func nearestPoint(to targetDate: Date) -> PortfolioDataPoint? {
        vm.historicalPoints.min { lhs, rhs in
            abs(lhs.date.timeIntervalSince(targetDate)) < abs(rhs.date.timeIntervalSince(targetDate))
        }
    }

    // MARK: - Clean 3-Row Position Card

    private var positionSummaryCard: some View {
        let currentPrice = vm.quote?.pricePerUnit ?? vm.holding?.currentMarketPrice ?? Decimal(0)

        return SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                summaryRow("Total Invested", SGFormat.inrExact(vm.balanceSummary.totalInvestedCost))
                Divider().padding(.leading, SGSpacing.md)
                summaryRow("Average Price", SGFormat.inrExact(vm.holding?.averagePurchasePrice ?? Decimal(0)))
                Divider().padding(.leading, SGSpacing.md)
                summaryRow("Live Unit Price", SGFormat.inrExact(currentPrice))
            }
        }
    }

    private func summaryRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(SGFont.body)
                .foregroundStyle(SGColor.textPrimary)
            Spacer()
            Text(value)
                .font(SGFont.numericBody)
                .foregroundStyle(SGColor.textSecondary)
                .sgPrivacyBlur(vm.isPrivacyModeEnabled)
        }
        .padding(.horizontal, SGSpacing.md)
        .padding(.vertical, 14)
    }

    // MARK: - Clean Minimal Orders List

    private var ordersSection: some View {
        VStack(alignment: .leading, spacing: SGSpacing.xs) {
            Text("Orders")
                .font(SGFont.sectionTitle)
                .foregroundStyle(SGColor.textPrimary)
                .padding(.horizontal, 2)

            if vm.orders.isEmpty {
                SGCard(style: .elevated) {
                    Text("No mock orders yet.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                }
            } else {
                SGCard(style: .elevated, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(vm.orders.enumerated()), id: \.element.id) { idx, order in
                            Button {
                                SGHaptics.impact(.light)
                                inspectedOrder = order
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(order.symbol) • \(SGFormat.units(order.requestedUnits))")
                                            .font(SGFont.bodyMedium)
                                            .foregroundStyle(SGColor.textPrimary)
                                        Text(order.createdAt.formatted(date: .abbreviated, time: .shortened))
                                            .font(SGFont.caption)
                                            .foregroundStyle(SGColor.textSecondary)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(SGFormat.inrExact(order.totalOrderAmount))
                                            .font(SGFont.numericBody)
                                            .foregroundStyle(SGColor.textPrimary)
                                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                                        Text(order.status.rawValue)
                                            .font(SGFont.caption)
                                            .foregroundStyle(order.status == .filled ? SGColor.success : SGColor.textSecondary)
                                    }
                                }
                                .padding(.horizontal, SGSpacing.md)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < vm.orders.count - 1 {
                                Divider()
                                    .padding(.leading, SGSpacing.md)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("list_orders")
    }

    private func signedINR(_ value: Decimal) -> String {
        value > Decimal(0) ? "+\(SGFormat.inrExact(value))" : SGFormat.inrExact(value)
    }
}

public struct OrderDetailSheet: View {
    @Bindable var vm: AppViewModel
    let orderId: UUID

    @Environment(\.dismiss) private var dismiss
    @State private var transitionError: String?

    private var order: InvestmentOrder? {
        vm.orders.first { $0.id == orderId }
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            if let order {
                VStack(alignment: .leading, spacing: SGSpacing.md) {
                    SGCard(style: .elevated, padding: SGSpacing.lg) {
                        VStack(spacing: 6) {
                            Text("\(order.symbol) • \(order.status.rawValue)")
                                .font(SGFont.callout)
                                .foregroundStyle(SGColor.textSecondary)
                            Text(SGFormat.inrExact(order.totalOrderAmount))
                                .font(.system(size: 36, weight: .bold, design: .rounded))
                                .foregroundStyle(SGColor.textPrimary)
                            Text("\(SGFormat.units(order.filledUnits)) of \(SGFormat.units(order.requestedUnits)) filled")
                                .font(SGFont.caption)
                                .foregroundStyle(SGColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    SGCard(style: .elevated) {
                        VStack(spacing: SGSpacing.sm) {
                            row("Price per Unit", SGFormat.inrExact(order.pricePerUnit))
                            Divider()
                            row("Charges", SGFormat.inrExact(order.estimatedCharges))
                            Divider()
                            row("Filled Amount", SGFormat.inrExact(order.filledAmount))
                        }
                    }

                    let validTargets = OrderStatus.allCases.filter { target in
                        if target == .partiallyFilled {
                            return vm.container.orderExecutionEngine.isValidTransition(from: order.status, to: target)
                                && order.requestedUnits > order.filledUnits + Decimal(1)
                        }
                        return vm.container.orderExecutionEngine.isValidTransition(from: order.status, to: target)
                    }

                    if !validTargets.isEmpty {
                        SGCard(style: .elevated) {
                            VStack(alignment: .leading, spacing: SGSpacing.xs) {
                                Text("Simulate Order Lifecycle")
                                    .font(SGFont.cardTitle)
                                    .foregroundStyle(SGColor.textPrimary)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: SGSpacing.xs) {
                                        ForEach(validTargets) { target in
                                            Button(target.rawValue) {
                                                applyTransition(order: order, to: target)
                                            }
                                            .font(SGFont.captionMedium)
                                            .foregroundStyle(target == .reversed || target == .rejected ? SGColor.error : SGColor.primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(SGColor.secondaryBackground)
                                            .clipShape(Capsule())
                                        }
                                    }
                                }

                                if let transitionError {
                                    Text(transitionError)
                                        .font(SGFont.caption)
                                        .foregroundStyle(SGColor.error)
                                }
                            }
                        }
                    }
                }
                .padding(SGSpacing.md)
            }
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Order Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private func applyTransition(order: InvestmentOrder, to target: OrderStatus) {
        transitionError = nil
        Task {
            do {
                let partialUnits: Decimal? = (target == .partiallyFilled) ? (order.filledUnits + Decimal(1)) : nil
                let reason: String? = (target == .rejected || target == .cancelled || target == .reversed)
                    ? "Triggered \(target.rawValue) in simulator"
                    : nil
                try await vm.transitionOrder(
                    orderId: order.id,
                    to: target,
                    filledUnits: partialUnits,
                    reason: reason
                )
                SGHaptics.success()
            } catch {
                transitionError = error.localizedDescription
            }
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(SGFont.body)
                .foregroundStyle(SGColor.textSecondary)
            Spacer()
            Text(value)
                .font(SGFont.numericBody)
                .foregroundStyle(SGColor.textPrimary)
        }
    }
}
