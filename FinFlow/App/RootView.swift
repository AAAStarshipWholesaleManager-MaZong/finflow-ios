import SwiftUI

private struct AddRequest: Identifiable {
    let id = UUID()
    let kind: TransactionKind
}

struct RootView: View {
    @State private var selectedTab: AppTab = .home
    @State private var addRequest: AddRequest?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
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
        }
        .sheet(item: $addRequest) { request in
            AddTransactionSheet(initialKind: request.kind)
        }
        .task {
            // Debug-only hooks used by the macOS CI simulator screenshot passes.
            // They never run in Release and are not reachable from normal UI.
            #if DEBUG
            if let tabValue = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_SELECT_TAB"],
               let tab = AppTab(rawValue: tabValue) {
                selectedTab = tab
            }
            guard let kindValue = ProcessInfo.processInfo.environment["FINFLOW_DEBUG_OPEN_ADD"],
                  let kind = TransactionKind(rawValue: kindValue) else { return }
            try? await Task.sleep(nanoseconds: 250_000_000)
            addRequest = AddRequest(kind: kind)
            #endif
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
