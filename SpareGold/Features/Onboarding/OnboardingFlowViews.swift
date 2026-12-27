import SwiftUI

private enum OnboardingRoute: Hashable {
    case register
    case login
}

public struct OnboardingCoordinatorView: View {
    @Bindable var vm: AppViewModel
    @State private var path: [OnboardingRoute] = []

    public init(vm: AppViewModel) {
        self.vm = vm
    }

    public var body: some View {
        ZStack {
            Group {
                if let user = vm.user, vm.isAuthenticated {
                    if !user.isOTPVerified {
                        NavigationStack {
                            OTPVerificationView(vm: vm)
                        }
                    } else if !user.riskAcknowledged {
                        NavigationStack {
                            InvestmentIntroView(vm: vm)
                        }
                    } else if vm.needsInitialPreferencesSetup {
                        NavigationStack {
                            FinancialPreferencesSetupView(vm: vm, isOnboarding: true)
                        }
                    } else {
                        MainTabView(vm: vm)
                    }
                } else {
                    NavigationStack(path: $path) {
                        WelcomeView(
                            onGetStarted: {
                                path = [.register]
                            },
                            onExploreDemo: {
                                Task {
                                    SGHaptics.success()
                                    await vm.loadDemoPortfolio()
                                }
                            },
                            onAlreadyHaveAccount: {
                                path = [.login]
                            }
                        )
                        .navigationDestination(for: OnboardingRoute.self) { route in
                            switch route {
                            case .register:
                                RegistrationView(vm: vm)
                            case .login:
                                LoginView(vm: vm)
                            }
                        }
                    }
                }
            }

            if vm.isAuthenticated && vm.isAppLocked {
                BiometricLockOverlayView(vm: vm)
                    .transition(.opacity)
            }
        }
        .background(SGColor.primaryBackground)
        .onChange(of: vm.isAuthenticated) { _, isAuth in
            if !isAuth {
                path = []
            }
        }
    }
}

private struct BiometricLockOverlayView: View {
    @Bindable var vm: AppViewModel

    var body: some View {
        VStack(spacing: SGSpacing.lg) {
            Spacer()
            SGGoldVaultEmblem(size: 88)
            Text("SpareGold Locked")
                .font(SGFont.displayTitle)
                .foregroundStyle(SGColor.textPrimary)
            Text("Authenticate with Face ID or device passcode to view your portfolio.")
                .font(SGFont.callout)
                .foregroundStyle(SGColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, SGSpacing.xl)
            Spacer()
            SGButton("Unlock SpareGold", variant: .primary, systemImage: "faceid") {
                Task { await vm.unlockApp() }
            }
            .padding(.horizontal, SGSpacing.lg)
            .padding(.bottom, SGSpacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .background(SGColor.primaryBackground.opacity(0.92))
    }
}

private struct SGOnboardingStepBar: View {
    let currentStep: Int
    let totalSteps: Int = 4

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...totalSteps, id: \.self) { step in
                Capsule()
                    .fill(step <= currentStep ? SGColor.primary : SGColor.secondaryBackground)
                    .frame(height: 4)
            }
        }
    }
}

// MARK: - Welcome Screen

public struct WelcomeView: View {
    let onGetStarted: () -> Void
    let onExploreDemo: () -> Void
    let onAlreadyHaveAccount: () -> Void

