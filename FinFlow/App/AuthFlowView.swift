import SwiftData
import SwiftUI
import UIKit

enum FinFlowAuthStart {
    case login
    case register
}

enum AuthStep: Equatable {
    case login
    case register
    case verify
    case completeProfile
    case faceIDOnboarding
}

enum AuthPalette {
    static let background = Color(hex: 0x05070B)
    static let backgroundTop = Color(hex: 0x0B1320)
    static let ink = Color.white
    static let secondary = Color.white.opacity(0.64)
    static let tertiary = Color.white.opacity(0.38)
    static let accent = Color(hex: 0x8FC2FF)
    static let accentStrong = Color(hex: 0x5E9EFF)
    static let cyan = Color(hex: 0x6FE3FF)
    static let error = Color(hex: 0xFF8798)
    static let fieldFill = Color.white.opacity(0.055)
    static let fieldFillFocused = Color.white.opacity(0.085)
    static let fieldStroke = Color.white.opacity(0.10)
    static let actionFill = Color(hex: 0xF6F8FC)
}

private enum AuthSheet: String, Identifiable {
    case terms
    case privacy

    var id: String { rawValue }
}

enum AuthFocusField: Hashable {
    case email
    case password
    case confirmPassword
    case nickname
}

/// Email authentication. Sign-in defaults to password + email code; the code
/// shortcut lives on the second tab. Registration verifies the email code
/// first, then collects nickname + password + confirmation on one page.
struct AuthFlowView: View {
    let start: FinFlowAuthStart
    /// True when the flow is presented as a full-screen cover over the shell,
    /// where the root's shared mark is not visible and this view draws its own.
    let showsInlineBrandMark: Bool
    let onAuthenticated: (_ isNewAccount: Bool, _ nickname: String?) -> Void
    let onGuest: () -> Void

    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(FinFlowBrandHandoff.self) private var brandHandoff
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue
    @AppStorage("finflow.faceIDPromptDismissed") private var faceIDPromptDismissed = false

    @State private var step: AuthStep
    @State private var loginMethod: LoginMethod = .password
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var nickname = ""
    @State private var agreedToTerms = false
    @State private var agreedToPrivacy = false
    @State private var verifyMode: FinFlowAuthEmailMode = .signin
    @State private var isSending = false
    @State private var isSigningIn = false
    @State private var errorKey: String?
    @State private var resendAvailableAt = Date().addingTimeInterval(TimeInterval(FinFlowSessionPolicy.resendCooldown))
    @State private var presentedSheet: AuthSheet?

    @State private var pendingNickname: String?
    @State private var pendingIsNewAccount = false
    /// True when an older, password-less account verified by code and must set
    /// a password on this page before entering the app.
    @State private var settingPasswordForExisting = false
    @State private var isEnablingFaceID = false
    @State private var isCompletingProfile = false
    @State private var profileErrorKey: String?
    @State private var faceIDErrorKey: String?
    @State private var hasAppeared = false
    @FocusState private var focusedField: AuthFocusField?

    enum LoginMethod: String, CaseIterable, Identifiable {
        case password
        case code

        var id: String { rawValue }

        var title: String {
            switch self {
            case .password: "密码登录"
            case .code: "验证码登录"
            }
        }
    }

    init(
        start: FinFlowAuthStart = .login,
        showsInlineBrandMark: Bool = false,
        onAuthenticated: @escaping (_ isNewAccount: Bool, _ nickname: String?) -> Void,
        onGuest: @escaping () -> Void
    ) {
        self.start = start
        self.showsInlineBrandMark = showsInlineBrandMark
        self.onAuthenticated = onAuthenticated
        self.onGuest = onGuest
        let environment = ProcessInfo.processInfo.environment
        let testHarness = environment["FINFLOW_AUTH_BASE_URL"] != nil
        let testEmail = testHarness ? (environment["FINFLOW_TEST_EMAIL"] ?? "") : ""
        let testCode = testHarness ? (environment["FINFLOW_TEST_OTP"] ?? "") : ""
        let testMode: FinFlowAuthEmailMode = (environment["FINFLOW_TEST_MODE"] ?? "signin") == "signup"
            ? .signup
            : .signin
        _email = State(initialValue: testEmail)
        _nickname = State(initialValue: testHarness ? (environment["FINFLOW_TEST_NICKNAME"] ?? "") : "")
        _verifyMode = State(initialValue: testMode)
        if !testEmail.isEmpty, testCode.count == 6 {
            _step = State(initialValue: .verify)
        } else if testHarness, environment["FINFLOW_TEST_START"] == "register" {
            _step = State(initialValue: .register)
        } else {
            _step = State(initialValue: start == .register ? .register : .login)
        }
    }

