import SwiftUI

public struct PendingGoldView: View {
    @Bindable var vm: AppViewModel

    @State private var isPresentingReviewSheet: Bool = false
    @State private var activeOrderIdempotencyKey: String = UUID().uuidString

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                heroPendingCard
                balancesGroupCard
                historySection

                SGCompactDisclosureFooter(
                    "Calculated allocations are not owned gold and are not cash held by SpareGold."
                )
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Pending Gold")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $isPresentingReviewSheet) {
            NavigationStack {
                MockOrderReviewSheet(vm: vm, idempotencyKey: activeOrderIdempotencyKey)
            }
        }
    }

    // MARK: - Centered Apple-Cash Style Hero Card

    private var heroPendingCard: some View {
        let progress = min(1.0, max(0.0, Double(truncating: vm.balanceSummary.thresholdProgress as NSNumber)))
        let thresholdText = vm.balanceSummary.oneUnitThreshold.map { SGFormat.inrExact($0) } ?? "—"

        return SGCard(style: .elevated, padding: SGSpacing.lg) {
            VStack(spacing: SGSpacing.md) {
                VStack(spacing: 4) {
                    Text("Calculated Balance")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)

                    Text(SGFormat.inrExact(vm.balanceSummary.calculatedAllocation))
                        .font(.system(size: 42, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(SGColor.textPrimary)
                        .contentTransition(.numericText())
                        .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("bucket_calculated_allocation")

                VStack(spacing: 8) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(SGColor.secondaryBackground)
                            Capsule()
                                .fill(SGColor.accent)
                                .frame(width: max(6, geo.size.width * progress))
                        }
                    }
                    .frame(height: 6)

                    if vm.balanceSummary.isMarketDataUnavailable || vm.quote == nil {
                        Text("Market pricing temporarily unavailable")
                            .font(SGFont.caption)
                            .foregroundStyle(SGColor.warning)
                    } else if vm.balanceSummary.isThresholdReached {
                        Text("Eligible for up to \(SGFormat.units(vm.balanceSummary.maxAffordableUnits)) (\(thresholdText) per unit)")
                            .font(SGFont.caption)
                            .foregroundStyle(SGColor.textSecondary)
                    } else {
                        Text("Reach \(thresholdText) to unlock 1 whole GOLDBEES unit")
                            .font(SGFont.caption)
                            .foregroundStyle(SGColor.textSecondary)
                    }
                }

                SGButton(
                    "Review Investment",
                    variant: .primary,
                    isDisabled: !vm.balanceSummary.isThresholdReached || vm.balanceSummary.isMarketDataUnavailable
                ) {
                    SGHaptics.impact(.medium)
                    activeOrderIdempotencyKey = "MOCK-ORD-\(UUID().uuidString)"
                    isPresentingReviewSheet = true
                }
                .accessibilityIdentifier("btn_review_investment")
            }
        }
    }

    // MARK: - Clean 2-Row Balances Card

    private var balancesGroupCard: some View {
        SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("Available Funding")
                        .font(SGFont.body)
                        .foregroundStyle(SGColor.textPrimary)
                    Spacer()
                    Text(SGFormat.inrExact(vm.balanceSummary.availableFunding))
                        .font(SGFont.numericBody)
                        .foregroundStyle(SGColor.textSecondary)
                        .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                }
                .padding(.horizontal, SGSpacing.md)
                .padding(.vertical, 14)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("bucket_available_funding")

                Divider()
                    .padding(.leading, SGSpacing.md)

                HStack {
                    Text("Invested Gold BeES")
                        .font(SGFont.body)
                        .foregroundStyle(SGColor.textPrimary)
                    Spacer()
                    Text("\(SGFormat.inrExact(vm.balanceSummary.investedHoldings)) (\(SGFormat.units(vm.balanceSummary.totalUnitsHeld)))")
                        .font(SGFont.numericBody)
                        .foregroundStyle(SGColor.textSecondary)
                        .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                }
                .padding(.horizontal, SGSpacing.md)
                .padding(.vertical, 14)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("bucket_invested_holdings")
            }
        }
    }

    // MARK: - Clean 2-Line Ledger History

    private var historySection: some View {
        let sortedEntries = vm.ledgerEntries.sorted { lhs, rhs in
            if lhs.timestamp != rhs.timestamp {
                return lhs.timestamp > rhs.timestamp
            }
            return lhs.sequenceNumber > rhs.sequenceNumber
        }

        return VStack(alignment: .leading, spacing: SGSpacing.xs) {
            Text("History")
                .font(SGFont.sectionTitle)
                .foregroundStyle(SGColor.textPrimary)
                .padding(.horizontal, 2)

            if sortedEntries.isEmpty {
                SGCard(style: .elevated) {
                    Text("No allocation entries yet.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                }
            } else {
                SGCard(style: .elevated, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(sortedEntries.enumerated()), id: \.element.id) { idx, entry in
                            let merchantName = vm.transactions.first(where: { $0.id == entry.transactionId })?.merchantName
                                ?? entry.transactionReference

                            HStack(spacing: SGSpacing.sm) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(merchantName)
                                        .font(SGFont.bodyMedium)
                                        .foregroundStyle(SGColor.textPrimary)
                                    Text(entry.formulaDescription)
                                        .font(SGFont.caption)
                                        .foregroundStyle(SGColor.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Text(signedINR(entry.amount))
                                    .font(SGFont.numericBody)
                                    .foregroundStyle(entry.amount < 0 ? SGColor.error : (entry.amount > 0 ? SGColor.success : SGColor.textSecondary))
                                    .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                            }
                            .padding(.horizontal, SGSpacing.md)
                            .padding(.vertical, 12)

                            if idx < sortedEntries.count - 1 {
                                Divider()
                                    .padding(.leading, SGSpacing.md)
                            }
                        }
                    }
                }
            }
        }
    }

    private func signedINR(_ value: Decimal) -> String {
        if value > Decimal(0) {
            return "+\(SGFormat.inrExact(value))"
        }
        return SGFormat.inrExact(value)
    }
}