    @State private var appeared: Bool = false

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: SGSpacing.xl) {
                VStack(spacing: SGSpacing.sm) {
                    SGGoldVaultEmblem(size: 82)
                        .scaleEffect(appeared ? 1.0 : 0.9)

                    Text("SpareGold")
                        .font(.system(size: 34, weight: .bold, design: .default))
                        .foregroundStyle(SGColor.primary)

                    Text("Small habits. Smarter gold investing.")
                        .font(SGFont.bodyMedium)
                        .foregroundStyle(SGColor.accent)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, SGSpacing.lg)

                VStack(alignment: .leading, spacing: SGSpacing.xs) {
                    Text("Your everyday spending can build a smarter investing habit.")
                        .font(SGFont.displayTitle)
                        .foregroundStyle(SGColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Text("Turn small spending allocations into a structured gold-investing journey in simulation mode.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, SGSpacing.xs)

                SGCard(style: .elevated, padding: SGSpacing.md) {
                    VStack(alignment: .leading, spacing: SGSpacing.md) {
                        welcomeFeatureRow(
                            icon: "sparkles",
                            tint: SGColor.accent,
                            title: "Effortless Micro-Rules",
                            subtitle: "Round up rides or set a % on dining & shopping."
                        )
                        Divider()
                        welcomeFeatureRow(
                            icon: "tray.full.fill",
                            tint: SGColor.primary,
                            title: "Clear 3-Bucket Ledger",
                            subtitle: "Pending Gold stays distinct from funding & holdings."
                        )
                        Divider()
                        welcomeFeatureRow(
                            icon: "chart.line.uptrend.xyaxis",
                            tint: SGColor.success,
                            title: "Gold BeES ETF Simulation",
                            subtitle: "Simulate whole-unit GOLDBEES orders with zero lock-in."
                        )
                    }
                }

                SGCompactDisclosureFooter("Simulation mode only • Simulated transactions are not actual UPI transactions.")
            }
            .padding(.horizontal, SGSpacing.lg)
            .padding(.bottom, SGSpacing.md)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: SGSpacing.xs) {
                SGButton("Get Started", variant: .primary, systemImage: "arrow.right") {
                    SGHaptics.impact(.medium)
                    onGetStarted()
                }
                .accessibilityIdentifier("btn_get_started")

                HStack(spacing: SGSpacing.xs) {
                    SGButton("Instant Demo", variant: .accent, systemImage: "bolt.fill") {
                        onExploreDemo()
                    }
                    .accessibilityIdentifier("btn_explore_demo")

                    SGButton("Sign In", variant: .secondary) {
                        SGHaptics.impact(.light)
                        onAlreadyHaveAccount()
                    }
                    .accessibilityIdentifier("btn_already_have_account")
                }
            }
            .padding(.horizontal, SGSpacing.lg)
            .padding(.top, SGSpacing.xs)
            .padding(.bottom, SGSpacing.sm)
            .background(SGColor.primaryBackground.opacity(0.96))
        }
        .navigationBarHidden(true)
        .onAppear {
            withAnimation(SGAnimation.gentleSpring) {
                appeared = true
            }
        }
    }

    private func welcomeFeatureRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: SGSpacing.sm) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SGFont.cardTitle)
                    .foregroundStyle(SGColor.textPrimary)
                Text(subtitle)
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
            }
        }
    }
}

// MARK: - Step 1: Registration

public struct RegistrationView: View {
    @Bindable var vm: AppViewModel

