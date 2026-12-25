import CryptoKit
import LocalAuthentication
import Observation
import SwiftUI
import UIKit

private struct AddRequest: Identifiable {
    let id = UUID()
    let kind: TransactionKind
}

private enum RootPhase: Equatable {
    case login
    case locked
    case unlocked
}

// MARK: - Local account session

private struct FinFlowLocalAccountRecord: Codable {
    let email: String
    let salt: String
    let passwordHash: String
    let createdAt: Date
}

private enum FinFlowLocalAccountError: Error {
    case invalidEmail
    case weakPassword
    case passwordMismatch
    case alreadyRegistered
    case missingAccount
    case wrongCredentials

    var messageKey: String {
        switch self {
        case .invalidEmail: "请输入有效的邮箱地址"
        case .weakPassword: "密码至少需要 6 位"
        case .passwordMismatch: "两次输入的密码不一致"
        case .alreadyRegistered: "本机账户已存在"
        case .missingAccount: "请先创建本机账户"
        case .wrongCredentials: "邮箱或密码不正确"
        }
    }
}

/// Local-only identity. Credentials never leave the device; there is no cloud
/// account, recovery service or banking connection behind this session.
@Observable
final class FinFlowSession {
    private static let accountDefaultsKey = "finflow.localAccountRecord"
    private static let signedInDefaultsKey = "finflow.localAccountSignedIn"
    private static let guestDefaultsKey = "finflow.guestMode"
    private static let hashRounds = 20_000

    private let defaults: UserDefaults
    private var account: FinFlowLocalAccountRecord?

    private(set) var isSignedIn: Bool
    private(set) var hasChosenGuest: Bool

    var hasLocalAccount: Bool { account != nil }
    var email: String? { account?.email }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let loadedAccount: FinFlowLocalAccountRecord?
        if let data = defaults.data(forKey: Self.accountDefaultsKey),
           let record = try? JSONDecoder().decode(FinFlowLocalAccountRecord.self, from: data) {
            loadedAccount = record
        } else {
            loadedAccount = nil
        }
        self.account = loadedAccount
        self.isSignedIn = loadedAccount != nil && defaults.bool(forKey: Self.signedInDefaultsKey)
        self.hasChosenGuest = loadedAccount == nil && defaults.bool(forKey: Self.guestDefaultsKey)
    }

    func register(email: String, password: String, confirmPassword: String) throws {
        guard account == nil else { throw FinFlowLocalAccountError.alreadyRegistered }
        let normalizedEmail = Self.normalizedEmail(email)
        guard Self.isValidEmail(normalizedEmail) else { throw FinFlowLocalAccountError.invalidEmail }
        guard password.count >= 6 else { throw FinFlowLocalAccountError.weakPassword }
        guard password == confirmPassword else { throw FinFlowLocalAccountError.passwordMismatch }

        let salt = UUID().uuidString
        let record = FinFlowLocalAccountRecord(
            email: normalizedEmail,
            salt: salt,
            passwordHash: Self.hashPassword(password, salt: salt),
            createdAt: .now
        )
        account = record
        persistAccount()
        completeSignIn()
    }

    func signIn(email: String, password: String) throws {
        guard let account else { throw FinFlowLocalAccountError.missingAccount }
        let normalizedEmail = Self.normalizedEmail(email)
        guard normalizedEmail == account.email,
              Self.hashPassword(password, salt: account.salt) == account.passwordHash else {
            throw FinFlowLocalAccountError.wrongCredentials
        }
        completeSignIn()
    }

    /// Used after LocalAuthentication has verified the owner of the device.
    func signInWithBiometrics() throws {
        guard account != nil else { throw FinFlowLocalAccountError.missingAccount }
        completeSignIn()
    }

    func continueAsGuest() {
        guard account == nil else { return }
        hasChosenGuest = true
        defaults.set(true, forKey: Self.guestDefaultsKey)
    }

    func signOut() {
        isSignedIn = false
        hasChosenGuest = false
        defaults.set(false, forKey: Self.signedInDefaultsKey)
        defaults.set(false, forKey: Self.guestDefaultsKey)
    }

    private func completeSignIn() {
        isSignedIn = true
        hasChosenGuest = false
        defaults.set(true, forKey: Self.signedInDefaultsKey)
        defaults.set(false, forKey: Self.guestDefaultsKey)
    }

    private func persistAccount() {
        guard let account, let data = try? JSONEncoder().encode(account) else { return }
        defaults.set(data, forKey: Self.accountDefaultsKey)
    }

    private static func normalizedEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func isValidEmail(_ email: String) -> Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    private static func hashPassword(_ password: String, salt: String) -> String {
        var digest = Data((salt + ":" + password).utf8)
        for _ in 0..<hashRounds {
            digest = Data(SHA256.hash(data: digest))
        }
        return digest.base64EncodedString()
    }
}