    private var deviceTestOTP: String {
        guard ProcessInfo.processInfo.environment["FINFLOW_AUTH_BASE_URL"] != nil else { return "" }
        return ProcessInfo.processInfo.environment["FINFLOW_TEST_OTP"] ?? ""
    }

    private var handoffStage: FinFlowBrandStage {
        switch step {
        case .login: return .login
        case .register: return .register
        case .verify: return .verify
        case .completeProfile: return .completeProfile
        case .faceIDOnboarding: return .faceID
        }
    }

    var body: some View {
        ZStack {
            AuthBackdrop()

            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear
                            .frame(
                                width: FinFlowBrandHandoff.size(for: handoffStage),
                                height: FinFlowBrandHandoff.size(for: handoffStage)
                            )
                            .overlay {
                                if showsInlineBrandMark {
                                    FinFlowBreathingMark(
                                        size: FinFlowBrandHandoff.size(for: handoffStage)
                                    )
                                }
                            }
                            .brandMarkAnchor(FinFlowBrandHandoff.size(for: handoffStage))
                            .accessibilityHidden(true)
                            .padding(.bottom, 14)

                        if step == .login || step == .register {
                            Text("FinFlow")
                                .font(.system(size: 38, weight: .semibold))
                                .foregroundStyle(AuthPalette.ink)
                                .tracking(-1.0)
                                .shadow(color: AuthPalette.accent.opacity(0.24), radius: 18)
                                .padding(.bottom, 26)
                                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                                .accessibilityHidden(true)
                        }

                        ZStack(alignment: .top) {
                            stepContent
                        }
                        .frame(maxWidth: 440)
                        .frame(minHeight: 400, alignment: .top)
                        .padding(.horizontal, 24)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: proxy.size.height, alignment: .center)
                    .padding(.top, 24)
                    .padding(.bottom, 20)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
            }

