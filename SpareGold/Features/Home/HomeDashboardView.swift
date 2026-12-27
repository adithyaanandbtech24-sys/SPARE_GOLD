import SwiftUI

public struct HomeDashboardView: View {
    @Bindable var vm: AppViewModel

    @State private var isPresentingNotifications: Bool = false
    @State private var isPresentingSimulateSpend: Bool = false
    @State private var isPresentingMonthlyDetail: Bool = false

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    private var firstName: String {
        let full = vm.user?.fullName ?? "Investor"
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                topBar
                portfolioHeroCard
                primaryActionPair
                pendingGoldCard
                intelligenceLauncher
                overviewGroupCard
                recentActivitySection

                SGCompactDisclosureFooter(
                    "Simulation mode • Allocations are not owned gold or cash held."
                )
            }
            .padding(.horizontal, SGSpacing.md)
            .padding(.top, SGSpacing.xs)
            .padding(.bottom, SGSpacing.lg)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isPresentingNotifications) {
            NavigationStack {
                NotificationCentreView(vm: vm)
            }
        }
        .sheet(isPresented: $isPresentingSimulateSpend) {
            NavigationStack {
                SimulateTransactionSheet(vm: vm)
            }
        }
        .sheet(isPresented: $isPresentingMonthlyDetail) {
            NavigationStack {
                MonthlyActivityDetailSheet(vm: vm)
            }
            .presentationDetents([.medium])
        }
    }

    // MARK: - Minimal Top Bar

    private var topBar: some View {
        HStack(alignment: .center) {
            Text("Hi, \(firstName)")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(SGColor.textPrimary)

            Spacer()

            HStack(spacing: 8) {
                Button {
                    SGHaptics.selection()
                    withAnimation(SGAnimation.subtleFade) {
                        vm.isPrivacyModeEnabled.toggle()
                    }
                } label: {
                    Image(systemName: vm.isPrivacyModeEnabled ? "eye.slash" : "eye")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(SGColor.textSecondary)
                        .frame(width: 36, height: 36)
                        .background(SGColor.surfaceCard)
                        .clipShape(Circle())
                }
                .accessibilityIdentifier("btn_privacy_toggle")

                Button {
                    SGHaptics.impact(.light)
                    isPresentingNotifications = true
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bell")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(SGColor.textSecondary)
                            .frame(width: 36, height: 36)
                            .background(SGColor.surfaceCard)
                            .clipShape(Circle())

                        if vm.unreadNotificationCount > 0 {
                            Circle()
                                .fill(SGColor.error)
                                .frame(width: 8, height: 8)
                                .offset(x: -2, y: 2)
                        }
                    }
                }
                .accessibilityIdentifier("btn_notifications")
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Calm Apple-Savings Hero Card

    private var portfolioHeroCard: some View {
        Button {
            SGHaptics.selection()
            vm.selectedTab = .portfolio
        } label: {
            SGCard(style: .forest, padding: SGSpacing.lg) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gold BeES Value")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.primaryBackground.opacity(0.75))

                    Text(SGFormat.inrExact(vm.balanceSummary.investedHoldings))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(SGColor.primaryBackground)
                        .contentTransition(.numericText())
                        .sgPrivacyBlur(vm.isPrivacyModeEnabled)

                    HStack(spacing: 6) {
                        Text("\(SGFormat.units(vm.balanceSummary.totalUnitsHeld))")
                            .foregroundStyle(SGColor.primaryBackground.opacity(0.85))
                        Text("•")
                            .foregroundStyle(SGColor.primaryBackground.opacity(0.45))
                        Text("\(signedINR(vm.balanceSummary.gainLoss)) (\(SGFormat.percentage(vm.balanceSummary.gainLossPercentage)))")
                            .foregroundStyle(SGColor.accentSoft)
                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                    }
                    .font(SGFont.callout)
                    .padding(.top, 2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("card_portfolio_overview")
    }

    // MARK: - 2 Clean Apple-Wallet Action Buttons

    private var primaryActionPair: some View {
        HStack(spacing: SGSpacing.sm) {
            Button {
                SGHaptics.impact(.medium)
                isPresentingSimulateSpend = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                    Text("Simulate Spend")
                        .font(SGFont.bodyMedium)
                }
                .foregroundStyle(SGColor.primaryBackground)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(SGColor.primary)
                .clipShape(RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous))
            }

            NavigationLink {
                RuleStudioView(vm: vm)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Rules")
                        .font(SGFont.bodyMedium)
                }
                .foregroundStyle(SGColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(SGColor.surfaceCard)
                .clipShape(RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous)
                        .strokeBorder(SGColor.borderSubtle, lineWidth: 1)
                }
            }
            .accessibilityIdentifier("btn_quick_add_rule")
        }
    }

    // MARK: - Clean Minimal Pending Gold Card

    private var pendingGoldCard: some View {
        let progress = min(1.0, max(0.0, Double(truncating: vm.balanceSummary.thresholdProgress as NSNumber)))
        let thresholdText = vm.balanceSummary.oneUnitThreshold.map { SGFormat.inr($0) } ?? "—"

        return Button {
            SGHaptics.selection()
            vm.selectedTab = .pendingGold
        } label: {
            SGCard(style: .elevated, padding: SGSpacing.md) {
                VStack(alignment: .leading, spacing: SGSpacing.sm) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Pending Gold")
                                .font(SGFont.callout)
                                .foregroundStyle(SGColor.textSecondary)

                            Text(SGFormat.inrExact(vm.balanceSummary.calculatedAllocation))
                                .font(.system(size: 26, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(SGColor.textPrimary)
                                .contentTransition(.numericText())
                                .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                        }

                        Spacer()

                        HStack(spacing: 4) {
                            Text(vm.balanceSummary.isThresholdReached ? "Ready" : "Target \(thresholdText)")
                                .font(SGFont.callout)
                                .foregroundStyle(vm.balanceSummary.isThresholdReached ? SGColor.primary : SGColor.textSecondary)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(SGColor.textTertiary)
                        }
                        .accessibilityIdentifier("btn_view_pending_gold")
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(SGColor.secondaryBackground)
                            Capsule()
                                .fill(SGColor.accent)
                                .frame(width: max(6, geo.size.width * progress))
                        }
                    }
                    .frame(height: 5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("card_pending_gold")
    }

    // MARK: - Gold Intelligence Lab Launcher

    private var intelligenceLauncher: some View {
        NavigationLink {
            GoldIntelligenceLabView(vm: vm)
        } label: {
            HStack(spacing: SGSpacing.sm) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.96, green: 0.86, blue: 0.58), SGColor.accent],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 38, height: 38)
                    Image(systemName: "cube.transparent.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(SGColor.primary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gold Intelligence Lab")
                        .font(SGFont.bodyMedium)
                        .foregroundStyle(SGColor.textPrimary)
                    Text("3D vault • 30-day simulation • Time machine")
                        .font(SGFont.caption)
                        .foregroundStyle(SGColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(SGColor.textTertiary)
            }
            .padding(SGSpacing.md)
            .background(SGColor.surfaceCard)
            .clipShape(RoundedRectangle(cornerRadius: SGRadius.lg, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: SGRadius.lg, style: .continuous)
                    .strokeBorder(SGColor.accent.opacity(0.45), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("btn_open_intelligence_lab")
    }

    // MARK: - Clean Inset-Grouped Overview Rows

    private var overviewGroupCard: some View {
        let budget = vm.user?.preferences.monthlyInvestmentBudget ?? Decimal(0)
        let activeCount = vm.rules.filter { $0.status == .active }.count
        let isGlobalPaused = vm.user?.globalRulesPaused == true

        return SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                Button {
                    SGHaptics.impact(.light)
                    isPresentingMonthlyDetail = true
                } label: {
                    HStack {
                        Text("Monthly Budget")
                            .font(SGFont.body)
                            .foregroundStyle(SGColor.textPrimary)
                        Spacer()
                        Text("\(SGFormat.inr(vm.monthlySummary.calculatedAllocations)) of \(SGFormat.inr(budget))")
                            .font(SGFont.callout)
                            .foregroundStyle(SGColor.textSecondary)
                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SGColor.textTertiary)
                    }
                    .padding(.horizontal, SGSpacing.md)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("card_monthly_activity")

                Divider()
                    .padding(.leading, SGSpacing.md)

                NavigationLink {
                    RuleStudioView(vm: vm)
                } label: {
                    HStack {
                        Text("Allocation Rules")
                            .font(SGFont.body)
                            .foregroundStyle(SGColor.textPrimary)
                        Spacer()
                        Text(isGlobalPaused ? "Paused" : "\(activeCount) active")
                            .font(SGFont.callout)
                            .foregroundStyle(isGlobalPaused ? SGColor.warning : SGColor.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(SGColor.textTertiary)
                    }
                    .padding(.horizontal, SGSpacing.md)
                    .padding(.vertical, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Clean 3-Row Recent Activity

    private var recentActivitySection: some View {
        let recent = Array(vm.transactions.prefix(3))

        return VStack(alignment: .leading, spacing: SGSpacing.xs) {
            HStack {
                Text("Recent")
                    .font(SGFont.sectionTitle)
                    .foregroundStyle(SGColor.textPrimary)
                Spacer()
                Button("See All") {
                    vm.selectedTab = .activity
                }
                .font(SGFont.callout)
                .foregroundStyle(SGColor.primary)
                .accessibilityIdentifier("btn_quick_view_activity")
            }
            .padding(.horizontal, 2)

            if recent.isEmpty {
                SGCard(style: .elevated) {
                    Text("No simulated transactions yet.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                }
            } else {
                SGCard(style: .elevated, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(recent.enumerated()), id: \.element.id) { idx, tx in
                            let netAlloc = netAllocation(for: tx)
                            Button {
                                vm.selectedTab = .activity
                            } label: {
                                HStack(spacing: SGSpacing.sm) {
                                    SGCategoryIcon(category: tx.category, size: 36)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.merchantName)
                                            .font(SGFont.bodyMedium)
                                            .foregroundStyle(SGColor.textPrimary)
                                            .lineLimit(1)
                                        Text(tx.category.rawValue)
                                            .font(SGFont.caption)
                                            .foregroundStyle(SGColor.textSecondary)
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(SGFormat.inr(tx.amount))
                                            .font(SGFont.numericBody)
                                            .foregroundStyle(SGColor.textPrimary)
                                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                                        if netAlloc != Decimal(0) {
                                            Text("\(signedINR(netAlloc)) Gold")
                                                .font(SGFont.captionMedium)
                                                .foregroundStyle(netAlloc > 0 ? SGColor.success : SGColor.textSecondary)
                                                .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                                        }
                                    }
                                }
                                .padding(.horizontal, SGSpacing.md)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < recent.count - 1 {
                                Divider()
                                    .padding(.leading, 64)
                            }
                        }
                    }
                }
            }
        }
    }

    private func netAllocation(for tx: Transaction) -> Decimal {
        vm.ledgerEntries(for: tx).reduce(Decimal(0)) { $0 + $1.amount }
    }

    private func signedINR(_ value: Decimal) -> String {
        if value > Decimal(0) {
            return "+\(SGFormat.inrExact(value))"
        }
        return SGFormat.inrExact(value)
    }
}

private struct MonthlyActivityDetailSheet: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let budget = vm.user?.preferences.monthlyInvestmentBudget ?? Decimal(0)
        let dailyLimit = vm.user?.preferences.dailyAllocationLimit ?? Decimal(0)
        let buffer = vm.user?.preferences.minimumCashBuffer ?? Decimal(0)

        ScrollView {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGCard(style: .elevated) {
                    VStack(spacing: SGSpacing.sm) {
                        detailRow("Monthly Spend", SGFormat.inrExact(vm.monthlySummary.totalSpending))
                        Divider()
                        detailRow("Allocations This Month", SGFormat.inrExact(vm.monthlySummary.calculatedAllocations))
                        Divider()
                        detailRow("Monthly Budget", SGFormat.inrExact(budget))
                        Divider()
                        detailRow("Daily Limit", SGFormat.inrExact(dailyLimit))
                        Divider()
                        detailRow("Minimum Cash Buffer", SGFormat.inrExact(buffer))
                    }
                }
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Monthly Budget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(SGFont.body)
                .foregroundStyle(SGColor.textSecondary)
            Spacer()
            Text(value)
                .font(SGFont.numericBody)
                .foregroundStyle(SGColor.textPrimary)
        }
    }
}