/// Face ID / Touch ID state. The enabled flag is local, and verification always
/// goes through LocalAuthentication (never a simulated success).
@Observable
final class FinFlowBiometricAuth {
    static let enabledKey = "finflow.faceIDEnabled"

    private let defaults: UserDefaults
    private(set) var isEnabled: Bool
    private(set) var biometryType: LABiometryType = .none
    private(set) var errorKey: String?

    var label: String {
        switch biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "Face ID"
        }
    }

    var isAvailable: Bool {
        var error: NSError?
        let context = LAContext()
        let available = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        return available
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        refreshAvailability()
    }

    func refreshAvailability() {
        var error: NSError?
        let context = LAContext()
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            biometryType = context.biometryType
        } else {
            biometryType = .none
        }
    }

    /// Prompts for Face ID and persists the setting only after success.
    @discardableResult
    func enable() async -> Bool {
        errorKey = nil
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            biometryType = context.biometryType
            errorKey = context.biometryType == .none ? "Face ID 不可用" : "Face ID 验证失败"
            return false
        }
        biometryType = context.biometryType
        let success = await Self.evaluate(
            context: context,
            reason: L10n.string("开启 Face ID")
        )
        if success {
            isEnabled = true
            defaults.set(true, forKey: Self.enabledKey)
            return true
        }
        errorKey = "Face ID 验证失败"
        return false
    }

    /// Used by the bank-style lock screen. A failure leaves the app locked.
    func authenticate() async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return false
        }
        return await Self.evaluate(
            context: context,
            reason: L10n.string("解锁 FinFlow")
        )
    }

    /// Callers must authenticate before disabling Face ID protection.
    func disable() {
        isEnabled = false
        defaults.set(false, forKey: Self.enabledKey)
    }

    private static func evaluate(context: LAContext, reason: String) async -> Bool {
        await withCheckedContinuation { continuation in
            context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: reason
            ) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}

// MARK: - Root view

struct RootView: View {
    @State private var session: FinFlowSession
    @State private var biometric: FinFlowBiometricAuth
    @State private var phase: RootPhase

    @State private var selectedTab: AppTab = .home
    @State private var addRequest: AddRequest?
    @State private var showReceiptScanner = false
    @State private var scannerHostColorScheme: ColorScheme = .light
    @State private var showBrandSplash = true
    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var hostColorScheme
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let session = FinFlowSession()
        let biometric = FinFlowBiometricAuth()
        _session = State(initialValue: session)
        _biometric = State(initialValue: biometric)

        #if DEBUG
        let skipLogin = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SKIP_LOGIN"] == "1"
        #else
        let skipLogin = false
        #endif