            languageMenu
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, 8)
                .padding(.trailing, 18)
        }
        .sheet(item: $presentedSheet) { sheet in
            switch sheet {
            case .terms:
                FinFlowLegalDocumentView(kind: .termsOfUse)
            case .privacy:
                FinFlowLegalDocumentView(kind: .privacyPolicy)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            brandHandoff.stage = handoffStage
            guard !hasAppeared else { return }
            if reduceMotion {
                hasAppeared = true
            } else {
                withAnimation(.easeOut(duration: 0.55)) {
                    hasAppeared = true
                }
            }
        }
        .onChange(of: step) { _, _ in
            withAnimation(reduceMotion ? nil : .spring(response: 0.62, dampingFraction: 0.82, blendDuration: 0.06)) {
                brandHandoff.stage = handoffStage
            }
        }
    }

    // MARK: Step content

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .login:
            loginStep
                .transition(stepTransition)
        case .register:
            registerStep
                .transition(stepTransition)
        case .verify:
            verifyStep
                .transition(stepTransition)
        case .completeProfile:
            completeProfileStep
                .transition(stepTransition)
        case .faceIDOnboarding:
            faceIDStep
                .transition(stepTransition)
        }
    }

    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: AuthStepAppearance(opacity: 0, scale: 0.965, offsetY: 16),
                identity: AuthStepAppearance(opacity: 1, scale: 1, offsetY: 0)
            ),
            removal: .modifier(
                active: AuthStepAppearance(opacity: 0, scale: 0.985, offsetY: -10),
                identity: AuthStepAppearance(opacity: 1, scale: 1, offsetY: 0)
            )
        )
    }

    // MARK: Login

    private var loginStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("欢迎回来")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(AuthPalette.ink)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("auth.loginTitle")

            methodTabs

            VStack(alignment: .leading, spacing: 14) {
                emailField

                if loginMethod == .password {
                    passwordField(
                        title: "密码",
                        text: $password,
                        identifier: "auth.password",
                        field: .password
                    )
                }

                if let errorKey {
                    authError(errorKey)
                }

                if loginMethod == .password {
                    primaryButton(
                        title: "登录",
                        isWorking: isSigningIn,
                        isEnabled: canSignInWithPassword,
                        identifier: "auth.continue"
                    ) {
                        signInWithPassword()
                    }
                } else {
                    primaryButton(
                        title: "获取验证码",
                        isWorking: isSending,
                        isEnabled: canRequestLogin,
                        identifier: "auth.continue"
                    ) {
                        requestCode(mode: .signin)
                    }
                }
            }

            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Text("还没有账户？")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(AuthPalette.secondary)
                    Button {
                        FinFlowHaptics.selection()
                        switchStep(to: .register)
                    } label: {
                        Text("创建账户")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AuthPalette.accent)
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("auth.goRegister")
                }

                guestLink
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var methodTabs: some View {
        HStack(spacing: 2) {
            ForEach(LoginMethod.allCases) { method in
                let selected = loginMethod == method
                Button {
                    guard loginMethod != method else { return }
                    FinFlowHaptics.selection()
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.86)) {
                        loginMethod = method
                    }
                } label: {
                    Text(method.title)
                        .font(.system(size: 14, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? AuthPalette.ink : AuthPalette.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .contentShape(Capsule())
                        .background {
                            if selected {
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(0.14))
                                    .matchedGeometryEffect(id: "login.method.tab", in: methodNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier(method == .password ? "auth.method.password" : "auth.method.code")
            }
        }
        .padding(4)
        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.055)))
        .overlay {
            Capsule(style: .continuous).strokeBorder(AuthPalette.fieldStroke, lineWidth: 0.8)
        }
    }

    @Namespace private var methodNamespace

    // MARK: Register

    private var registerStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("创建你的账户")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(AuthPalette.ink)
                .frame(maxWidth: .infinity, alignment: .center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("auth.registerTitle")

            VStack(alignment: .leading, spacing: 14) {
                emailField
                agreements

                if let errorKey {
                    authError(errorKey)
                }

                primaryButton(
                    title: "发送验证码",
                    isWorking: isSending,
                    isEnabled: canRequestRegister,
                    identifier: "auth.register"
                ) {
                    requestCode(mode: .signup)
                }
            }

            VStack(spacing: 2) {
                HStack(spacing: 4) {
                    Text("已有账户？")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(AuthPalette.secondary)
                    Button {
                        FinFlowHaptics.selection()
                        switchStep(to: .login)
                    } label: {
                        Text("登录")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(AuthPalette.accent)
                            .frame(minHeight: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("auth.goLogin")
                }

                guestLink
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Shared fields

    private var emailField: some View {
        authField(
            title: "邮箱地址",
            symbol: "envelope",
            isFocused: focusedField == .email
        ) {
            TextField(
                "",
                text: $email,
                prompt: Text("name@example.com").foregroundColor(AuthPalette.tertiary)
            )
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundStyle(AuthPalette.ink)
            .tint(AuthPalette.accent)
            .font(.system(size: 16))
            .focused($focusedField, equals: .email)
            .submitLabel(.next)
            .onSubmit {
                moveFocusAfterEmail()
            }
            .accessibilityIdentifier("auth.email")
        }
    }

    private func passwordField(
        title: String,
        text: Binding<String>,
        identifier: String,
        field: AuthFocusField,
        contentType: UITextContentType = .password
    ) -> some View {
        authField(
            title: title,
            symbol: "lock",
            isFocused: focusedField == field
        ) {
            SecureField(
                "",
                text: text,
                prompt: Text("至少 8 位").foregroundColor(AuthPalette.tertiary)
            )
            .textContentType(contentType)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundStyle(AuthPalette.ink)
            .tint(AuthPalette.accent)
            .font(.system(size: 16))
            .focused($focusedField, equals: field)
            .submitLabel(field == .confirmPassword ? .done : .next)
            .onSubmit {
                if field == .confirmPassword {
                    completeProfile()
                } else {
                    moveFocus(after: field)
                }
            }
            .accessibilityIdentifier(identifier)
        }
    }

    private var agreements: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("请阅读并同意以下条款")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(AuthPalette.tertiary)
            agreementRow(
                title: "用户协议",
                isOn: agreedToTerms,
                identifier: "auth.terms",
                toggle: { agreedToTerms.toggle() },
                open: { presentedSheet = .terms }
            )
            agreementRow(
                title: "隐私政策",
                isOn: agreedToPrivacy,
                identifier: "auth.privacy",
                toggle: { agreedToPrivacy.toggle() },
                open: { presentedSheet = .privacy }
            )
        }
    }

    // MARK: Verify

    private var verifyStep: some View {
        FinFlowOTPVerificationView(
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            mode: verifyMode,
            nickname: nil,
            tone: .dark,
            resendAvailableAt: resendAvailableAt,
            initialCode: deviceTestOTP,
            onVerified: { outcome in
                handleVerified(outcome)
            },
            onChangeEmail: {
                errorKey = nil
                switchStep(to: verifyMode == .signup ? .register : .login)
            }
        )
    }

    // MARK: Nickname + password after verification

    /// One page after the email code: nickname, password and confirmation.
    /// The account exists only after the code succeeds; the password is set
    /// through the authenticated session before the app is entered.
    private var completeProfileStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 10) {
                Text(settingPasswordForExisting ? "设置登录密码" : "设置昵称和密码")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AuthPalette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("auth.profileTitle")

                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AuthPalette.accent)
                    Text(email.trimmingCharacters(in: .whitespacesAndNewlines))
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(AuthPalette.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("auth.verifiedEmail")
            }
            .frame(maxWidth: .infinity)

            if !settingPasswordForExisting {
                authField(
                    title: "昵称",
                    symbol: "person",
                    isFocused: focusedField == .nickname
                ) {
                    TextField(
                        "",
                        text: $nickname,
                        prompt: Text("林溪").foregroundColor(AuthPalette.tertiary)
                    )
                    .textContentType(.nickname)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(AuthPalette.ink)
                    .tint(AuthPalette.accent)
                    .font(.system(size: 16))
                    .focused($focusedField, equals: .nickname)
                    .submitLabel(.next)
                    .onSubmit { moveFocus(after: .nickname) }
                    .accessibilityIdentifier("auth.nickname")
                }
            }

            passwordField(
                title: "密码",
                text: $password,
                identifier: "auth.setPassword",
                field: .password,
                contentType: .newPassword
            )

            passwordField(
                title: "确认密码",
                text: $confirmPassword,
                identifier: "auth.confirmPassword",
                field: .confirmPassword,
                contentType: .newPassword
            )

            if let profileErrorKey {
                authError(profileErrorKey)
            }

            primaryButton(
                title: "完成",
                isWorking: isCompletingProfile,
                isEnabled: canCompleteProfile,
                identifier: "auth.completeProfile"
            ) {
                completeProfile()
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: 420_000_000)
            if step == .completeProfile, focusedField == nil {
                focusedField = settingPasswordForExisting ? .password : .nickname
            }
        }
    }

    // MARK: Face ID onboarding

    private var faceIDStep: some View {
        VStack(spacing: 22) {
            VStack(spacing: 10) {
                Text("保护你的 FinFlow")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AuthPalette.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("auth.faceIDTitle")
                Text(LocalizedStringKey(faceIDDescription))
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(AuthPalette.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)

            if let faceIDErrorKey {
                authError(faceIDErrorKey)
            }

            if biometric.isAvailable {
                primaryButton(
                    title: faceIDEnableTitle,
                    isWorking: false,
                    isEnabled: !isEnablingFaceID,
                    identifier: "auth.enableFaceID"
                ) {
                    enableFaceID()
                }

                if biometric.needsSystemSettings {
                    secondaryButton(title: "打开设置", identifier: "auth.openSettings") {
                        openSystemSettings()
                    }
                }
            } else {
                Text("请先在系统设置中设置设备密码或启用 Face ID。")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuthPalette.error)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                secondaryButton(title: "打开设置", identifier: "auth.openSettings") {
                    openSystemSettings()
                }
            }

            Button {
                FinFlowHaptics.selection()
                faceIDPromptDismissed = true
                finishFaceIDOnboarding()
            } label: {
                Text("暂不开启")
                    .font(FinFlowFont.label)
                    .foregroundStyle(AuthPalette.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.7))
            .disabled(isEnablingFaceID)
            .accessibilityIdentifier("auth.skipFaceID")
        }
        .overlay {
            if isEnablingFaceID {
                BiometricAuthenticationView()
            }
        }
    }

    // MARK: Shared chrome

    private var languageMenu: some View {
        Menu {
            ForEach(FinFlowLanguage.allCases) { language in
                Button {
                    languageRaw = language.rawValue
                } label: {
                    Text(LocalizedStringKey(language.displayName))
                }
            }
        } label: {
            Image(systemName: "globe")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AuthPalette.ink.opacity(0.82))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .ffGlassCircle(interactive: true)
        }
        .accessibilityLabel(L10n.string("语言"))
        .accessibilityIdentifier("auth.language")
    }

    private func authField<Content: View>(
        title: String,
        symbol: String,
        isFocused: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isFocused ? AuthPalette.accent : AuthPalette.secondary)
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isFocused ? AuthPalette.accent : AuthPalette.secondary)
                    .frame(width: 20)
                content()
            }
            .padding(.horizontal, 16)
            .frame(height: 58)
            .background(
                isFocused ? AuthPalette.fieldFillFocused : AuthPalette.fieldFill,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        isFocused ? AuthPalette.accent.opacity(0.9) : AuthPalette.fieldStroke,
                        lineWidth: isFocused ? 1.2 : 0.8
                    )
            }
            .shadow(
                color: AuthPalette.accentStrong.opacity(isFocused ? 0.22 : 0),
                radius: 16
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: isFocused)
        }
    }

    private func agreementRow(
        title: String,
        isOn: Bool,
        identifier: String,
        toggle: @escaping () -> Void,
        open: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Button {
                FinFlowHaptics.selection()
                toggle()
            } label: {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(isOn ? AuthPalette.ink : AuthPalette.secondary)
                    .frame(width: 30, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifier)
            .accessibilityLabel(LocalizedStringKey(title))
            .accessibilityValue(isOn ? L10n.string("已同意") : L10n.string("未同意"))

            Button {
                open()
            } label: {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AuthPalette.accent)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
    }

    private func authError(_ key: String) -> some View {
        Text(LocalizedStringKey(key))
            .font(.system(size: 13, weight: .regular))
            .foregroundStyle(AuthPalette.error)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityIdentifier("auth.error")
    }

    private func primaryButton(
        title: String,
        isWorking: Bool,
        isEnabled: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            Group {
                if isWorking {
                    EmailSendingView(tint: AuthPalette.background)
                } else {
                    Text(LocalizedStringKey(title))
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .foregroundStyle(AuthPalette.background)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                AuthPalette.actionFill,
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.975))
        .opacity(isEnabled ? 1 : 0.38)
        .disabled(isWorking || !isEnabled)
        .accessibilityIdentifier(identifier)
    }

    private func secondaryButton(
        title: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            FinFlowHaptics.selection()
            action()
        } label: {
            Text(LocalizedStringKey(title))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AuthPalette.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    AuthPalette.fieldFill,
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(AuthPalette.fieldStroke, lineWidth: 0.8)
                }
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .accessibilityIdentifier(identifier)
    }

    private var guestLink: some View {
        Button {
            FinFlowHaptics.selection()
            onGuest()
        } label: {
            Text("暂不登录")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AuthPalette.secondary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.7))
        .accessibilityIdentifier("auth.guest")
    }

    // MARK: Validation and actions

    private var normalizedEmail: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var normalizedNickname: String {
        nickname.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canRequestLogin: Bool {
        !normalizedEmail.isEmpty && !isSending
    }

    private var canRequestRegister: Bool {
        !normalizedEmail.isEmpty
            && agreedToTerms
            && agreedToPrivacy
            && !isSending
    }

    private var canSignInWithPassword: Bool {
        isValidEmail(normalizedEmail) && !password.isEmpty && !isSigningIn
    }

    private var canCompleteProfile: Bool {
        !normalizedNickname.isEmpty && password.count >= 8 && !isCompletingProfile
    }

    private func isValidEmail(_ value: String) -> Bool {
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    private func moveFocusAfterEmail() {
        switch step {
        case .login:
            focusedField = loginMethod == .password ? .password : nil
        case .register:
            focusedField = nil
        default:
            focusedField = nil
        }
    }

    private func moveFocus(after field: AuthFocusField) {
        switch field {
        case .email: moveFocusAfterEmail()
        case .password: focusedField = step == .completeProfile ? .confirmPassword : nil
        case .nickname: focusedField = .password
        case .confirmPassword: focusedField = nil
        }
    }

    private func switchStep(to newStep: AuthStep) {
        errorKey = nil
        profileErrorKey = nil
        focusedField = nil
        withAnimation(
            reduceMotion
                ? nil
                : .spring(response: 0.5, dampingFraction: 0.9, blendDuration: 0.08)
        ) {
            step = newStep
        }
    }

    private func requestCode(mode: FinFlowAuthEmailMode) {
        guard !isSending else { return }
        errorKey = nil
        guard isValidEmail(normalizedEmail) else {
            errorKey = "请输入有效的邮箱地址"
            return
        }
        if mode == .signup {
            guard agreedToTerms, agreedToPrivacy else {
                errorKey = "请先同意用户协议和隐私政策"
                return
            }
            faceIDPromptDismissed = false
        }

        isSending = true
        Task {
            do {
                let response = try await session.requestEmailCode(
                    email: normalizedEmail,
                    mode: mode,
                    nickname: nil
                )
                isSending = false
                email = normalizedEmail
                verifyMode = mode
                resendAvailableAt = Date().addingTimeInterval(
                    TimeInterval(response.resendAfter ?? FinFlowSessionPolicy.resendCooldown)
                )
                switchStep(to: .verify)
            } catch let error as FinFlowAuthError {
                isSending = false
                errorKey = error.messageKey
            } catch {
                isSending = false
                errorKey = "操作失败，请稍后重试"
            }
        }
    }

    private func signInWithPassword() {
        guard canSignInWithPassword else { return }
        errorKey = nil
        guard isValidEmail(normalizedEmail) else {
            errorKey = "请输入有效的邮箱地址"
            return
        }
        isSigningIn = true
        focusedField = nil
        let attemptEmail = normalizedEmail
        let attemptPassword = password
        Task {
            do {
                let outcome = try await session.signInWithPassword(
                    email: attemptEmail,
                    password: attemptPassword
                )
                isSigningIn = false
                password = ""
                confirmPassword = ""
                handleVerified(outcome)
            } catch let error as FinFlowAuthError {
                isSigningIn = false
                if error.code == "invalid_credentials" {
                    errorKey = "邮箱或密码不正确，未设置密码可使用验证码登录"
                } else {
                    errorKey = error.messageKey
                }
            } catch {
                isSigningIn = false
                errorKey = "操作失败，请稍后重试"
            }
        }
    }

    private func handleVerified(_ outcome: FinFlowEmailVerifyOutcome) {
        switch outcome {
        case .signedIn(let isNewUser):
            pendingIsNewAccount = isNewUser
            if isNewUser || verifyMode == .signup {
                settingPasswordForExisting = false
                pendingNickname = nil
                profileErrorKey = nil
                password = ""
                confirmPassword = ""
                switchStep(to: .completeProfile)
            } else if session.remoteAccountHasPassword != true {
                // Accounts created before password sign-in existed: after
                // proving the email code, set a password once before entering.
                settingPasswordForExisting = true
                nickname = session.signedInNickname ?? ""
                profileErrorKey = nil
                password = ""
                confirmPassword = ""
                switchStep(to: .completeProfile)
            } else {
                applyAccountNickname()
                pendingNickname = session.signedInNickname
                proceedAfterVerification()
            }
        case .emailChanged:
            onAuthenticated(false, session.signedInNickname)
        case .deleted:
            onAuthenticated(false, nil)
        }
    }

    private func completeProfile() {
        guard !isCompletingProfile, !isSending else { return }
        profileErrorKey = nil
        guard settingPasswordForExisting || !normalizedNickname.isEmpty else {
            profileErrorKey = "请输入昵称"
            focusedField = .nickname
            return
        }
        guard password.count >= 8 else {
            profileErrorKey = "密码至少需要 8 位"
            focusedField = .password
            return
        }
        guard password == confirmPassword else {
            profileErrorKey = "两次输入的密码不一致"
            focusedField = .confirmPassword
            return
        }
        isCompletingProfile = true
        focusedField = nil
        let name = normalizedNickname
        let chosenPassword = password
        let existingAccount = settingPasswordForExisting
        Task {
            do {
                try await session.completePasswordSetup(password: chosenPassword)
                session.markEmailVerifiedNow()
                if existingAccount {
                    try await session.updateRemoteProfile(fields: ["finflow_password_set": true])
                } else {
                    try await session.updateRemoteProfile(fields: [
                        "nickname": name,
                        "finflow_password_set": true
                    ])
                }
                isCompletingProfile = false
                password = ""
                confirmPassword = ""
                settingPasswordForExisting = false
                pendingNickname = session.signedInNickname ?? name
                applyAccountNickname()
                proceedAfterVerification()
            } catch let error as FinFlowAuthError {
                isCompletingProfile = false
                profileErrorKey = error.messageKey
            } catch {
                isCompletingProfile = false
                profileErrorKey = "操作失败，请稍后重试"
            }
        }
    }

    private func proceedAfterVerification() {
        biometric.refreshAvailability()
        let shouldOfferFaceID = !biometric.isEnabled
            && (pendingIsNewAccount || (!faceIDPromptDismissed && biometric.isAvailable))
        if shouldOfferFaceID {
            faceIDErrorKey = nil
            switchStep(to: .faceIDOnboarding)
        } else {
            onAuthenticated(pendingIsNewAccount, pendingNickname ?? session.signedInNickname)
        }
    }

    private func applyAccountNickname() {
        let accountNickname = session.signedInNickname?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !accountNickname.isEmpty else { return }
        let descriptor = FetchDescriptor<UserProfile>(sortBy: [SortDescriptor(\.createdAt)])
        if let profile = try? modelContext.fetch(descriptor).first {
            if profile.displayName != accountNickname {
                profile.displayName = accountNickname
                try? modelContext.save()
            }
        } else {
            modelContext.insert(UserProfile(displayName: accountNickname))
            try? modelContext.save()
        }
    }

    // MARK: Face ID actions

    private var faceIDEnableTitle: String {
        switch biometric.biometryType {
        case .faceID: return "开启 Face ID 保护"
        case .touchID: return "开启 Touch ID 保护"
        default: return "开启设备密码保护"
        }
    }

    private var faceIDDescription: String {
        switch biometric.biometryType {
        case .faceID: return "使用 Face ID 安全访问个人资料和账户设置。"
        case .touchID: return "使用 Touch ID 安全访问个人资料和账户设置。"
        default: return "使用设备密码安全访问个人资料和账户设置。"
        }
    }

    private func enableFaceID() {
        guard !isEnablingFaceID else { return }
        isEnablingFaceID = true
        faceIDErrorKey = nil
        Task {
            let enabled = await biometric.enable()
            isEnablingFaceID = false
            if enabled {
                finishFaceIDOnboarding()
            } else {
                faceIDErrorKey = biometric.errorKey ?? "验证失败，请重试"
            }
        }
    }

    private func finishFaceIDOnboarding() {
        onAuthenticated(pendingIsNewAccount, pendingNickname ?? session.signedInNickname)
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

// MARK: - Auth transition and backdrop

private struct AuthStepAppearance: ViewModifier {
    let opacity: Double
    let scale: CGFloat
    let offsetY: CGFloat

    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .scaleEffect(scale, anchor: .center)
            .offset(y: offsetY)
    }
}

/// A cold obsidian backdrop with one blue-cyan light source pooled behind the
/// breathing mark. The chrome stays almost black so the logo and the single
/// white action carry the visual weight.
struct AuthBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x0C1524),
                    Color(hex: 0x080C14),
                    Color(hex: 0x04060A)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color(hex: 0x3B7DFF).opacity(drift ? 0.40 : 0.30),
                    Color(hex: 0x2FA8FF).opacity(drift ? 0.15 : 0.10),
                    .clear
                ],
                center: UnitPoint(x: drift ? 0.56 : 0.44, y: drift ? 0.27 : 0.33),
                startRadius: 0,
                endRadius: drift ? 470 : 420
            )
            .blendMode(.plusLighter)

            RadialGradient(
                colors: [
                    Color(hex: 0x2A5BD7).opacity(drift ? 0.12 : 0.18),
                    .clear
                ],
                center: UnitPoint(x: drift ? 0.44 : 0.58, y: 1.0),
                startRadius: 0,
                endRadius: 360
            )
            .blendMode(.plusLighter)

            LinearGradient(
                colors: [.clear, Color.black.opacity(0.38)],
                startPoint: .center,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 6.5).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}

