import SwiftData
import SwiftUI
import UIKit

enum FinFlowAuthStart {
    case login
    case register
}

private enum AuthStep: Equatable {
    case login
    case register
    case verify
    case faceIDOnboarding
}

private enum AuthSheet: String, Identifiable {
    case localAccount
    case terms
    case privacy

    var id: String { rawValue }
}

private enum AuthPalette {
    static let background = Color(hex: 0x080A0D)
    static let backgroundTop = Color(hex: 0x11151C)
    static let ink = Color.white
    static let secondary = Color.white.opacity(0.62)
    static let tertiary = Color.white.opacity(0.38)
    static let accent = Color(hex: 0x8AB4FF)
    static let error = Color(hex: 0xFF8798)
    static let fieldFill = Color.white.opacity(0.06)
    static let fieldStroke = Color.white.opacity(0.12)
}

/// Passwordless email authentication: welcome, registration, six-digit code and
/// first-login Face ID onboarding. The legacy local account remains reachable
/// as an honest offline fallback so existing ledger data is never stranded.
struct AuthFlowView: View {
    let start: FinFlowAuthStart
    let onAuthenticated: (_ isNewAccount: Bool, _ nickname: String?) -> Void
    let onGuest: () -> Void

    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue
    @AppStorage("finflow.faceIDPromptDismissed") private var faceIDPromptDismissed = false

    @State private var step: AuthStep
    @State private var email = ""
    @State private var nickname = ""
    @State private var agreedToTerms = false
    @State private var agreedToPrivacy = false
    @State private var verifyMode: FinFlowAuthEmailMode = .signin
    @State private var isSending = false
    @State private var errorKey: String?
    @State private var resendAvailableAt = Date().addingTimeInterval(TimeInterval(FinFlowSessionPolicy.resendCooldown))
    @State private var presentedSheet: AuthSheet?

    @State private var pendingNickname: String?
    @State private var pendingIsNewAccount = false
    @State private var isEnablingFaceID = false
    @State private var faceIDErrorKey: String?

