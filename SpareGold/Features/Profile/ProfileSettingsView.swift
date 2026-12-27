import SwiftUI

public struct ProfileSettingsView: View {
    @Bindable var vm: AppViewModel

    @State private var isShowingDeleteAccountAlert: Bool = false

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                if let user = vm.user {
                    profileCard(user)
                }

                automationGroup
                privacyGroup
                simulationGroup
                legalAndAccountGroup
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
        .alert("Delete Account?", isPresented: $isShowingDeleteAccountAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Account", role: .destructive) {
                Task { await vm.deleteAccount() }
            }
        } message: {
            Text("This removes your SpareGold profile, rules, simulated transactions, ledger entries, mock orders, and Keychain credentials from this device.")
        }
    }

    // MARK: - Apple-Settings Style Profile Card

    private func profileCard(_ user: User) -> some View {
        SGCard(style: .elevated, padding: SGSpacing.md) {
            HStack(spacing: SGSpacing.sm) {
                ZStack {
                    Circle()
                        .fill(SGColor.primary)
                        .frame(width: 52, height: 52)
                    Text(String(user.fullName.prefix(1)).uppercased())
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(SGColor.primaryBackground)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(user.fullName)
                        .font(SGFont.sectionTitle)
                        .foregroundStyle(SGColor.textPrimary)
                    Text(user.email)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
            }
        }
    }

    // MARK: - Investing & Rules

    private var automationGroup: some View {
        let isPaused = vm.user?.globalRulesPaused == true

        return SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                NavigationLink {
                    RuleStudioView(vm: vm)
                } label: {
                    navRow(title: "Allocation Rules", systemImage: "slider.horizontal.3")
                }

                Divider().padding(.leading, 48)

                NavigationLink {
                    FinancialPreferencesSetupView(vm: vm, isOnboarding: false)
                } label: {
                    navRow(title: "Financial Limits", systemImage: "indianrupeesign.circle")
                }

                Divider().padding(.leading, 48)

                NavigationLink {
                    NotificationPreferencesView(vm: vm)
                } label: {
                    navRow(title: "Notifications", systemImage: "bell")
                }

                Divider().padding(.leading, 48)

                Button {
                    SGHaptics.selection()
                    Task { await vm.toggleGlobalPause() }
                } label: {
                    HStack(spacing: SGSpacing.sm) {
                        Image(systemName: isPaused ? "play.circle" : "pause.circle")
                            .font(.system(size: 18))
                            .foregroundStyle(SGColor.primary)
                            .frame(width: 24)
                        Text(isPaused ? "Resume All Rules" : "Pause All Rules")
                            .font(SGFont.body)
                            .foregroundStyle(SGColor.primary)
                        Spacer()
                    }
                    .padding(.horizontal, SGSpacing.md)
                    .padding(.vertical, 13)
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("btn_profile_pause_all")
            }
        }
    }

    // MARK: - Privacy & Security

    private var privacyGroup: some View {
        SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: SGSpacing.sm) {
                    Image(systemName: "eye.slash")
                        .font(.system(size: 17))
                        .foregroundStyle(SGColor.primary)
                        .frame(width: 24)
                    Text("Hide Balances")
                        .font(SGFont.body)
                        .foregroundStyle(SGColor.textPrimary)
                    Spacer()
                    Toggle("Hide Balances", isOn: $vm.isPrivacyModeEnabled)
                        .labelsHidden()
                        .tint(SGColor.primary)
                }
                .padding(.horizontal, SGSpacing.md)
                .padding(.vertical, 10)

                Divider().padding(.leading, 48)

                HStack(spacing: SGSpacing.sm) {
                    Image(systemName: "faceid")
                        .font(.system(size: 17))
                        .foregroundStyle(SGColor.primary)
                        .frame(width: 24)
                    Text("Face ID Lock")
                        .font(SGFont.body)
                        .foregroundStyle(SGColor.textPrimary)
                    Spacer()
                    Toggle(
                        "Face ID Lock",
                        isOn: Binding(
                            get: { vm.isBiometricLockEnabled },
                            set: { enabled in
                                SGHaptics.selection()
                                Task { await vm.setBiometricLockEnabled(enabled) }
                            }
                        )
                    )
                    .labelsHidden()
                    .tint(SGColor.primary)
                }
                .padding(.horizontal, SGSpacing.md)
                .padding(.vertical, 10)

                if vm.isBiometricLockEnabled {
                    Divider().padding(.leading, 48)

                    Button {
                        SGHaptics.impact(.medium)
                        vm.lockAppNow()
                    } label: {
                        HStack(spacing: SGSpacing.sm) {
                            Image(systemName: "lock")
                                .font(.system(size: 17))
                                .foregroundStyle(SGColor.primary)
                                .frame(width: 24)
                            Text("Lock Now")
                                .font(SGFont.body)
                                .foregroundStyle(SGColor.primary)
                            Spacer()
                        }
                        .padding(.horizontal, SGSpacing.md)
                        .padding(.vertical, 13)
                    }
                }
            }
        }
    }

    // MARK: - Simulation Controls

    private var simulationGroup: some View {
        let isConnected = vm.user?.dataSourceConnected == true

        return SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: SGSpacing.sm) {
                    Image(systemName: "wifi.slash")
                        .font(.system(size: 17))
                        .foregroundStyle(SGColor.textSecondary)
                        .frame(width: 24)
                    Text("Simulate Market Offline")
                        .font(SGFont.body)
                        .foregroundStyle(SGColor.textPrimary)
                    Spacer()
                    Toggle(
                        "Market Data Unavailable",
                        isOn: Binding(
                            get: { vm.isMarketDataUnavailable },
                            set: { unavailable in
                                Task { await vm.setMarketDataUnavailable(unavailable) }
                            }
                        )
                    )
                    .labelsHidden()
                    .tint(SGColor.primary)
                    .accessibilityIdentifier("toggle_market_data_unavailable")
                }
                .padding(.horizontal, SGSpacing.md)
                .padding(.vertical, 10)

                Divider().padding(.leading, 48)

                Button {
                    SGHaptics.success()
                    Task { await vm.loadDemoPortfolio() }
                } label: {
                    actionRow(title: "Reload Demo Portfolio", systemImage: "sparkles", tint: SGColor.primary)
                }

                Divider().padding(.leading, 48)

                Button {
                    Task { await vm.toggleDataSourceConnection() }
                } label: {
                    actionRow(
                        title: isConnected ? "Disconnect Data Source" : "Reconnect Data Source",
                        systemImage: "link",
                        tint: SGColor.textPrimary
                    )
                }
                .accessibilityIdentifier("btn_disconnect_data_source")

                Divider().padding(.leading, 48)

                Button {
                    Task { await vm.deleteSimulatedData() }
                } label: {
                    actionRow(title: "Reset Simulated Data", systemImage: "arrow.counterclockwise", tint: SGColor.textPrimary)
                }
                .accessibilityIdentifier("btn_delete_simulated_data")
            }
        }
    }

    // MARK: - Legal & Account

    private var legalAndAccountGroup: some View {
        SGCard(style: .elevated, padding: 0) {
            VStack(spacing: 0) {
                NavigationLink {
                    DisclosuresDetailView()
                } label: {
                    navRow(title: "Compliance Disclosures", systemImage: "info.circle")
                }

                Divider().padding(.leading, 48)

                NavigationLink {
                    LegalInfoView(
                        title: "Terms & Privacy",
                        bodyText: "SpareGold MVP operates exclusively in simulation mode. Calculated allocations are not cash held by SpareGold and are not owned gold. Login secrets are stored locally in iOS Keychain; no bank or brokerage secrets are collected."
                    )
                } label: {
                    navRow(title: "Terms & Privacy", systemImage: "doc.text")
                }

                Divider().padding(.leading, 48)

                Button {
                    Task { await vm.logout() }
                } label: {
                    actionRow(title: "Log Out", systemImage: "rectangle.portrait.and.arrow.right", tint: SGColor.textPrimary)
                }
                .accessibilityIdentifier("btn_logout")

                Divider().padding(.leading, 48)

                Button {
                    isShowingDeleteAccountAlert = true
                } label: {
                    actionRow(title: "Delete Account", systemImage: "trash", tint: SGColor.error)
                }
                .accessibilityIdentifier("btn_delete_account")
            }
        }
    }

    private func navRow(title: String, systemImage: String) -> some View {
        HStack(spacing: SGSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 17))
                .foregroundStyle(SGColor.primary)
                .frame(width: 24)
            Text(title)
                .font(SGFont.body)
                .foregroundStyle(SGColor.textPrimary)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(SGColor.textTertiary)
        }
        .padding(.horizontal, SGSpacing.md)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private func actionRow(title: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: SGSpacing.sm) {
            Image(systemName: systemImage)
                .font(.system(size: 17))
                .foregroundStyle(tint)
                .frame(width: 24)
            Text(title)
                .font(SGFont.body)
                .foregroundStyle(tint)
            Spacer()
        }
        .padding(.horizontal, SGSpacing.md)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }
}

public struct DisclosuresDetailView: View {
    public init() {}

    public var body: some View {
        ScrollView {
            SGAllDisclosuresCard()
                .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Disclosures")
        .navigationBarTitleDisplayMode(.inline)
    }
}

public struct LegalInfoView: View {
    let title: String
    let bodyText: String

    public var body: some View {
        ScrollView {
            SGCard(style: .elevated) {
                Text(bodyText)
                    .font(SGFont.body)
                    .foregroundStyle(SGColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