// MARK: - Bank-style lock screen

struct FinFlowLockView: View {
    let biometric: FinFlowBiometricAuth
    let onUnlocked: () -> Void
    let onUseOtherMethod: () -> Void

    @Environment(FinFlowSession.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAuthenticating = false
    @State private var didAttempt = false
    @State private var failedAttempt = false
    @State private var succeeded = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            FinFlowLockBackdrop()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 16) {
                    Color.clear
                        .frame(width: 88, height: 88)
                        .brandMarkAnchor(88)
                        .accessibilityHidden(true)
                    Text("FinFlow")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)
                        .scaleEffect(succeeded ? 1.08 : 1)
                        .opacity(succeeded ? 0 : 1)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.32), value: succeeded)

                    ZStack {
                        Circle()
                            .fill(AuthPalette.accent.opacity(0.14))
                            .frame(width: 64, height: 64)
                            .scaleEffect(pulse && !reduceMotion ? 1.28 : 1)
                            .opacity(pulse ? 0 : 1)
                        Image(systemName: biometric.biometryType == .touchID ? "touchid" : "faceid")
                            .font(.system(size: 30, weight: .regular))
                            .foregroundStyle(AuthPalette.accent)
                            .symbolEffect(.pulse.byLayer, options: .repeating, isActive: isAuthenticating)
                    }
                    .padding(.top, 8)
                    .accessibilityHidden(true)
                }

                Spacer()

                VStack(spacing: 14) {
                    if failedAttempt {
                        Text(biometric.errorMessage.isEmpty ? L10n.string("验证失败，请重试") : biometric.errorMessage)
                            .font(FinFlowFont.caption)
                            .foregroundStyle(AuthPalette.error)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }

                    Button {
                        Task { await unlock() }
                    } label: {
                        HStack(spacing: 8) {
                            if isAuthenticating {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(AuthPalette.background)
                                Text("正在验证身份")
                                    .font(FinFlowFont.strong)
                            } else if succeeded {
                                Image(systemName: "checkmark")
                                Text("已解锁")
                                    .font(FinFlowFont.strong)
                            } else {
                                Image(systemName: biometric.biometryType == .touchID ? "touchid" : "faceid")
                                Text(L10n.format("使用 %@ 解锁", biometric.label))
                                    .font(FinFlowFont.strong)
                            }
                        }
                        .foregroundStyle(AuthPalette.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            Color.white,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                    .disabled(isAuthenticating || succeeded)
                    .accessibilityIdentifier("lock.unlock")

                    Button {
                        FinFlowHaptics.selection()
                        session.signOut()
                        onUseOtherMethod()
                    } label: {
                        Text("使用其他方式登录")
                            .font(FinFlowFont.label)
                            .foregroundStyle(AuthPalette.accent)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.7))
                    .disabled(isAuthenticating)
                    .accessibilityIdentifier("lock.usePassword")
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
                .opacity(succeeded ? 0 : 1)
            }
        }
        .preferredColorScheme(.dark)
        .task {
            startPulse()
            guard scenePhase == .active, !didAttempt else { return }
            didAttempt = true
            await unlock()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, !didAttempt else { return }
            didAttempt = true
            Task { await unlock() }
        }
    }

    private func startPulse() {
        guard !reduceMotion else { return }
        withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) {
            pulse = true
        }
    }

    private func unlock() async {
        guard !isAuthenticating, !succeeded else { return }
        isAuthenticating = true
        failedAttempt = false
        let success = await biometric.authenticate()
        isAuthenticating = false
        if success {
            FinFlowHaptics.success()
            withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.78)) {
                succeeded = true
            }
            // Let the success mark land and the unlock surface start growing
            // from beneath the lock mark before the shell takes over.
            try? await Task.sleep(nanoseconds: reduceMotion ? 60_000_000 : 320_000_000)
            onUnlocked()
        } else {
            withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.8)) {
                failedAttempt = true
            }
        }
    }
}

/// Dark liquid background for the lock screen: a slow moving blue aurora over
/// the same blue-gray gradient as the auth screen, so the lock surface reads as
/// the same material as login while the card grid stays visible behind the
/// unlock reveal.
struct FinFlowLockBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AuthPalette.backgroundTop, AuthPalette.background],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color(hex: 0x4A86FF).opacity(drift ? 0.34 : 0.20),
                    Color(hex: 0x2FA8FF).opacity(drift ? 0.12 : 0.06),
                    .clear
                ],
                center: UnitPoint(x: drift ? 0.42 : 0.58, y: drift ? 0.28 : 0.36),
                startRadius: 0,
                endRadius: drift ? 460 : 400
            )
            .blendMode(.plusLighter)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 5.2).repeatForever(autoreverses: true)) {
                drift = true
            }
        }
    }
}