public struct MockOrderReviewSheet: View {
    @Bindable var vm: AppViewModel
    let idempotencyKey: String

    @Environment(\.dismiss) private var dismiss

    @State private var selectedUnits: Int = 1
    @State private var preview: OrderPreview?
    @State private var errorMessage: String?
    @State private var isConfirming: Bool = false

    private var maxUnits: Int {
        max(1, NSDecimalNumber(decimal: vm.balanceSummary.maxAffordableUnits).intValue)
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGCard(style: .elevated, padding: SGSpacing.lg) {
                    VStack(spacing: 6) {
                        Text("GOLDBEES Mock Order")
                            .font(SGFont.callout)
                            .foregroundStyle(SGColor.textSecondary)

                        if let preview {
                            Text(SGFormat.inrExact(preview.totalOrderAmount))
                                .font(.system(size: 38, weight: .bold, design: .rounded))
                                .foregroundStyle(SGColor.textPrimary)
                        } else {
                            ProgressView()
                        }

                        Text("Nippon India ETF Gold BeES")
                            .font(SGFont.caption)
                            .foregroundStyle(SGColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }

                SGCard(style: .elevated) {
                    VStack(spacing: SGSpacing.sm) {
                        Stepper("Quantity: \(selectedUnits) unit(s)", value: $selectedUnits, in: 1...maxUnits)
                            .font(SGFont.bodyMedium)
                            .onChange(of: selectedUnits) { _, newValue in
                                SGHaptics.selection()
                                Task { await refreshPreview(units: newValue) }
                            }

                        if let preview {
                            Divider()
                            reviewRow("Unit Price", SGFormat.inrExact(preview.quote.pricePerUnit))
                            reviewRow("Est. Charges", SGFormat.inrExact(preview.estimatedCharges))
                            reviewRow("Funding Available", SGFormat.inrExact(preview.balanceSummary.availableFunding))
                        }
                    }
                }

                SGCompactDisclosureFooter(
                    "Simulation mode only — confirming never places a real investment order."
                )

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                }
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SGButton(
                "Confirm Mock Order",
                variant: .primary,
                isLoading: isConfirming,
                isDisabled: preview == nil || vm.isMarketDataUnavailable
            ) {
                confirmOrder()
            }
            .accessibilityIdentifier("btn_confirm_mock_order")
            .padding(.horizontal, SGSpacing.md)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle("Review Order")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .task {
            await refreshPreview(units: selectedUnits)
        }
    }

    private func reviewRow(_ label: String, _ value: String) -> some View {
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

    private func refreshPreview(units: Int) async {
        errorMessage = nil
        do {
            preview = try await vm.prepareOrderPreview(requestedUnits: Decimal(units))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func confirmOrder() {
        guard !isConfirming else { return }
        errorMessage = nil
        isConfirming = true
        Task {
            defer { isConfirming = false }
            do {
                _ = try await vm.submitMockOrder(
                    idempotencyKey: idempotencyKey,
                    requestedUnits: Decimal(selectedUnits)
                )
                SGHaptics.success()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
