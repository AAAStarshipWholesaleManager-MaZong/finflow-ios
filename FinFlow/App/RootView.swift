import SwiftUI

private struct AddRequest: Identifiable {
    let id = UUID()
    let kind: TransactionKind
}

struct RootView: View {
    @State private var selectedTab: AppTab = .home
    @State private var addRequest: AddRequest?
    @State private var showReceiptScanner = false
    @State private var scannerHostColorScheme: ColorScheme = .light
    @State private var showBrandSplash = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var hostColorScheme

    var body: some View {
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
            FloatingTabBar(
                selectedTab: $selectedTab,
                onAdd: {
                    addRequest = AddRequest(kind: .expense)
                }
            )
            .background(
                // Opaque page-coloured dock so scrolled charts and lists never
                // show through the navigation while the bar stays floating.
                FinFlowColor.background
                    .ignoresSafeArea(edges: .bottom)
            )
        }
        .overlay {
            if showBrandSplash {
                BrandSplashView()
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.45), value: showBrandSplash)
        .sheet(item: $addRequest) { request in
            AddTransactionSheet(initialKind: request.kind)
        }
        .fullScreenCover(isPresented: $showReceiptScanner) {
            ReceiptScannerView(hostColorScheme: scannerHostColorScheme)
        }
        .onOpenURL { url in
            handleIncoming(url)
        }
        .task {
            if showBrandSplash {
                try? await Task.sleep(nanoseconds: 650_000_000)
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.4)) {
                    showBrandSplash = false
                }
            }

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
            #endif
        }
    }

    // MARK: Deep links / Back Tap shortcut

    /// Handles URLs opened by the Shortcuts "Open URL" action (used as a Back
    /// Tap target) and by home-screen widgets:
    ///   finflow://scan        receipt scanner
    ///   finflow://add?kind=income
    ///   finflow://statistics / transactions / profile
    private func handleIncoming(_ url: URL) {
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