        let initialPhase: RootPhase
        if skipLogin {
            initialPhase = .unlocked
        } else if biometric.isEnabled && session.isSignedIn {
            // Face ID is enabled: a cold launch must not reveal any personal or
            // asset content until LocalAuthentication succeeds again.
            initialPhase = .locked
        } else if session.isSignedIn {
            initialPhase = .unlocked
        } else {
            // Guest mode is an in-session choice only. Every cold launch
            // returns to the login gate unless an account session is active.
            initialPhase = .login
        }
        _phase = State(initialValue: initialPhase)
    }

    var body: some View {
        ZStack {
            switch phase {
            case .login:
                loginGate
            case .locked:
                lockGate
            case .unlocked:
                // Rebuild the unlocked hierarchy when the language changes so
                // dates, computed labels and every tab adopt the new locale at
                // once. Auth phase and selected tab live in RootView state and
                // are deliberately preserved.
                unlockedShell
                    .id(languageRaw)
            }

            if showBrandSplash {
                BrandSplashView()
                    .transition(.opacity)
            }
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .environment(session)
        .environment(biometric)
        .modifier(FinFlowWindowAppearanceBridge())
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: phase)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: showBrandSplash)
        .overlay {
            if biometric.isEnabled,
               session.isSignedIn,
               phase == .unlocked,
               scenePhase != .active {
                FinFlowPrivacyShield()
                    .transition(.opacity)
            }
        }
        .onOpenURL { url in
            handleIncoming(url)
        }
        .onAppear {
            FinFlowKeyboardDismisser.shared.install()
            biometric.refreshAvailability()
            applyDebugLoginState()
        }
        .onChange(of: session.isSignedIn) { _, signedIn in
            guard !signedIn else { return }
            if phase == .unlocked || phase == .locked {
                phase = .login
            }
        }
        .onChange(of: biometric.isEnabled) { _, enabled in
            if enabled {
                if session.isSignedIn, phase == .unlocked {
                    lockNow()
                }
            } else if phase == .locked {
                phase = .unlocked
            }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase != .unlocked {
                addRequest = nil
                showReceiptScanner = false
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background,
               biometric.isEnabled,
               session.isSignedIn,
               phase == .unlocked {
                lockNow()
            }
        }
        .task {
            if showBrandSplash {
                try? await Task.sleep(nanoseconds: 650_000_000)
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.4)) {
                    showBrandSplash = false
                }
            }
        }
    }

    // MARK: Gates

    private var loginGate: some View {
        LoginGateView(session: session, biometric: biometric) { requiresLock in
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                phase = (requiresLock && biometric.isEnabled && session.isSignedIn) ? .locked : .unlocked
            }
        }
    }

    private var lockGate: some View {
        FinFlowLockView(biometric: biometric) {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                phase = .unlocked
            }
        } onUsePassword: {
            session.signOut()
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                phase = .login
            }
        }
    }

    // MARK: Unlocked application shell

    private var unlockedShell: some View {
        ZStack {
            WidgetSnapshotSyncView()
            tabContent
                .id(selectedTab)
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 0.2),
                    value: selectedTab
                )
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // No opaque dock behind the navigation: the native UITabBar keeps
            // its own Liquid Glass material and the page scrolls beneath it.
            FloatingTabBar(
                selectedTab: $selectedTab,
                onAdd: {
                    addRequest = AddRequest(kind: .expense)
                }
            )
        }
        .sheet(item: $addRequest) { request in
            AddTransactionSheet(initialKind: request.kind)
        }
        .fullScreenCover(isPresented: $showReceiptScanner) {
            ReceiptScannerView(hostColorScheme: scannerHostColorScheme)
        }
        .task {
            // Debug-only hooks used by the macOS CI simulator screenshot passes.
            // They never run in Release and are not reachable from normal UI.
            #if DEBUG
            if let tabValue = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SELECT_TAB"],
               let tab = AppTab(rawValue: tabValue) {
                selectedTab = tab
            }
            if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_OPEN_SCAN"] == "1" {
                try? await Task.sleep(nanoseconds: 300_000_000)
                scannerHostColorScheme = hostColorScheme
                showReceiptScanner = true
                return
            }
            if let kindValue = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_OPEN_ADD"],
               let kind = TransactionKind(rawValue: kindValue) {
                try? await Task.sleep(nanoseconds: 250_000_000)
                addRequest = AddRequest(kind: kind)
            }
            if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_OPEN_LOCK"] == "1",
               biometric.isEnabled {
                try? await Task.sleep(nanoseconds: 250_000_000)
                lockNow()
            }
            #endif
        }
    }

    private func lockNow() {
        addRequest = nil
        showReceiptScanner = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            phase = .locked
        }
    }

    private func applyDebugLoginState() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SKIP_LOGIN"] == "1" {
            phase = .unlocked
        }
        #endif
    }

    // MARK: Deep links / Back Tap shortcut

    /// Handles URLs opened by the Shortcuts "Open URL" action (used as a Back
    /// Tap target) and by home-screen widgets:
    ///   finflow://scan        receipt scanner
    ///   finflow://add?kind=income
    ///   finflow://statistics / transactions / profile
    private func handleIncoming(_ url: URL) {
        guard phase == .unlocked else { return }
        guard url.scheme?.lowercased() == "finflow" else { return }
        let host = url.host?.lowercased() ?? ""
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        switch host {
        case "scan":
            scannerHostColorScheme = hostColorScheme
            showReceiptScanner = true
        case "add":
            let kindValue = components?.queryItems?.first(where: { $0.name == "kind" })?.value
            let kind = kindValue.flatMap { TransactionKind(rawValue: $0) } ?? .expense
            addRequest = AddRequest(kind: kind)
        case "transactions":
            select(.transactions)
        case "statistics":
            select(.statistics)
        case "profile":
            select(.profile)
        default:
            break
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .home:
            HomeView(
                onAdd: { kind in
                    addRequest = AddRequest(kind: kind)
                },
                onOpenProfile: {
                    select(.profile)
                },
                onShowAllTransactions: {
                    select(.transactions)
                }
            )

        case .transactions:
            TransactionsView()

        case .statistics:
            StatisticsView()

        case .profile:
            ProfileView()
        }
    }

    private func select(_ tab: AppTab) {
        guard selectedTab != tab else { return }
        FinFlowHaptics.selection()
        selectedTab = tab
    }
}