    init(
        start: FinFlowAuthStart = .login,
        onAuthenticated: @escaping (_ isNewAccount: Bool, _ nickname: String?) -> Void,
        onGuest: @escaping () -> Void
    ) {
        self.start = start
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

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AuthPalette.backgroundTop, AuthPalette.background],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            GeometryReader { proxy in
                ScrollView {
                    Group {
                        switch step {
                        case .login:
                            loginStep
                        case .register:
                            registerStep
                        case .verify:
                            verifyStep
                        case .faceIDOnboarding:
                            faceIDStep
                        }
                    }
                    .frame(maxWidth: 440)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: proxy.size.height, alignment: .center)
                    .padding(.horizontal, 24)
                    .padding(.top, 64)
                    .padding(.bottom, 36)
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
            case .localAccount:
                LocalAccountAccessView {
                    presentedSheet = nil
                    onAuthenticated(false, session.signedInNickname)
                }
            case .terms:
                FinFlowLegalDocumentView(kind: .termsOfUse)
            case .privacy:
                FinFlowLegalDocumentView(kind: .privacyPolicy)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.24), value: step)
        .preferredColorScheme(.dark)
        .onAppear {
            biometric.refreshAvailability()
        }
    }

    // MARK: Login

    private var loginStep: some View {
        VStack(spacing: 28) {
            brandHeader

            VStack(spacing: 10) {
                Text("欢迎回来")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(AuthPalette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("auth.loginTitle")
                Text("登录 FinFlow，继续管理你的财务。")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(AuthPalette.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 14) {
                authField(title: "邮箱地址", symbol: "envelope") {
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
                    .accessibilityIdentifier("auth.email")
                }

                if let errorKey {
                    authError(errorKey)
                }

                primaryButton(
                    title: "通过邮箱继续",
                    isWorking: isSending,
                    isEnabled: canRequestLogin,
                    identifier: "auth.continue"
                ) {
                    requestCode(mode: .signin)
                }
            }

            VStack(spacing: 14) {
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

                fallbackLinks
            }
        }
    }

    // MARK: Register

    private var registerStep: some View {
        VStack(spacing: 26) {
            brandHeader

            VStack(spacing: 10) {
                Text("创建你的账户")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(AuthPalette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("auth.registerTitle")
                Text("开启属于你的个人财务空间。")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(AuthPalette.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(alignment: .leading, spacing: 14) {
                authField(title: "邮箱地址", symbol: "envelope") {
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
                    .accessibilityIdentifier("auth.email")
                }

                authField(title: "昵称", symbol: "person") {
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
                    .accessibilityIdentifier("auth.nickname")
                }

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

                if let errorKey {
                    authError(errorKey)
                }

                primaryButton(
                    title: "创建账户并发送验证码",
                    isWorking: isSending,
                    isEnabled: canRequestRegister,
                    identifier: "auth.register"
                ) {
                    requestCode(mode: .signup)
                }
            }

            VStack(spacing: 14) {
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

                fallbackLinks
            }
        }
    }

    // MARK: Verify

    private var verifyStep: some View {
        VStack(spacing: 24) {
            FinFlowBreathingMark(size: 64)
            FinFlowOTPVerificationView(
                email: email.trimmingCharacters(in: .whitespacesAndNewlines),
                mode: verifyMode,
                nickname: verifyMode == .signup
                    ? nickname.trimmingCharacters(in: .whitespacesAndNewlines)
                    : nil,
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
    }

    // MARK: Face ID onboarding

    private var faceIDStep: some View {
        VStack(spacing: 26) {
            ZStack {
                FinFlowBreathingMark(size: 96)
            }

            VStack(spacing: 10) {
                Text("保护你的 FinFlow")
                    .font(.system(size: 30, weight: .bold))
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
                    Button {
                        openSystemSettings()
                    } label: {
                        Text("打开设置")
                            .font(FinFlowFont.label)
                            .foregroundStyle(AuthPalette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                AuthPalette.fieldFill,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(AuthPalette.fieldStroke, lineWidth: 0.8)
                            }
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                    .accessibilityIdentifier("auth.openSettings")
                }
            } else {
                Text("请先在系统设置中设置设备密码或启用 Face ID。")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuthPalette.error)
                    .multilineTextAlignment(.center)
                Button {
                    openSystemSettings()
                } label: {
                    Text("打开设置")
                        .font(FinFlowFont.label)
                        .foregroundStyle(AuthPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(
                            AuthPalette.fieldFill,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(AuthPalette.fieldStroke, lineWidth: 0.8)
                        }
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .accessibilityIdentifier("auth.openSettings")
            }

            Button {
                FinFlowHaptics.selection()
                faceIDPromptDismissed = true
                finishFaceIDOnboarding()
            } label: {
                Text("暂不开启")
                    .font(FinFlowFont.label)
                    .foregroundStyle(AuthPalette.secondary)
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

    private var brandHeader: some View {
        VStack(spacing: 12) {
            FinFlowBreathingMark(size: 76)
            Text("FinFlow")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AuthPalette.secondary)
                .tracking(0.4)
        }
        .accessibilityHidden(true)
    }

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
                .foregroundStyle(AuthPalette.ink.opacity(0.8))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(L10n.string("语言"))
        .accessibilityIdentifier("auth.language")
    }

    private func authField<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(LocalizedStringKey(title))
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AuthPalette.secondary)
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(AuthPalette.secondary)
                    .frame(width: 20)
                content()
            }
            .padding(.horizontal, 14)
            .frame(height: 54)
            .background(
                AuthPalette.fieldFill,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(AuthPalette.fieldStroke, lineWidth: 0.8)
            }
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
            .frame(height: 54)
            .background(
                Color.white,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .opacity(isEnabled ? 1 : 0.42)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.975))
        .disabled(isWorking || !isEnabled)
        .accessibilityIdentifier(identifier)
    }

    private var fallbackLinks: some View {
        VStack(spacing: 6) {
            if !session.isAuthServiceConfigured, start == .login {
                Text("账号服务尚未配置，可使用本机账户。")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(AuthPalette.tertiary)
                    .multilineTextAlignment(.center)
            }

            Button {
                FinFlowHaptics.selection()
                presentedSheet = .localAccount
            } label: {
                Text(session.hasLocalAccount ? "使用本机账户" : "创建本机账户")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AuthPalette.secondary)
                    .frame(minHeight: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.7))
            .accessibilityIdentifier("auth.localAccount")

            Button {
                FinFlowHaptics.selection()
                onGuest()
            } label: {
                Text("暂不登录")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(AuthPalette.tertiary)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97, pressedOpacity: 0.7))
            .accessibilityIdentifier("auth.guest")
        }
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
            && !normalizedNickname.isEmpty
            && agreedToTerms
            && agreedToPrivacy
            && !isSending
    }

    private func isValidEmail(_ value: String) -> Bool {
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    private func switchStep(to newStep: AuthStep) {
        errorKey = nil
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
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
            guard !normalizedNickname.isEmpty else {
                errorKey = "请输入昵称"
                return
            }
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
                    nickname: mode == .signup ? normalizedNickname : nil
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

    private func handleVerified(_ outcome: FinFlowEmailVerifyOutcome) {
        switch outcome {
        case .signedIn(let isNewUser):
            applyAccountNickname()
            pendingIsNewAccount = isNewUser
            pendingNickname = session.signedInNickname
            let shouldOfferFaceID = !biometric.isEnabled
                && (isNewUser || (!faceIDPromptDismissed && biometric.isAvailable))
            if shouldOfferFaceID {
                biometric.refreshAvailability()
                faceIDErrorKey = nil
                switchStep(to: .faceIDOnboarding)
            } else {
                onAuthenticated(isNewUser, pendingNickname)
            }
        case .emailChanged:
            onAuthenticated(false, session.signedInNickname)
        case .deleted:
            onAuthenticated(false, nil)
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

// MARK: - Legacy local account fallback

/// The pre-existing device account. It is deliberately tucked behind the
/// primary email flow, but remains usable when the account service is offline
/// so the financial ledger already on this device can still be opened.
struct LocalAccountAccessView: View {
    let onAuthenticated: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var errorKey: String?
    @State private var isWorking = false
    @State private var showFaceIDPrompt = false
    @State private var isAuthenticating = false

    private var isRegistering: Bool { !session.hasLocalAccount }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("邮箱", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("local.email")
                    SecureField("密码", text: $password)
                        .textContentType(isRegistering ? .newPassword : .password)
                        .accessibilityIdentifier("local.password")
                    if isRegistering {
                        SecureField("确认密码", text: $confirmPassword)
                            .textContentType(.newPassword)
                            .accessibilityIdentifier("local.confirmPassword")
                    }
                } header: {
                    Text("本机账户")
                }

                if let errorKey {
                    Section {
                        Text(LocalizedStringKey(errorKey))
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                            .accessibilityIdentifier("local.error")
                    }
                }

                Section {
                    Button {
                        submit()
                    } label: {
                        HStack(spacing: 8) {
                            if isWorking {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            Text(isRegistering ? "创建本机账户" : "登录")
                                .font(FinFlowFont.strong)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(isWorking || !canSubmit)
                    .accessibilityIdentifier("local.submit")

                    if !isRegistering, biometric.isEnabled {
                        Button {
                            Task { await signInWithBiometrics() }
                        } label: {
                            Label(
                                L10n.format("使用 %@ 登录", biometric.label),
                                systemImage: biometric.biometryType == .touchID ? "touchid" : "faceid"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .disabled(isWorking || isAuthenticating)
                        .accessibilityIdentifier("local.faceID")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle(isRegistering ? "创建本机账户" : "本机账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .alert("开启 Face ID？", isPresented: $showFaceIDPrompt) {
                Button("开启") {
                    Task {
                        isWorking = true
                        await biometric.enable()
                        isWorking = false
                        complete()
                    }
                }
                Button("暂不", role: .cancel) {
                    complete()
                }
            } message: {
                Text("开启后，每次进入或返回 FinFlow 都需要本地验证。")
            }
            .onAppear {
                biometric.refreshAvailability()
                if email.isEmpty, let storedEmail = session.localAccountEmail {
                    email = storedEmail
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
        .overlay {
            if isAuthenticating {
                BiometricAuthenticationView()
            }
        }
    }

    private var canSubmit: Bool {
        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        guard !password.isEmpty else { return false }
        return !isRegistering || !confirmPassword.isEmpty
    }

    private func submit() {
        guard !isWorking else { return }
        errorKey = nil
        do {
            if isRegistering {
                try session.registerLocal(
                    email: email,
                    password: password,
                    confirmPassword: confirmPassword
                )
                if biometric.isAvailable {
                    showFaceIDPrompt = true
                } else {
                    complete()
                }
            } else {
                try session.signInLocal(email: email, password: password)
                complete()
            }
        } catch let error as FinFlowLocalAccountError {
            errorKey = error.messageKey
        } catch {
            errorKey = "操作失败，请稍后重试"
        }
    }

    private func signInWithBiometrics() async {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        errorKey = nil
        let success = await biometric.authenticate()
        if success {
            do {
                try session.signInWithLocalBiometrics()
                isAuthenticating = false
                complete()
                return
            } catch let error as FinFlowLocalAccountError {
                errorKey = error.messageKey
            } catch {
                errorKey = "操作失败，请稍后重试"
            }
        } else {
            errorKey = biometric.errorKey ?? "验证失败，请重试"
        }
        isAuthenticating = false
    }

    private func complete() {
        dismiss()
        onAuthenticated()
    }
}

// MARK: - Bank-style lock screen

struct FinFlowLockView: View {
    let biometric: FinFlowBiometricAuth
    let onUnlocked: () -> Void
    let onUseOtherMethod: () -> Void

    @Environment(FinFlowSession.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @State private var isAuthenticating = false
    @State private var didAttempt = false
    @State private var failedAttempt = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AuthPalette.backgroundTop, AuthPalette.background],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 18) {
                    FinFlowBreathingMark(size: 88)
                    Text("FinFlow")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)
                    Image(systemName: biometric.biometryType == .touchID ? "touchid" : "faceid")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(AuthPalette.accent)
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
                    .disabled(isAuthenticating)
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
            }

            if isAuthenticating {
                BiometricAuthenticationView()
            }
        }
        .preferredColorScheme(.dark)
        .task {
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

    private func unlock() async {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        failedAttempt = false
        let success = await biometric.authenticate()
        isAuthenticating = false
        if success {
            FinFlowHaptics.medium()
            onUnlocked()
        } else {
            failedAttempt = true
        }
    }
}
