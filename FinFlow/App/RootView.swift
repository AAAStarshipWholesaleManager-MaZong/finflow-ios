import SwiftUI
import UIKit
import WidgetKit

private struct AddRequest: Identifiable {
    let id = UUID()
    let kind: TransactionKind
}

private enum RootPhase: Equatable {
    case restoring
    case login
    case guest
    case locked
    case unlocked
}

// MARK: - Root view

struct RootView: View {
    @Environment(FinFlowSession.self) private var session
    @Environment(FinFlowBiometricAuth.self) private var biometric
    @State private var phase: RootPhase
    @State private var brandHandoff = FinFlowBrandHandoff()
    @State private var markAnchor: BrandMarkAnchor?

    @State private var selectedTab: AppTab = .home
    @State private var addRequest: AddRequest?
    @State private var showReceiptScanner = false
    @State private var scannerHostColorScheme: ColorScheme = .light
    @State private var showAuthSheet = false
    @State private var authSheetStart: FinFlowAuthStart = .login
    @State private var didBootstrap = false
    @State private var revealScheduled = false

    @AppStorage(FinFlowLanguage.storageKey) private var languageRaw = FinFlowLanguage.defaultLanguage.rawValue

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var hostColorScheme
    @Environment(\.scenePhase) private var scenePhase

    init() {
        #if DEBUG
        let skipLogin = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SKIP_LOGIN"] == "1"
        #else
        let skipLogin = false
        #endif

        _phase = State(initialValue: skipLogin ? .unlocked : .restoring)
    }