// MARK: - Login gate

private struct LoginGateView: View {
    let session: FinFlowSession
    let biometric: FinFlowBiometricAuth
    let onCompleted: (_ requiresLock: Bool) -> Void

    var body: some View {
        ZStack {
            FinFlowBackground()

            ScrollView {
                VStack(spacing: 24) {
                    HStack {
                        Spacer(minLength: 0)
                        FinFlowLanguageMenu()
                    }

                    VStack(spacing: 12) {
                        Image("LaunchMark")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 78, height: 78)
                            .accessibilityHidden(true)
                        Text("FinFlow")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(FinFlowColor.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    .padding(.top, 8)

                    LocalAccountForm(
                        session: session,
                        biometric: biometric,
                        onCompleted: onCompleted
                    )

                    if !session.hasLocalAccount {
                        Button {
                            FinFlowHaptics.selection()
                            session.continueAsGuest()
                            onCompleted(false)
                        } label: {
                            Text("继续使用本机账本")
                                .font(FinFlowFont.label)
                                .foregroundStyle(FinFlowColor.brandInk)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                        .accessibilityIdentifier("login.continueLocal")
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
    }
}

// MARK: - Local account form

private enum LocalAccountAlert: Identifiable {
    case faceIDPrompt
    case faceIDError(String)

    var id: String {
        switch self {
        case .faceIDPrompt: "faceIDPrompt"
        case .faceIDError(let message): "faceIDError-\(message)"
        }
    }
}

private struct LocalAccountForm: View {
    let session: FinFlowSession
    let biometric: FinFlowBiometricAuth
    let onCompleted: (_ requiresLock: Bool) -> Void

    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var errorKey: String?
    @State private var isWorking = false
    @State private var activeAlert: LocalAccountAlert?

    private var isRegistering: Bool { !session.hasLocalAccount }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(LocalizedStringKey(isRegistering ? "注册" : "登录"))
                .font(FinFlowFont.title)
                .foregroundStyle(FinFlowColor.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("login.modeTitle")

            field(
                title: "邮箱",
                symbol: "envelope"
            ) {
                TextField("", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(FinFlowColor.ink)
                    .tint(FinFlowColor.brandInk)
                    .accessibilityIdentifier("login.email")
            }

            field(
                title: "密码",
                symbol: "lock"
            ) {
                SecureField("", text: $password)
                    .textContentType(isRegistering ? .newPassword : .password)
                    .foregroundStyle(FinFlowColor.ink)
                    .tint(FinFlowColor.brandInk)
                    .accessibilityIdentifier("login.password")
            }

            if isRegistering {
                field(
                    title: "确认密码",
                    symbol: "lock.rotation"
                ) {
                    SecureField("", text: $confirmPassword)
                        .textContentType(.newPassword)
                        .foregroundStyle(FinFlowColor.ink)
                        .tint(FinFlowColor.brandInk)
                        .accessibilityIdentifier("login.confirmPassword")
                }
            }

            if let errorKey {
                Text(LocalizedStringKey(errorKey))
                    .font(FinFlowFont.caption)
                    .foregroundStyle(FinFlowColor.expense)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("login.error")
            }

            primaryButton

            if !isRegistering && biometric.isEnabled {
                Button {
                    Task { await signInWithFaceID() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "faceid")
                        Text(L10n.format("使用 %@ 登录", biometric.label))
                    }
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        FinFlowColor.surface,
                        in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .strokeBorder(FinFlowColor.hairline, lineWidth: 0.7)
                    }
                    .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                .disabled(isWorking)
                .accessibilityIdentifier("login.faceID")
            }
        }
        .padding(18)
        .background(
            FinFlowColor.surface,
            in: RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: FinFlowRadius.card, style: .continuous)
                .strokeBorder(FinFlowColor.hairline, lineWidth: 0.7)
        }
        .onAppear {
            if email.isEmpty, let storedEmail = session.email {
                email = storedEmail
            }
        }
        .alert(item: $activeAlert) { alert in
            switch alert {
            case .faceIDPrompt:
                return Alert(
                    title: Text("开启 Face ID？"),
                    message: Text("开启后，每次进入或返回 FinFlow 都需要 Face ID 验证。"),
                    primaryButton: .default(Text("开启")) {
                        Task { await enableFaceIDAfterRegistration() }
                    },
                    secondaryButton: .cancel(Text("暂不")) {
                        onCompleted(false)
                    }
                )
            case .faceIDError(let message):
                return Alert(
                    title: Text("Face ID 未开启"),
                    message: Text(LocalizedStringKey(message)),
                    dismissButton: .default(Text("好")) {
                        onCompleted(false)
                    }
                )
            }
        }
    }

    private func field<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(title))
                .font(FinFlowFont.caption.weight(.medium))
                .foregroundStyle(FinFlowColor.textSecondary)

            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(FinFlowColor.textTertiary)
                    .frame(width: 20)

                content()
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(
                FinFlowColor.surfaceMuted,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
            )
        }
    }

    private var primaryButton: some View {
        Button {
            submit()
        } label: {
            HStack(spacing: 8) {
                if isWorking {
                    ProgressView()
                        .tint(FinFlowColor.onBrand)
                }
                Text(LocalizedStringKey(isRegistering ? "创建本机账户" : "登录"))
                    .font(FinFlowFont.strong)
            }
            .foregroundStyle(FinFlowColor.onBrand)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                FinFlowColor.brand,
                in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.97))
        .disabled(isWorking || !canSubmit)
        .opacity(canSubmit ? 1 : 0.52)
        .accessibilityIdentifier("login.submit")
    }

