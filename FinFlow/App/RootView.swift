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
            PhasePlaceholderView(
                title: "账单",
                symbol: "list.bullet.rectangle",
                message: "完整账单列表、日历记账、筛选与编辑将在第二阶段接入。现在可以在首页查看最近交易并记录新账单。"
            )

        case .statistics:
            PhasePlaceholderView(
                title: "统计",
                symbol: "chart.pie",
                message: "分类占比、趋势对比和月度报告将在第三阶段接入真实账单数据。"
            )

        case .profile:
            PhasePlaceholderView(
                title: "我的",
                symbol: "person",
                message: "账户、分类、预算与数据管理将在后续阶段逐步开放。当前所有数据仅保存在本机。"
            )
        }
    }

    private func select(_ tab: AppTab) {
        guard selectedTab != tab else { return }
        FinFlowHaptics.selection()
        selectedTab = tab
    }
}
