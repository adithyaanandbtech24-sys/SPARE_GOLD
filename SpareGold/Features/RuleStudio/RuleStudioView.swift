import SwiftUI

public struct RuleStudioView: View {
    @Bindable var vm: AppViewModel

    @State private var isPresentingEditor: Bool = false
    @State private var editingRule: AllocationRule?

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    private var sortedRules: [AllocationRule] {
        vm.rules.sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                // Clean Quick Presets Row
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: SGSpacing.xs) {
                        ForEach(SmartRuleTemplate.presets) { template in
                            Button {
                                SGHaptics.success()
                                Task { await vm.applySmartTemplate(template) }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(SGColor.primary)
                                    Text(template.title)
                                        .font(SGFont.captionMedium)
                                        .foregroundStyle(SGColor.textPrimary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(SGColor.surfaceCard)
                                .clipShape(Capsule())
                                .overlay {
                                    Capsule().strokeBorder(SGColor.borderSubtle, lineWidth: 1)
                                }
                            }
                        }
                    }
                }

                // Grouped Rules Card (Apple Settings style)
                if sortedRules.isEmpty {
                    SGCard(style: .elevated) {
                        Text("No rules configured yet. Tap a preset above or Add Rule below.")
                            .font(SGFont.callout)
                            .foregroundStyle(SGColor.textSecondary)
                    }
                } else {
                    SGCard(style: .elevated, padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(sortedRules.enumerated()), id: \.element.id) { idx, rule in
                                ruleRow(rule)

                                if idx < sortedRules.count - 1 {
                                    Divider()
                                        .padding(.leading, 62)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: SGSpacing.xs) {
                    SGButton("Add Rule", variant: .primary, systemImage: "plus") {
                        SGHaptics.impact(.light)
                        editingRule = nil
                        isPresentingEditor = true
                    }
                    .accessibilityIdentifier("btn_add_rule")

                    SGButton(
                        (vm.user?.globalRulesPaused == true) ? "Resume All" : "Pause All",
                        variant: .secondary
                    ) {
                        SGHaptics.selection()
                        Task { await vm.toggleGlobalPause() }
                    }
                    .accessibilityIdentifier("btn_pause_all_rules")
                }
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Rules")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $isPresentingEditor) {
            NavigationStack {
                RuleEditorSheet(vm: vm, existingRule: editingRule)
            }
        }
    }

    private func ruleRow(_ rule: AllocationRule) -> some View {
        let isActive = (rule.status == .active) && (vm.user?.globalRulesPaused != true)

        return HStack(spacing: SGSpacing.sm) {
            SGCategoryIcon(category: rule.category, size: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(rule.category.rawValue)
                    .font(SGFont.bodyMedium)
                    .foregroundStyle(SGColor.textPrimary)
                Text(ruleFormulaDescription(rule))
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
            }

            Spacer()

            Button("Edit") {
                editingRule = rule
                isPresentingEditor = true
            }
            .font(SGFont.captionMedium)
            .foregroundStyle(SGColor.primary)

            Toggle(
                "",
                isOn: Binding(
                    get: { isActive },
                    set: { turnOn in
                        SGHaptics.selection()
                        Task {
                            if turnOn {
                                await vm.resumeRule(id: rule.id)
                            } else {
                                await vm.pauseRule(id: rule.id)
                            }
                        }
                    }
                )
            )
            .labelsHidden()
            .tint(SGColor.primary)
        }
        .padding(.horizontal, SGSpacing.md)
        .padding(.vertical, 12)
    }

    private func ruleFormulaDescription(_ rule: AllocationRule) -> String {
        switch rule.ruleType {
        case .percentage:
            return "\(SGFormat.percentage(rule.percentageValue ?? Decimal(0))) per spend"
        case .fixed:
            return "\(SGFormat.inr(rule.fixedAmount ?? Decimal(0))) per spend"
        case .roundUp:
            return "Round up to ₹\(rule.roundUpMultiple?.rawValue ?? 10)"
        }
    }
}

public struct RuleEditorSheet: View {
    @Bindable var vm: AppViewModel
    let existingRule: AllocationRule?

    @Environment(\.dismiss) private var dismiss