    private var canSubmit: Bool {
        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !password.isEmpty else { return false }
        return !isRegistering || !confirmPassword.isEmpty
    }

    private func submit() {
        guard !isWorking else { return }
        isWorking = true
        errorKey = nil
        defer { isWorking = false }

        do {
            if isRegistering {
                try session.register(
                    email: email,
                    password: password,
                    confirmPassword: confirmPassword
                )
                if biometric.isAvailable {
                    activeAlert = .faceIDPrompt
                } else {
                    onCompleted(false)
                }
            } else {
                try session.signIn(email: email, password: password)
                onCompleted(false)
            }
        } catch let error as FinFlowLocalAccountError {
            errorKey = error.messageKey
        } catch {
            errorKey = "操作失败"
        }
    }

    private func signInWithFaceID() async {
        guard !isWorking else { return }
        isWorking = true
        errorKey = nil
        let success = await biometric.authenticate()
        if success {
            do {
                try session.signInWithBiometrics()
                isWorking = false
                onCompleted(false)
            } catch {
                isWorking = false
                errorKey = "操作失败"
            }
        } else {
            isWorking = false
            errorKey = "Face ID 验证失败"
        }
    }

    private func enableFaceIDAfterRegistration() async {
        let enabled = await biometric.enable()
        if enabled {
            onCompleted(true)
        } else {
            activeAlert = .faceIDError(biometric.errorKey ?? "Face ID 验证失败")
        }
    }
}

