import SwiftUI

public enum ActivityQuickFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case allocated = "Allocated"
    case review = "Needs Review"

    public var id: String { rawValue }
}

public struct ActivityFeedView: View {
    @Bindable var vm: AppViewModel

    @State private var quickFilter: ActivityQuickFilter = .all
    @State private var selectedCategory: SpendCategory? = nil
    @State private var isPresentingSimulateSheet: Bool = false
    @State private var inspectedTransaction: Transaction? = nil

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    private var filteredTransactions: [Transaction] {
        vm.transactions.filter { tx in
            if let selectedCategory, tx.category != selectedCategory {
                return false
            }
            switch quickFilter {
            case .all:
                return true
            case .allocated:
                let net = vm.ledgerEntries(for: tx).reduce(Decimal(0)) { $0 + $1.amount }
                return net > Decimal(0)
            case .review:
                return tx.needsCategoryConfirmation || tx.reportedIncorrect
            }
        }
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                headerSummaryRow

                Picker("Filter", selection: $quickFilter) {
                    ForEach(ActivityQuickFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)

                transactionListSection
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button {
                        selectedCategory = nil
                    } label: {
                        Label("All Categories", systemImage: selectedCategory == nil ? "checkmark" : "circle")
                    }
                    Divider()
                    ForEach(SpendCategory.allCases) { cat in
                        Button {
                            selectedCategory = (selectedCategory == cat) ? nil : cat
                        } label: {
                            Label(cat.rawValue, systemImage: selectedCategory == cat ? "checkmark" : "circle")
                        }
                    }
                } label: {
                    Image(systemName: selectedCategory == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        .foregroundStyle(SGColor.primary)
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    SGHaptics.impact(.light)
                    isPresentingSimulateSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text("Spend")
                    }
                    .font(SGFont.captionMedium)
                    .foregroundStyle(SGColor.primaryBackground)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(SGColor.primary)
                    .clipShape(Capsule())
                }
                .accessibilityIdentifier("btn_simulate_tx")
            }
        }
        .sheet(isPresented: $isPresentingSimulateSheet) {
            NavigationStack {
                SimulateTransactionSheet(vm: vm)
            }
        }
        .sheet(item: $inspectedTransaction) { tx in
            NavigationStack {
                TransactionDetailSheet(vm: vm, transactionId: tx.id)
            }
        }
    }

    private var headerSummaryRow: some View {
        let settledTotal = vm.transactions
            .filter { $0.status == .settled }
            .reduce(Decimal(0)) { $0 + $1.amount }
        let totalCalculated = vm.ledgerEntries.reduce(Decimal(0)) { $0 + $1.amount }

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Total Spend")
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
                Text(SGFormat.inr(settledTotal))
                    .font(SGFont.numericTitle)
                    .foregroundStyle(SGColor.textPrimary)
                    .sgPrivacyBlur(vm.isPrivacyModeEnabled)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Gold Calculated")
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
                Text("+\(SGFormat.inrExact(max(Decimal(0), totalCalculated)))")
                    .font(SGFont.numericTitle)
                    .foregroundStyle(SGColor.primary)
                    .sgPrivacyBlur(vm.isPrivacyModeEnabled)
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("summary_activity")
    }

    private var transactionListSection: some View {
        VStack(alignment: .leading, spacing: SGSpacing.xs) {
            if let selectedCategory {
                HStack {
                    Text("Filtered by \(selectedCategory.rawValue)")
                        .font(SGFont.captionMedium)
                        .foregroundStyle(SGColor.primary)
                    Spacer()
                    Button("Clear") {
                        self.selectedCategory = nil
                    }
                    .font(SGFont.captionMedium)
                    .foregroundStyle(SGColor.textSecondary)
                }
                .padding(.horizontal, 4)
            }

            if filteredTransactions.isEmpty {
                SGCard(style: .elevated) {
                    Text("No simulated transactions match this view.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                }
            } else {
                SGCard(style: .elevated, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredTransactions.enumerated()), id: \.element.id) { idx, tx in
                            let net = vm.ledgerEntries(for: tx).reduce(Decimal(0)) { $0 + $1.amount }

                            Button {
                                SGHaptics.impact(.light)
                                inspectedTransaction = tx
                            } label: {
                                HStack(spacing: SGSpacing.sm) {
                                    SGCategoryIcon(category: tx.category, size: 38)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.merchantName)
                                            .font(SGFont.bodyMedium)
                                            .foregroundStyle(SGColor.textPrimary)
                                            .lineLimit(1)

                                        if tx.needsCategoryConfirmation {
                                            Text("Tap to confirm category")
                                                .font(SGFont.captionMedium)
                                                .foregroundStyle(SGColor.warning)
                                        } else {
                                            Text(tx.category.rawValue)
                                                .font(SGFont.caption)
                                                .foregroundStyle(SGColor.textSecondary)
                                        }
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text(tx.status == .settled ? SGFormat.inr(tx.amount) : tx.status.rawValue)
                                            .font(SGFont.numericBody)
                                            .foregroundStyle(tx.status == .settled ? SGColor.textPrimary : SGColor.textSecondary)
                                            .sgPrivacyBlur(vm.isPrivacyModeEnabled)

                                        if net != Decimal(0) {
                                            Text(net > 0 ? "+\(SGFormat.inrExact(net))" : SGFormat.inrExact(net))
                                                .font(SGFont.captionMedium)
                                                .foregroundStyle(net > 0 ? SGColor.success : SGColor.error)
                                                .sgPrivacyBlur(vm.isPrivacyModeEnabled)
                                        }
                                    }
                                }
                                .padding(.horizontal, SGSpacing.md)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < filteredTransactions.count - 1 {
                                Divider()
                                    .padding(.leading, 66)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("list_transactions")
    }
}

// MARK: - Apple-Pay Style Live UPI Spend Simulator

public struct SimulateTransactionSheet: View {
    @Bindable var vm: AppViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var merchant: String = "Swiggy"
    @State private var amountText: String = "280"
    @State private var category: SpendCategory = .foodAndDining
    @State private var referenceText: String = ""
    @State private var isRefund: Bool = false
    @State private var needsConfirmation: Bool = false
    @State private var showAdvancedOptions: Bool = false
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false

    private struct SpendPreset: Identifiable {
        let id = UUID()
        let merchant: String
        let amount: String
        let category: SpendCategory
    }

    private let presets: [SpendPreset] = [
        SpendPreset(merchant: "Swiggy", amount: "280", category: .foodAndDining),
        SpendPreset(merchant: "Starbucks", amount: "340", category: .foodAndDining),
        SpendPreset(merchant: "Uber", amount: "185", category: .transport),
        SpendPreset(merchant: "BigBasket", amount: "1240", category: .groceries)
    ]

    private var parsedAmount: Decimal {
        ValidationService.parseDecimal(amountText) ?? Decimal(0)
    }

    private var livePreviewAmount: Decimal {
        vm.liveAllocationPreview(amount: parsedAmount, category: category, isRefund: isRefund)
    }

    private var livePreviewLabel: String {
        if isRefund { return "Refund — reverses matched allocation" }
        if livePreviewAmount > 0 { return "+\(SGFormat.inrExact(livePreviewAmount)) Pending Gold" }
        return "No active rule match"
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: SGSpacing.md) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: SGSpacing.xs) {
                        ForEach(presets) { preset in
                            Button("\(preset.merchant) ₹\(preset.amount)") {
                                SGHaptics.selection()
                                merchant = preset.merchant
                                amountText = preset.amount
                                category = preset.category
                                isRefund = false
                            }
                            .font(SGFont.captionMedium)
                            .foregroundStyle(merchant == preset.merchant && amountText == preset.amount ? SGColor.primaryBackground : SGColor.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(merchant == preset.merchant && amountText == preset.amount ? SGColor.primary : SGColor.surfaceCard)
                            .clipShape(Capsule())
                        }
                    }
                }

                SGCard(style: .elevated, padding: SGSpacing.lg) {
                    VStack(spacing: SGSpacing.sm) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("₹")
                                .font(.system(size: 30, weight: .semibold, design: .rounded))
                                .foregroundStyle(SGColor.textSecondary)
                            TextField("0", text: $amountText)
                                .keyboardType(.numbersAndPunctuation)
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundStyle(SGColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .frame(maxWidth: .infinity)

                        Text(livePreviewLabel)
                            .font(SGFont.captionMedium)
                            .foregroundStyle(livePreviewAmount > 0 ? SGColor.primary : SGColor.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(livePreviewAmount > 0 ? SGColor.accentSoft : SGColor.secondaryBackground)
                            .clipShape(Capsule())
                    }
                }

                SGCard(style: .elevated) {
                    VStack(spacing: SGSpacing.sm) {
                        HStack {
                            Text("Merchant")
                                .font(SGFont.body)
                                .foregroundStyle(SGColor.textSecondary)
                            Spacer()
                            TextField("Merchant Name", text: $merchant)
                                .multilineTextAlignment(.trailing)
                                .font(SGFont.bodyMedium)
                        }

                        Divider()

                        Picker("Category", selection: $category) {
                            ForEach(SpendCategory.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.menu)

                        Divider()

                        DisclosureGroup("Advanced Options", isExpanded: $showAdvancedOptions) {
                            VStack(spacing: SGSpacing.xs) {
                                Toggle("Simulate Refund", isOn: $isRefund)
                                    .tint(SGColor.primary)
                                Toggle("Uncertain Category", isOn: $needsConfirmation)
                                    .tint(SGColor.primary)
                                TextField("Custom Ref (Optional)", text: $referenceText)
                                    .textInputAutocapitalization(.characters)
                                    .font(SGFont.callout)
                            }
                            .padding(.top, SGSpacing.xs)
                        }
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                    }
                }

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
            SGButton("Simulate Spend", variant: .primary, isLoading: isSubmitting) {
                submit()
            }
            .padding(.horizontal, SGSpacing.md)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle("Simulate Spend")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func submit() {
        errorMessage = nil
        guard let amount = ValidationService.parseDecimal(amountText) else {
            errorMessage = "Enter a valid numeric amount."
            return
        }
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await vm.simulateTransaction(
                    merchant: merchant,
                    amount: amount,
                    category: category,
                    reference: referenceText.isEmpty ? nil : referenceText,
                    isRefund: isRefund,
                    needsCategoryConfirmation: needsConfirmation
                )
                SGHaptics.success()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Clean Transaction Detail Sheet

public struct TransactionDetailSheet: View {
    @Bindable var vm: AppViewModel
    let transactionId: UUID

    @Environment(\.dismiss) private var dismiss
    @State private var selectedCategory: SpendCategory = .other
    @State private var didLoad: Bool = false

    private var transaction: Transaction? {
        vm.transactions.first { $0.id == transactionId }
    }

    public var body: some View {
        ScrollView {
            if let tx = transaction {
                let entries = vm.ledgerEntries(for: tx)
                VStack(alignment: .leading, spacing: SGSpacing.md) {
                    SGCard(style: .elevated, padding: SGSpacing.lg) {
                        VStack(spacing: 6) {
                            SGCategoryIcon(category: tx.category, size: 48)
                            Text(tx.merchantName)
                                .font(SGFont.sectionTitle)
                                .foregroundStyle(SGColor.textPrimary)
                            Text(SGFormat.inrExact(tx.amount))
                                .font(.system(size: 34, weight: .bold, design: .rounded))
                                .foregroundStyle(SGColor.textPrimary)
                            Text("\(tx.status.rawValue) • \(tx.timestamp.formatted(date: .abbreviated, time: .shortened))")
                                .font(SGFont.caption)
                                .foregroundStyle(SGColor.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    SGCard(style: .elevated) {
                        VStack(alignment: .leading, spacing: SGSpacing.sm) {
                            Text("Gold Allocation")
                                .font(SGFont.cardTitle)
                                .foregroundStyle(SGColor.textPrimary)

                            if entries.isEmpty {
                                Text(tx.needsCategoryConfirmation ? "Waiting for category confirmation." : "No active rule matched this spend.")
                                    .font(SGFont.callout)
                                    .foregroundStyle(SGColor.textSecondary)
                            } else {
                                ForEach(entries) { entry in
                                    HStack {
                                        Text(entry.formulaDescription)
                                            .font(SGFont.callout)
                                            .foregroundStyle(SGColor.textSecondary)
                                        Spacer()
                                        Text(entry.amount >= 0 ? "+\(SGFormat.inrExact(entry.amount))" : SGFormat.inrExact(entry.amount))
                                            .font(SGFont.numericBody)
                                            .foregroundStyle(entry.amount >= 0 ? SGColor.success : SGColor.error)
                                    }
                                }
                            }
                        }
                    }

                    SGCard(style: .elevated) {
                        VStack(alignment: .leading, spacing: SGSpacing.sm) {
                            Picker("Category", selection: $selectedCategory) {
                                ForEach(SpendCategory.allCases) { item in
                                    Text(item.rawValue).tag(item)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityIdentifier("picker_tx_category")

                            if tx.needsCategoryConfirmation {
                                SGButton("Confirm Category", variant: .primary) {
                                    SGHaptics.success()
                                    Task { await vm.confirmCategory(transactionId: tx.id, category: selectedCategory) }
                                }
                                .accessibilityIdentifier("btn_confirm_category")
                            } else {
                                SGButton("Update Category", variant: .secondary) {
                                    SGHaptics.selection()
                                    Task { await vm.confirmCategory(transactionId: tx.id, category: selectedCategory) }
                                }
                                .accessibilityIdentifier("btn_correct_category")
                            }

                            if !tx.reportedIncorrect {
                                Button("Report Incorrect Transaction", role: .destructive) {
                                    Task { await vm.reportIncorrect(transactionId: tx.id) }
                                }
                                .font(SGFont.callout)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 4)
                                .accessibilityIdentifier("btn_report_incorrect")
                            }
                        }
                    }
                }
                .padding(SGSpacing.md)
                .onAppear {
                    if !didLoad {
                        selectedCategory = tx.category
                        didLoad = true
                    }
                }
            }
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
    }
}