    @State private var category: SpendCategory = .foodAndDining
    @State private var ruleType: RuleType = .percentage
    @State private var valueText: String = "5"
    @State private var roundUpMultiple: RoundUpMultiple = .ten
    @State private var simulatedMonthlySpend: Double = 5000
    @State private var showLimits: Bool = false
    @State private var dailyCapText: String = ""
    @State private var monthlyCapText: String = ""
    @State private var errorMessage: String?
    @State private var isSaving: Bool = false
    @State private var didLoadExisting: Bool = false

    public init(vm: AppViewModel, existingRule: AllocationRule?) {
        self.vm = vm
        self.existingRule = existingRule
    }

    private var projectedMonthlyAllocation: Decimal {
        let spend = Decimal(Int(simulatedMonthlySpend))
        switch ruleType {
        case .percentage:
            let pct = ValidationService.parseDecimal(valueText) ?? Decimal(5)
            let raw = AllocationEngine.roundToPaise((spend * pct) / Decimal(100))
            if let cap = ValidationService.parseDecimal(monthlyCapText), cap > 0 {
                return min(raw, cap)
            }
            return raw
        case .fixed:
            let fixed = ValidationService.parseDecimal(valueText) ?? Decimal(10)
            let txCount = max(1, Int(simulatedMonthlySpend / 300.0))
            return AllocationEngine.roundToPaise(fixed * Decimal(txCount))
        case .roundUp:
            let txCount = max(1, Int(simulatedMonthlySpend / 300.0))
            let avgRoundUp = Decimal(roundUpMultiple.rawValue) / Decimal(2)
            return AllocationEngine.roundToPaise(avgRoundUp * Decimal(txCount))
        }
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGCard(style: .elevated) {
                    VStack(alignment: .leading, spacing: SGSpacing.sm) {
                        HStack {
                            Text("Spending Group")
                                .font(SGFont.body)
                                .foregroundStyle(SGColor.textSecondary)
                            Spacer()
                            Picker("Spending Group", selection: $category) {
                                ForEach(SpendCategory.allCases) { item in
                                    Text(item.rawValue).tag(item)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityIdentifier("picker_rule_category")
                        }

                        Divider()

                        Picker("Rule Type", selection: $ruleType) {
                            ForEach(RuleType.allCases) { type in
                                Text(type.rawValue).tag(type)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("picker_rule_type")

                        if ruleType == .roundUp {
                            Picker("Round-Up Multiple", selection: $roundUpMultiple) {
                                ForEach(RoundUpMultiple.allCases) { mult in
                                    Text("₹\(mult.rawValue)").tag(mult)
                                }
                            }
                            .pickerStyle(.segmented)
                        } else {
                            HStack {
                                Text(ruleType == .percentage ? "Percentage (%)" : "Fixed Amount (₹)")
                                    .font(SGFont.body)
                                    .foregroundStyle(SGColor.textSecondary)
                                Spacer()
                                TextField(ruleType == .percentage ? "5" : "10", text: $valueText)
                                    .keyboardType(.numbersAndPunctuation)
                                    .multilineTextAlignment(.trailing)
                                    .font(SGFont.numericTitle)
                                    .frame(width: 100)
                                    .accessibilityIdentifier("field_rule_value")
                            }
                        }
                    }
                }

                // Clean 1-Year Projection Card
                SGCard(style: .cream) {
                    VStack(alignment: .leading, spacing: SGSpacing.xs) {
                        HStack {
                            Text("If you spend \(SGFormat.inr(Decimal(Int(simulatedMonthlySpend))))/mo")
                                .font(SGFont.callout)
                                .foregroundStyle(SGColor.textSecondary)
                            Spacer()
                            Text("~\(SGFormat.inr(projectedMonthlyAllocation * Decimal(12)))/yr")
                                .font(SGFont.bodyMedium)
                                .foregroundStyle(SGColor.primary)
                        }

                        Slider(value: $simulatedMonthlySpend, in: 1000...25000, step: 1000)
                            .tint(SGColor.primary)
                    }
                }

                SGCard(style: .elevated) {
                    DisclosureGroup("Optional Caps", isExpanded: $showLimits) {
                        VStack(spacing: SGSpacing.sm) {
                            HStack {
                                Text("Daily Cap (₹)")
                                    .font(SGFont.callout)
                                    .foregroundStyle(SGColor.textSecondary)
                                Spacer()
                                TextField("None", text: $dailyCapText)
                                    .keyboardType(.numbersAndPunctuation)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 100)
                            }
                            Divider()
                            HStack {
                                Text("Monthly Cap (₹)")
                                    .font(SGFont.callout)
                                    .foregroundStyle(SGColor.textSecondary)
                                Spacer()
                                TextField("None", text: $monthlyCapText)
                                    .keyboardType(.numbersAndPunctuation)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 100)
                            }
                        }
                        .padding(.top, SGSpacing.xs)
                    }
                    .font(SGFont.body)
                    .foregroundStyle(SGColor.textPrimary)
                }

                if existingRule != nil {
                    Button("Delete Rule", role: .destructive) {
                        if let id = existingRule?.id {
                            Task {
                                await vm.deleteRule(id: id)
                                dismiss()
                            }
                        }
                    }
                    .font(SGFont.callout)
                    .frame(maxWidth: .infinity)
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
            HStack(spacing: SGSpacing.xs) {
                SGButton("Save Draft", variant: .secondary, isLoading: isSaving) {
                    save(status: .draft)
                }
                .accessibilityIdentifier("btn_save_draft")

                SGButton("Activate Rule", variant: .primary, isLoading: isSaving) {
                    save(status: .active)
                }
                .accessibilityIdentifier("btn_activate_rule")
            }
            .padding(.horizontal, SGSpacing.md)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle(existingRule == nil ? "New Rule" : "Edit Rule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .onAppear {
            loadIfNeeded()
        }
    }

    private func loadIfNeeded() {
        guard !didLoadExisting, let rule = existingRule else { return }
        didLoadExisting = true
        category = rule.category
        ruleType = rule.ruleType
        switch rule.ruleType {
        case .percentage:
            valueText = NSDecimalNumber(decimal: rule.percentageValue ?? Decimal(5)).stringValue
        case .fixed:
            valueText = NSDecimalNumber(decimal: rule.fixedAmount ?? Decimal(10)).stringValue
        case .roundUp:
            roundUpMultiple = rule.roundUpMultiple ?? .ten
        }
        if let dc = rule.dailyCap {
            dailyCapText = NSDecimalNumber(decimal: dc).stringValue
            showLimits = true
        }
        if let mc = rule.monthlyCap {
            monthlyCapText = NSDecimalNumber(decimal: mc).stringValue
            showLimits = true
        }
    }

    private func save(status: RuleStatus) {
        errorMessage = nil
        guard let userId = vm.user?.id else {
            errorMessage = "Please sign in first."
            return
        }

        let dailyCap = dailyCapText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil : ValidationService.parseDecimal(dailyCapText)
        let monthlyCap = monthlyCapText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil : ValidationService.parseDecimal(monthlyCapText)

        var pctVal: Decimal?
        var fixedVal: Decimal?
        var roundMult: RoundUpMultiple?

        switch ruleType {
        case .percentage:
            guard let parsed = ValidationService.parseDecimal(valueText) else {
                errorMessage = "Enter a valid percentage."
                return
            }
            pctVal = parsed
        case .fixed:
            guard let parsed = ValidationService.parseDecimal(valueText) else {
                errorMessage = "Enter a valid ₹ amount."
                return
            }
            fixedVal = parsed
        case .roundUp:
            roundMult = roundUpMultiple
        }

        let candidate = AllocationRule(
            id: existingRule?.id ?? UUID(),
            userId: userId,
            name: existingRule?.name ?? "\(category.rawValue) Rule",
            category: category,
            ruleType: ruleType,
            percentageValue: pctVal,
            fixedAmount: fixedVal,
            roundUpMultiple: roundMult,
            dailyCap: dailyCap,
            monthlyCap: monthlyCap,
            excludedCategories: existingRule?.excludedCategories ?? [],
            status: status,
            version: existingRule?.version ?? 1,
            createdAt: existingRule?.createdAt ?? Date(),
            updatedAt: Date()
        )

        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try ValidationService.validateRule(candidate)
                try await vm.saveRule(candidate)
                SGHaptics.success()
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