// MARK: - Bank-style lock screen

private struct FinFlowLockView: View {
    let biometric: FinFlowBiometricAuth
    let onUnlocked: () -> Void
    let onUsePassword: () -> Void

    @State private var isAuthenticating = false
    @State private var didAttempt = false
    @State private var failedAttempt = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            FinFlowBackground()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 18) {
                    Image("LaunchMark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 82, height: 82)
                        .accessibilityHidden(true)

                    Text("FinFlow")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)

                    Image(systemName: biometric.biometryType == .touchID ? "touchid" : "faceid")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(FinFlowColor.brandInk)
                        .padding(.top, 10)
                        .accessibilityHidden(true)
                }

                Spacer()

                VStack(spacing: 14) {
                    if failedAttempt {
                        Text("Face ID 验证失败")
                            .font(FinFlowFont.caption)
                            .foregroundStyle(FinFlowColor.expense)
                    }

                    Button {
                        Task { await unlock() }
                    } label: {
                        HStack(spacing: 8) {
                            if isAuthenticating {
                                ProgressView()
                                    .tint(FinFlowColor.onBrand)
                            } else {
                                Image(systemName: biometric.biometryType == .touchID ? "touchid" : "faceid")
                            }
                            Text(L10n.format("使用 %@ 解锁", biometric.label))
                                .font(FinFlowFont.strong)
                        }
                        .foregroundStyle(FinFlowColor.onBrand)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            FinFlowColor.brand,
                            in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous))
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                    .disabled(isAuthenticating)
                    .accessibilityIdentifier("lock.unlock")

                    Button {
                        FinFlowHaptics.selection()
                        onUsePassword()
                    } label: {
                        Text("使用密码登录")
                            .font(FinFlowFont.label)
                            .foregroundStyle(FinFlowColor.brandInk)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(FFPressableStyle(pressedScale: 0.97))
                    .accessibilityIdentifier("lock.usePassword")
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 40)
            }
        }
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

// MARK: - Privacy shield