    var body: some View {
        ZStack {
            switch phase {
            case .restoring:
                LaunchLoadingView()
                    .transition(.opacity.combined(with: .scale(scale: 1.06)))
            case .login:
                loginGate
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .locked:
                lockGate
                    .transition(.opacity)
            case .guest:
                unlockedShell
                    .id(languageRaw)
                    .transition(.opacity)
            case .unlocked:
                accountScopedShell
                    .id(languageRaw)
                    .transition(.opacity)
            }

            brandMarkOverlay
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .environment(brandHandoff)
        .modifier(FinFlowWindowAppearanceBridge())
        .onPreferenceChange(BrandMarkAnchorKey.self) { anchor in
            guard let anchor, anchor.size > 1 else { return }
            if markAnchor != anchor {
                markAnchor = anchor
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.34), value: phase)
        .overlay {
            if scenePhase != .active,
               session.isSignedIn,
               phase == .unlocked || phase == .locked {
                FinFlowPrivacyShield()
                    .transition(.opacity)
            }
        }
        .fullScreenCover(isPresented: $showAuthSheet) {
            AuthFlowView(
                start: authSheetStart,
                showsInlineBrandMark: true,
                onAuthenticated: { isNewAccount, nickname in
                    showAuthSheet = false
                    handleAuthenticated(isNewAccount: isNewAccount, nickname: nickname)
                },
                onGuest: {
                    showAuthSheet = false
                }
            )
            .environment(session)
            .environment(biometric)
            .environment(brandHandoff)
        }
        .onOpenURL { url in
            handleIncoming(url)
        }
        .onAppear {
            FinFlowKeyboardDismisser.shared.install()
            applyDebugLoginState()
        }
        .onChange(of: session.isSignedIn) { _, signedIn in
            if !signedIn {
                clearWidgetSnapshot()
                if phase == .unlocked || phase == .locked {
                    phase = .login
                    selectedTab = .home
                }
            }
        }
        .onChange(of: biometric.isEnabled) { _, enabled in
            if enabled {
                if session.isSignedIn, phase == .unlocked {
                    lockNow()
                }
            } else if phase == .locked {
                phase = session.isSignedIn ? .unlocked : .login
            }
        }
        .onChange(of: phase) { _, newPhase in
            if newPhase != .unlocked && newPhase != .guest {
                addRequest = nil
                showReceiptScanner = false
                showAuthSheet = false
            }
            if newPhase == .unlocked || newPhase == .guest {
                let raw = UserDefaults.standard.string(forKey: "finflow.appearance")
                    ?? FinFlowAppearance.system.rawValue
                FinFlowWindowAppearanceController.shared.update(rawValue: raw, animated: false)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                biometric.refreshAvailability()
                if session.isSignedIn, phase == .unlocked {
                    Task { await session.recordActivity(forceServer: true) }
                }
            case .background:
                if session.isSignedIn {
                    session.recordLocalActivity()
                    if session.isSignedIn, biometric.isEnabled, phase == .unlocked {
                        lockNow()
                    }
                    if !session.isSignedIn {
                        clearWidgetSnapshot()
                    }
                }
            default:
                break
            }
        }
        .task {
            await bootstrap()
        }
    }

    // MARK: Shared brand mark

    /// One breathing mark for the whole launch → auth → lock journey. It is
    /// positioned at the placeholder published by whichever screen is active,
    /// so the mark glides and resizes into each new layout instead of being
    /// replaced by a second copy.
    @ViewBuilder
    private var brandMarkOverlay: some View {
        if phase == .restoring || phase == .login || phase == .locked,
           !brandHandoff.hidesMarksForReveal,
           let anchor = markAnchor {
            GeometryReader { proxy in
                TimelineView(
                    .animation(
                        minimumInterval: 1.0 / 60.0,
                        paused: reduceMotion
                    )
                ) { timeline in
                    let clock = reduceMotion
                        ? 0
                        : timeline.date.timeIntervalSinceReferenceDate
                    FinFlowBreathingMark(
                        size: anchor.size,
                        clock: clock,
                        showsPulseRing: phase != .restoring
                    )
                    .position(x: anchor.center.x, y: anchor.center.y)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .animation(
                reduceMotion ? nil : .smooth(duration: 0.52),
                value: anchor
            )
            .animation(
                reduceMotion ? nil : .smooth(duration: 0.55),
                value: resolvedBrandStage
            )
        }
    }

    private var resolvedBrandStage: FinFlowBrandStage {
        switch phase {
        case .restoring: return .launch
        case .locked: return .lock
        case .login: return brandHandoff.stage
        case .guest, .unlocked: return brandHandoff.stage
        }
    }

    // MARK: Boot

    /// Email sessions use their own store. Local/legacy sessions keep the
    /// original main store. Guest mode is handled inside `tabContent`.
    @ViewBuilder
    private var accountScopedShell: some View {
        if let account = session.accountSession, account.kind == .email {
            unlockedShell
                .modelContainer(FinFlowAccountStore.container(for: account.accountID))
        } else {
            unlockedShell
        }
    }

    private func prepareAccountStoreIfNeeded() {
        guard let account = session.accountSession, account.kind == .email else { return }
        FinFlowAccountStore.prepare(
            account: account,
            remoteLedger: session.remoteLedgerSnapshot
        )
    }

    private func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        #if DEBUG
        if ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SKIP_LOGIN"] == "1" {
            phase = .unlocked
            return
        }
        #endif

        // The system launch screen is necessarily static. Hold our animated
        // launch composition long enough for the aperture to open and the mark
        // to settle before the first screen resolves.
        let restoreTask = Task { await session.restore() }
        let hold: UInt64 = reduceMotion ? 260_000_000 : 1_500_000_000
        try? await Task.sleep(nanoseconds: hold)
        let result = await restoreTask.value
        if result.restored {
            prepareAccountStoreIfNeeded()
            phase = biometric.isEnabled ? .locked : .unlocked
        } else {
            clearWidgetSnapshot()
            phase = .login
        }
    }

    private func handleAuthenticated(isNewAccount: Bool, nickname: String?) {
        _ = isNewAccount
        _ = nickname
        prepareAccountStoreIfNeeded()
        if showAuthSheet {
            // The quick-action login lives in a full-screen cover. Let the
            // cover dismiss first, then hand over to the shell with the same
            // mark-to-shell reveal used by the main gate.
            showAuthSheet = false
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 420_000_000)
                revealUnlockedShell(useSharedMark: false)
            }
            return
        }
        revealUnlockedShell()
    }

    private func revealUnlockedShell(useSharedMark: Bool = true) {
        // Only one transition may own the window. A duplicate completion (for
        // example a second auth callback while Face ID onboarding is closing)
        // must never start a parallel reveal.
        guard !revealScheduled, phase != .unlocked else { return }
        revealScheduled = true
        let origin = useSharedMark ? markAnchor?.center : nil
        let size = useSharedMark ? (markAnchor?.size ?? 112) : 96
        // Hide the in-page mark for one frame before snapshotting, so the
        // frozen picture has no mark and the reveal's floating mark is the only
        // copy during the animation.
        brandHandoff.hidesMarksForReveal = true
        Task { @MainActor in
            await Task.yield()
            try? await Task.sleep(nanoseconds: reduceMotion ? 0 : 24_000_000)
            FinFlowScreenReveal.shared.beginUnlockReveal(
                markOrigin: origin,
                markSize: size,
                markScale: 1
            ) {
                brandHandoff.stage = .launch
                withAnimation(nil) {
                    phase = .unlocked
                }
            } completion: {
                revealScheduled = false
                brandHandoff.hidesMarksForReveal = false
            }
        }
    }

    private func openAuth(_ start: FinFlowAuthStart) {
        authSheetStart = start
        showAuthSheet = true
    }

    private func clearWidgetSnapshot() {
        FinFlowWidgetStore.clear()
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Gates

    private var loginGate: some View {
        AuthFlowView(
            start: .login,
            onAuthenticated: { isNewAccount, nickname in
                handleAuthenticated(isNewAccount: isNewAccount, nickname: nickname)
            },
            onGuest: {
                FinFlowHaptics.selection()
                session.continueAsGuest()
                clearWidgetSnapshot()
                FinFlowGuestStore.reset()
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                    phase = .guest
                }
            }
        )
    }

    private var lockGate: some View {
        FinFlowLockView(biometric: biometric) {
            revealUnlockedShell()
        } onUseOtherMethod: {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                phase = .login
            }
        }
    }

    // MARK: Application shell

    private var unlockedShell: some View {
        ZStack {
            if phase == .unlocked {
                WidgetSnapshotSyncView()
                LedgerCloudSyncView()
            }
            tabContent
                .id(selectedTab)
                .transition(
                    .asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.985)),
                        removal: .opacity.combined(with: .scale(scale: 1.012))
                    )
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(
                    reduceMotion ? nil : .snappy(duration: 0.36, extraBounce: 0.035),
                    value: selectedTab
                )
        }
        .background(FinFlowColor.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(
                selectedTab: $selectedTab,
                onAdd: {
                    if phase == .guest {
                        openAuth(.login)
                    } else {
                        addRequest = AddRequest(kind: .expense)
                    }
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
        showAuthSheet = false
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

    // MARK: Deep links

    /// finflow://scan, finflow://add?kind=income, finflow://transactions /
    /// statistics / profile. Personal data entry points require a session.
    private func handleIncoming(_ url: URL) {
        guard url.scheme?.lowercased() == "finflow" else { return }
        let host = url.host?.lowercased() ?? ""
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)

        switch phase {
        case .guest:
            switch host {
            case "transactions":
                select(.transactions)
            case "statistics":
                select(.statistics)
            case "profile":
                select(.profile)
            case "scan", "add":
                openAuth(.login)
            default:
                break
            }
        case .unlocked:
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
        default:
            break
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        if phase == .guest {
            selectedTabContent
                .modelContainer(FinFlowGuestStore.container)
        } else {
            selectedTabContent
        }
    }

    /// Every tab renders its real layout. In guest mode the queries behind it are
    /// attached to an empty in-memory store, so the same boxes simply have no
    /// records. Signing in restores the persistent store and the account's data.
    @ViewBuilder
    private var selectedTabContent: some View {
        switch selectedTab {
        case .home:
            HomeView(
                onAdd: { kind in
                    if phase == .guest {
                        openAuth(.login)
                    } else {
                        addRequest = AddRequest(kind: kind)
                    }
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
            if phase == .guest {
                GuestProfileView(
                    onLogin: { openAuth(.login) },
                    onCreateAccount: { openAuth(.register) }
                )
            } else {
                ProfileView()
            }
        }
    }

    private func select(_ tab: AppTab) {
        guard selectedTab != tab else { return }
        FinFlowHaptics.selection()
        selectedTab = tab
        if session.isSignedIn, phase == .unlocked {
            Task { await session.recordActivity() }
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
                        L10n.format("使用 %@ 解锁", biometric.label),
                        isOn: Binding(
                            get: { biometric.isEnabled },
                            set: { toggle($0) }
                        )
                    )
                    .disabled(isWorking || !session.isSignedIn)
                    .accessibilityIdentifier("faceID.toggle")
                } header: {
                    Text("Face ID")
                } footer: {
                    if biometric.needsSystemSettings {
                        Button("打开设置") {
                            openSystemSettings()
                        }
                        .font(FinFlowFont.label)
                    } else if !biometric.isAvailable {
                        Text("请先在系统设置中设置设备密码或启用 Face ID。")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(FinFlowColor.groupedBackground.ignoresSafeArea())
            .navigationTitle(biometric.label)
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
        .alert("验证未完成", isPresented: $showError) {
            if biometric.needsSystemSettings {
                Button("打开设置") { openSystemSettings() }
            }
            Button("好", role: .cancel) {}
        } message: {
            if let errorKey {
                Text(LocalizedStringKey(errorKey))
            }
        }
        .onAppear {
            biometric.refreshAvailability()
        }
    }

    private func toggle(_ enabled: Bool) {
        guard !isWorking else { return }
        guard session.isSignedIn else {
            errorKey = "请先登录账户"
            showError = true
            return
        }

        Task {
            isWorking = true
            defer { isWorking = false }
            if enabled {
                let success = await biometric.enable()
                if !success {
                    errorKey = biometric.errorKey ?? "验证失败，请重试"
                    showError = true
                }
            } else {
                // Disabling protection requires a fresh local authentication.
                let confirmed = await biometric.authenticate()
                if confirmed {
                    biometric.disable()
                } else {
                    errorKey = biometric.errorKey ?? "验证失败，请重试"
                    showError = true
                }
            }
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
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
                    animated: oldValue != newValue && !reduceMotion && !FinFlowScreenReveal.shared.isRevealing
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