    @State private var fullName: String = ""
    @State private var email: String = ""
    @State private var mobileNumber: String = ""
    @State private var password: String = ""
    @State private var isPasswordVisible: Bool = false
    @State private var acceptedTerms: Bool = false
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGOnboardingStepBar(currentStep: 1)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Create your account")
                        .font(SGFont.displayTitle)
                        .foregroundStyle(SGColor.textPrimary)
                    Text("Protected locally in iOS Keychain.")
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.textSecondary)
                }

                SGCard(style: .elevated, padding: SGSpacing.sm) {
                    VStack(spacing: 0) {
                        iconFieldRow(icon: "person.fill") {
                            TextField("Full Name", text: $fullName)
                                .textInputAutocapitalization(.words)
                                .accessibilityIdentifier("field_full_name")
                        }
                        Divider().padding(.leading, 36)

                        iconFieldRow(icon: "envelope.fill") {
                            TextField("Email Address", text: $email)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("field_email")
                        }
                        Divider().padding(.leading, 36)

                        iconFieldRow(icon: "phone.fill") {
                            TextField("10-digit Mobile Number", text: $mobileNumber)
                                .keyboardType(.numbersAndPunctuation)
                                .accessibilityIdentifier("field_mobile")
                        }
                        Divider().padding(.leading, 36)

                        iconFieldRow(icon: "lock.fill") {
                            HStack {
                                Group {
                                    if isPasswordVisible {
                                        TextField("Password (8+ chars, A-z, 0-9)", text: $password)
                                            .textInputAutocapitalization(.never)
                                            .autocorrectionDisabled()
                                    } else {
                                        SecureField("Password (8+ chars, A-z, 0-9)", text: $password)
                                            .textInputAutocapitalization(.never)
                                            .autocorrectionDisabled()
                                    }
                                }
                                .accessibilityIdentifier("field_password")

                                Button(isPasswordVisible ? "Hide" : "Show") {
                                    isPasswordVisible.toggle()
                                }
                                .font(SGFont.captionMedium)
                                .foregroundStyle(SGColor.primary)
                                .accessibilityIdentifier("btn_toggle_password")
                            }
                        }
                    }
                }

                SGCard(style: .cream, padding: SGSpacing.sm) {
                    HStack(spacing: SGSpacing.sm) {
                        Button {
                            acceptedTerms.toggle()
                        } label: {
                            Text("Accept Terms & Privacy Policy")
                                .font(SGFont.callout)
                                .foregroundStyle(SGColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        Toggle("Accept Terms & Privacy Policy", isOn: $acceptedTerms)
                            .labelsHidden()
                            .tint(SGColor.primary)
                            .accessibilityIdentifier("toggle_terms")
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                        .padding(SGSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(SGColor.errorBackground)
                        .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                }

                SGButton("Create Account", variant: .primary, isLoading: isSubmitting) {
                    submitRegistration()
                }
                .accessibilityIdentifier("btn_create_account")
                .padding(.top, SGSpacing.xs)
            }
            .padding(SGSpacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .navigationTitle("Step 1 of 4")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func iconFieldRow<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: SGSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(SGColor.primary)
                .frame(width: 24)
            content()
                .font(SGFont.body)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, SGSpacing.xs)
    }

    private func submitRegistration() {
        errorMessage = nil
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await vm.register(
                    fullName: fullName,
                    email: email,
                    mobileNumber: mobileNumber,
                    password: password,
                    acceptedTerms: acceptedTerms
                )
                SGHaptics.success()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Sign In

public struct LoginView: View {
    @Bindable var vm: AppViewModel

    @State private var emailOrMobile: String = ""
    @State private var password: String = ""
    @State private var isPasswordVisible: Bool = false
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                Text("Welcome back")
                    .font(SGFont.displayTitle)
                    .foregroundStyle(SGColor.textPrimary)

                Text("Sign in with your registered email or mobile number.")
                    .font(SGFont.callout)
                    .foregroundStyle(SGColor.textSecondary)

                SGCard(style: .elevated, padding: SGSpacing.sm) {
                    VStack(spacing: 0) {
                        HStack(spacing: SGSpacing.sm) {
                            Image(systemName: "person.crop.circle")
                                .foregroundStyle(SGColor.primary)
                                .frame(width: 24)
                            TextField("Email or Mobile Number", text: $emailOrMobile)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .accessibilityIdentifier("field_email")
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, SGSpacing.xs)

                        Divider().padding(.leading, 36)

                        HStack(spacing: SGSpacing.sm) {
                            Image(systemName: "lock.fill")
                                .foregroundStyle(SGColor.primary)
                                .frame(width: 24)
                            Group {
                                if isPasswordVisible {
                                    TextField("Password", text: $password)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                } else {
                                    SecureField("Password", text: $password)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                }
                            }
                            .accessibilityIdentifier("field_password")

                            Button(isPasswordVisible ? "Hide" : "Show") {
                                isPasswordVisible.toggle()
                            }
                            .font(SGFont.captionMedium)
                            .foregroundStyle(SGColor.primary)
                            .accessibilityIdentifier("btn_toggle_password")
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, SGSpacing.xs)
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                        .padding(SGSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(SGColor.errorBackground)
                        .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                }
            }
            .padding(SGSpacing.lg)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SGButton("Sign In", variant: .primary, isLoading: isSubmitting) {
                submitLogin()
            }
            .accessibilityIdentifier("btn_login_submit")
            .padding(.horizontal, SGSpacing.lg)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle("Sign In")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submitLogin() {
        errorMessage = nil
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await vm.login(emailOrMobile: emailOrMobile, password: password)
                SGHaptics.success()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Step 2: 6-Box Visual OTP

public struct OTPVerificationView: View {
    @Bindable var vm: AppViewModel

    @State private var otpCode: String = ""
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGOnboardingStepBar(currentStep: 2)

                Text("Verify your number")
                    .font(SGFont.displayTitle)
                    .foregroundStyle(SGColor.textPrimary)

                Text("Enter the 6-digit simulated OTP code below.")
                    .font(SGFont.callout)
                    .foregroundStyle(SGColor.textSecondary)

                // Visual 6-box OTP display
                HStack(spacing: SGSpacing.xs) {
                    ForEach(0..<6, id: \.self) { index in
                        let char = digitAt(index)
                        ZStack {
                            RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous)
                                .fill(SGColor.surfaceCard)
                                .overlay {
                                    RoundedRectangle(cornerRadius: SGRadius.md, style: .continuous)
                                        .strokeBorder(
                                            !char.isEmpty ? SGColor.primary : SGColor.borderSubtle,
                                            lineWidth: !char.isEmpty ? 1.5 : 1
                                        )
                                }
                            Text(char)
                                .font(SGFont.numericTitle)
                                .foregroundStyle(SGColor.textPrimary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                    }
                }

                HStack {
                    Button {
                        SGHaptics.selection()
                        otpCode = "123456"
                    } label: {
                        Label("Auto-Fill Demo OTP (123456)", systemImage: "sparkles")
                            .font(SGFont.captionMedium)
                            .foregroundStyle(SGColor.primary)
                            .padding(.horizontal, SGSpacing.sm)
                            .padding(.vertical, 7)
                            .background(SGColor.accentSoft)
                            .clipShape(Capsule())
                    }
                    Spacer()
                }

                TextField("6-Digit OTP Code", text: $otpCode)
                    .keyboardType(.numbersAndPunctuation)
                    .padding(SGSpacing.sm)
                    .background(SGColor.surfaceCard)
                    .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                    .overlay {
                        RoundedRectangle(cornerRadius: SGRadius.sm)
                            .strokeBorder(SGColor.borderSubtle, lineWidth: 1)
                    }
                    .accessibilityIdentifier("field_otp")

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                        .padding(SGSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(SGColor.errorBackground)
                        .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                }
            }
            .padding(SGSpacing.lg)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SGButton("Verify OTP", variant: .primary, isLoading: isSubmitting) {
                verify()
            }
            .accessibilityIdentifier("btn_verify_otp")
            .padding(.horizontal, SGSpacing.lg)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle("Step 2 of 4")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func digitAt(_ index: Int) -> String {
        let trimmed = otpCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard index < trimmed.count else { return "" }
        let strIdx = trimmed.index(trimmed.startIndex, offsetBy: index)
        return String(trimmed[strIdx])
    }

    private func verify() {
        errorMessage = nil
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await vm.verifyOTP(code: otpCode)
                SGHaptics.success()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Step 3: Clean Investment Summary & Risk Ack

public struct InvestmentIntroView: View {
    @Bindable var vm: AppViewModel

    @State private var isRiskAcknowledged: Bool = false
    @State private var showFullDisclosures: Bool = false
    @State private var errorMessage: String?
    @State private var isSubmitting: Bool = false

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                SGOnboardingStepBar(currentStep: 3)

                Text("Understand Gold BeES")
                    .font(SGFont.displayTitle)
                    .foregroundStyle(SGColor.textPrimary)

                Text("SpareGold simulates micro-investing into Nippon India ETF Gold BeES (GOLDBEES) with full transparency.")
                    .font(SGFont.callout)
                    .foregroundStyle(SGColor.textSecondary)

                SGCard(style: .elevated) {
                    VStack(alignment: .leading, spacing: SGSpacing.md) {
                        summaryBullet(
                            icon: "shield.lefthalf.filled",
                            title: "Pending Gold Is Not Owned Gold",
                            detail: "Calculated allocations are not owned gold and are not cash held by SpareGold."
                        )
                        Divider()
                        summaryBullet(
                            icon: "chart.xyaxis.line",
                            title: "Market Risk Applies",
                            detail: "GOLDBEES tracks domestic gold prices; ETF returns are not guaranteed."
                        )
                        Divider()
                        summaryBullet(
                            icon: "checkmark.seal.fill",
                            title: "Simulation-First Control",
                            detail: "SpareGold does not execute a real investment order in this MVP."
                        )
                    }
                }

                DisclosureGroup("Read Full Regulatory Disclosures", isExpanded: $showFullDisclosures) {
                    VStack(spacing: SGSpacing.xs) {
                        SGDisclosureBanner(kind: .marketRiskNoGuarantee, compact: true)
                        SGDisclosureBanner(kind: .allocationsNotOwnedGold, compact: true)
                        SGDisclosureBanner(kind: .noRealInvestmentOrders, compact: true)
                    }
                    .padding(.top, SGSpacing.xs)
                }
                .font(SGFont.captionMedium)
                .foregroundStyle(SGColor.primary)
                .padding(.horizontal, SGSpacing.xs)

                SGCard(style: .cream, padding: SGSpacing.sm) {
                    HStack(spacing: SGSpacing.sm) {
                        Button {
                            isRiskAcknowledged.toggle()
                        } label: {
                            Text("I acknowledge market risks, that returns are not guaranteed, and that allocations are not owned gold.")
                                .font(SGFont.callout)
                                .foregroundStyle(SGColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)

                        Toggle("Acknowledge Risk", isOn: $isRiskAcknowledged)
                            .labelsHidden()
                            .tint(SGColor.primary)
                            .accessibilityIdentifier("toggle_risk_ack")
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                }
            }
            .padding(SGSpacing.lg)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SGButton(
                "Continue",
                variant: .primary,
                isLoading: isSubmitting,
                isDisabled: !isRiskAcknowledged
            ) {
                acknowledge()
            }
            .accessibilityIdentifier("btn_continue_intro")
            .padding(.horizontal, SGSpacing.lg)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle("Step 3 of 4")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func summaryBullet(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: SGSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(SGColor.primary)
                .frame(width: 26)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(SGFont.cardTitle)
                    .foregroundStyle(SGColor.textPrimary)
                Text(detail)
                    .font(SGFont.caption)
                    .foregroundStyle(SGColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func acknowledge() {
        errorMessage = nil
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await vm.acknowledgeRisk()
                SGHaptics.selection()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Step 4: Interactive Sliders & Guardrails

public struct FinancialPreferencesSetupView: View {
    @Bindable var vm: AppViewModel
    let isOnboarding: Bool
    var onSaved: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss

    @State private var monthlyBudgetText: String = "5000"
    @State private var cashBufferText: String = "2000"
    @State private var dailyLimitText: String = "500"
    @State private var frequency: AllocationFrequency = .perTransaction
    @State private var investmentGoal: String = "Long-Term Gold Reserve"
    @State private var errorMessage: String?
    @State private var isSaving: Bool = false
    @State private var didLoadInitial: Bool = false

    private let goalPresets = ["Long-Term Gold Reserve", "Festive Gold", "Emergency Buffer"]

    public init(vm: AppViewModel, isOnboarding: Bool, onSaved: (() -> Void)? = nil) {
        self.vm = vm
        self.isOnboarding = isOnboarding
        self.onSaved = onSaved
    }

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: SGSpacing.md) {
                if isOnboarding {
                    SGOnboardingStepBar(currentStep: 4)
                }

                Text(isOnboarding ? "Set your guardrails" : "Financial Settings")
                    .font(SGFont.displayTitle)
                    .foregroundStyle(SGColor.textPrimary)

                Text("SpareGold never exceeds these caps. Adjust with the sliders or type exact amounts.")
                    .font(SGFont.callout)
                    .foregroundStyle(SGColor.textSecondary)

                SGCard(style: .elevated) {
                    VStack(alignment: .leading, spacing: SGSpacing.md) {
                        sliderFieldControl(
                            title: "Monthly Investment Budget",
                            text: $monthlyBudgetText,
                            range: 500...25000,
                            step: 500,
                            presets: [2000, 5000, 10000],
                            fieldID: "field_monthly_budget"
                        )

                        Divider()

                        sliderFieldControl(
                            title: "Minimum Cash Buffer",
                            text: $cashBufferText,
                            range: 0...25000,
                            step: 500,
                            presets: [1000, 2000, 5000],
                            fieldID: "field_cash_buffer"
                        )

                        Divider()

                        sliderFieldControl(
                            title: "Daily Allocation Limit",
                            text: $dailyLimitText,
                            range: 50...2500,
                            step: 50,
                            presets: [100, 250, 500],
                            fieldID: "field_daily_limit"
                        )
                    }
                }

                SGCard(style: .cream) {
                    VStack(alignment: .leading, spacing: SGSpacing.sm) {
                        Text("Allocation Frequency")
                            .font(SGFont.captionMedium)
                            .foregroundStyle(SGColor.textSecondary)
                        Picker("Preferred Allocation Frequency", selection: $frequency) {
                            ForEach(AllocationFrequency.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)

                        Text("Investment Goal")
                            .font(SGFont.captionMedium)
                            .foregroundStyle(SGColor.textSecondary)
                            .padding(.top, 4)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: SGSpacing.xs) {
                                ForEach(goalPresets, id: \.self) { preset in
                                    Button(preset) {
                                        SGHaptics.selection()
                                        investmentGoal = preset
                                    }
                                    .font(SGFont.captionMedium)
                                    .foregroundStyle(investmentGoal == preset ? SGColor.primaryBackground : SGColor.textPrimary)
                                    .padding(.horizontal, SGSpacing.sm)
                                    .padding(.vertical, 6)
                                    .background(investmentGoal == preset ? SGColor.primary : SGColor.surfaceCard)
                                    .clipShape(Capsule())
                                }
                            }
                        }

                        TextField("Investment Goal", text: $investmentGoal)
                            .padding(SGSpacing.sm)
                            .background(SGColor.surfaceCard)
                            .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(SGFont.callout)
                        .foregroundStyle(SGColor.error)
                        .padding(SGSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(SGColor.errorBackground)
                        .clipShape(RoundedRectangle(cornerRadius: SGRadius.sm))
                }
            }
            .padding(SGSpacing.lg)
        }
        .background(SGColor.primaryBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            SGButton(
                isOnboarding ? "Finish Setup" : "Save Settings",
                variant: .primary,
                isLoading: isSaving
            ) {
                save()
            }
            .accessibilityIdentifier("btn_save_preferences")
            .padding(.horizontal, SGSpacing.lg)
            .padding(.vertical, SGSpacing.sm)
            .background(SGColor.primaryBackground)
        }
        .navigationTitle(isOnboarding ? "Step 4 of 4" : "Financial Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !didLoadInitial, let prefs = vm.user?.preferences {
                didLoadInitial = true
                monthlyBudgetText = NSDecimalNumber(decimal: prefs.monthlyInvestmentBudget).stringValue
                cashBufferText = NSDecimalNumber(decimal: prefs.minimumCashBuffer).stringValue
                dailyLimitText = NSDecimalNumber(decimal: prefs.dailyAllocationLimit).stringValue
                frequency = prefs.preferredAllocationFrequency
                investmentGoal = prefs.investmentGoal
            }
        }
    }

    private func sliderFieldControl(
        title: String,
        text: Binding<String>,
        range: ClosedRange<Double>,
        step: Double,
        presets: [Int],
        fieldID: String
    ) -> some View {
        let numericVal = Double(text.wrappedValue.replacingOccurrences(of: ",", with: "")) ?? range.lowerBound
        let clampedVal = min(range.upperBound, max(range.lowerBound, numericVal))

        return VStack(alignment: .leading, spacing: SGSpacing.xs) {
            HStack {
                Text(title)
                    .font(SGFont.captionMedium)
                    .foregroundStyle(SGColor.textSecondary)
                Spacer()
                HStack(spacing: 2) {
                    Text("₹")
                        .font(SGFont.numericBody)
                        .foregroundStyle(SGColor.textSecondary)
                    TextField(title, text: text)
                        .keyboardType(.numbersAndPunctuation)
                        .font(SGFont.numericBody)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 92)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(SGColor.secondaryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .accessibilityIdentifier(fieldID)
                }
            }

            Slider(
                value: Binding(
                    get: { clampedVal },
                    set: { newVal in
                        SGHaptics.selection()
                        text.wrappedValue = "\(Int(newVal.rounded()))"
                    }
                ),
                in: range,
                step: step
            )
            .tint(SGColor.primary)

            HStack(spacing: SGSpacing.xs) {
                ForEach(presets, id: \.self) { amount in
                    Button("₹\(amount.formatted(.number.locale(Locale(identifier: "en_IN"))))") {
                        SGHaptics.selection()
                        text.wrappedValue = "\(amount)"
                    }
                    .font(SGFont.captionMedium)
                    .foregroundStyle(Int(numericVal) == amount ? SGColor.primaryBackground : SGColor.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Int(numericVal) == amount ? SGColor.primary : SGColor.secondaryBackground)
                    .clipShape(Capsule())
                }
            }
        }
    }

    private func save() {
        errorMessage = nil
        guard let budget = parseDecimal(monthlyBudgetText),
              let buffer = parseDecimal(cashBufferText),
              let daily = parseDecimal(dailyLimitText) else {
            errorMessage = "Enter valid numeric values for monthly budget, cash buffer, and daily limit."
            return
        }

        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await vm.savePreferences(
                    monthlyBudget: budget,
                    minimumCashBuffer: buffer,
                    dailyLimit: daily,
                    frequency: frequency,
                    investmentGoal: investmentGoal,
                    completingOnboarding: isOnboarding
                )
                SGHaptics.success()
                onSaved?()
                if !isOnboarding {
                    dismiss()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func parseDecimal(_ raw: String) -> Decimal? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "₹", with: "")
        guard !cleaned.isEmpty,
              let value = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")),
              value.isFiniteValue else {
            return nil
        }
        return value
    }
}