private struct FinFlowPrivacyShield: View {
    var body: some View {
        ZStack {
            Color(hex: 0x090C10)
                .ignoresSafeArea()

            Image("LaunchMark")
                .resizable()
                .scaledToFit()
                .frame(width: 72, height: 72)
                .opacity(0.9)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Local account sheet used from Profile

struct LocalAccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    let session: FinFlowSession
    let biometric: FinFlowBiometricAuth

    var body: some View {
        NavigationStack {
            ZStack {
                FinFlowColor.groupedBackground.ignoresSafeArea()

                if session.isSignedIn && session.hasLocalAccount {
                    signedInContent
                } else {
                    ScrollView {
                        LocalAccountForm(
                            session: session,
                            biometric: biometric
                        ) { _ in
                            dismiss()
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
            .navigationTitle("本机账户")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationBackground(FinFlowColor.groupedBackground)
    }

    private var signedInContent: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 48, weight: .regular))
                    .foregroundStyle(FinFlowColor.brandInk)
                Text(session.email ?? "")
                    .font(FinFlowFont.label)
                    .foregroundStyle(FinFlowColor.ink)
            }
            .padding(.top, 24)

            Button(role: .destructive) {
                FinFlowHaptics.selection()
                session.signOut()
                dismiss()
            } label: {
                Text("退出登录")
                    .font(FinFlowFont.strong)
                    .foregroundStyle(FinFlowColor.expense)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        FinFlowColor.surface,
                        in: RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: FinFlowRadius.control, style: .continuous)
                            .strokeBorder(FinFlowColor.hairline, lineWidth: 0.7)
                    }
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.97))
            .padding(.horizontal, 20)
            .accessibilityIdentifier("account.signOut")

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Face ID settings sheet used from Profile

struct FaceIDSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    let session: FinFlowSession
    let biometric: FinFlowBiometricAuth

    @State private var isWorking = false
    @State private var errorKey: String?
    @State private var showError = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(
                        LocalizedStringKey("使用 Face ID 解锁"),
                        isOn: Binding(
                            get: { biometric.isEnabled },
                            set: { toggle($0) }
                        )
                    )
                    .disabled(isWorking || !session.isSignedIn)
                    .accessibilityIdentifier("faceID.toggle")
                } header: {
                    Text("Face ID")
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle("Face ID")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("完成") { dismiss() }
                }
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
            .presentationBackground(FinFlowColor.groupedBackground)
        }
        .alert("Face ID", isPresented: $showError) {
            Button("好", role: .cancel) {}
        } message: {
            if let errorKey {
                Text(LocalizedStringKey(errorKey))
            }
        }
    }

    private func toggle(_ enabled: Bool) {
        guard !isWorking else { return }
        guard session.isSignedIn else {
            errorKey = "请先登录本机账户"
            showError = true
            return
        }

        Task {
            isWorking = true
            defer { isWorking = false }
            if enabled {
                let success = await biometric.enable()
                if !success {
                    errorKey = biometric.errorKey ?? "Face ID 验证失败"
                    showError = true
                }
            } else {
                // Disabling protection requires a fresh biometric check.
                let confirmed = await biometric.authenticate()
                if confirmed {
                    biometric.disable()
                } else {
                    errorKey = "Face ID 验证失败"
                    showError = true
                }
            }
        }
    }
}

// MARK: - Live window appearance

/// Applies the selected appearance to every app window. Using
/// `overrideUserInterfaceStyle` (instead of only a SwiftUI preference) updates
/// presented sheets, menus and UIKit-backed popups live; a window cross-dissolve
/// makes the switch smooth instead of abrupt.
struct FinFlowWindowAppearanceBridge: ViewModifier {
    @AppStorage("finflow.appearance") private var appearanceRaw = FinFlowAppearance.system.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .onAppear {
                FinFlowWindowAppearanceController.shared.start(rawValue: appearanceRaw)
            }
            .onChange(of: appearanceRaw) { oldValue, newValue in
                FinFlowWindowAppearanceController.shared.update(
                    rawValue: newValue,
                    animated: oldValue != newValue && !reduceMotion
                )
            }
    }
}

final class FinFlowWindowAppearanceController {
    static let shared = FinFlowWindowAppearanceController()

    private var rawValue = FinFlowAppearance.system.rawValue
    private var observer: NSObjectProtocol?

    private init() {}

    func start(rawValue: String) {
        self.rawValue = rawValue
        if observer == nil {
            observer = NotificationCenter.default.addObserver(
                forName: UIWindow.didBecomeKeyNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let window = notification.object as? UIWindow else { return }
                Task { @MainActor in
                    self?.apply(to: window, animated: false)
                }
            }
        }
        applyToAllWindows(animated: false)
    }

    func update(rawValue: String, animated: Bool) {
        self.rawValue = rawValue
        applyToAllWindows(animated: animated)
    }

    private func applyToAllWindows(animated: Bool) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for window in scenes.flatMap(\.windows) {
            apply(to: window, animated: animated)
        }
    }

    private func apply(to window: UIWindow, animated: Bool) {
        guard window.rootViewController != nil else { return }
        let style = FinFlowAppearance(rawValue: rawValue)?.userInterfaceStyle ?? .unspecified
        guard window.overrideUserInterfaceStyle != style else { return }

        let change = {
            window.overrideUserInterfaceStyle = style
        }
        if animated, !UIAccessibility.isReduceMotionEnabled {
            UIView.transition(
                with: window,
                duration: 0.34,
                options: [.transitionCrossDissolve, .allowAnimatedContent, .beginFromCurrentState],
                animations: change
            )
        } else {
            change()
        }
    }
}
