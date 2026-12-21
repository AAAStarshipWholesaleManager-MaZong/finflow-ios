import SwiftUI
import UIKit

/// Bottom navigation built on UIKit's native `UITabBar`, exposed to SwiftUI
/// through `UIViewRepresentable`.
///
/// On iOS 26 (linked against the iOS 26+ SDK) a standalone `UITabBar` renders
/// Apple's Liquid Glass bar with the system selection lens, press lift and
/// spring/inertia behavior. The app deliberately does not fake that lens with a
/// SwiftUI `TabView` + `.glassEffect()`.
///
/// The primary add action is not a fifth tab: it is an independent SwiftUI
/// glass button placed to the right of the four-item tab bar.
struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    let onAdd: () -> Void

    private let horizontalInset: CGFloat = 18
    private let plusDiameter: CGFloat = 58
    private let itemSpacing: CGFloat = 10
    private let containerHeight: CGFloat = 68
    private let tabBarHeight: CGFloat = 64

    var body: some View {
        GeometryReader { proxy in
            // Leave room on the right for the independent add button and its gap.
            let tabBarWidth = max(
                0,
                proxy.size.width - (horizontalInset * 2) - plusDiameter - itemSpacing
            )

            HStack(spacing: itemSpacing) {
                NativeTabBar(selectedTab: $selectedTab)
                    .frame(width: tabBarWidth, height: tabBarHeight)

                addButton
                    .frame(width: plusDiameter, height: plusDiameter)
            }
            .padding(.horizontal, horizontalInset)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(height: containerHeight)
        .padding(.bottom, 6)
    }

    @ViewBuilder
    private var addButton: some View {
        if #available(iOS 26.0, *) {
            Button {
                FinFlowHaptics.medium()
                onAdd()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(FinFlowColor.brandInk)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .tint(FinFlowColor.brand)
            .accessibilityLabel("记一笔")
            .accessibilityHint("打开新增账单面板")
            .accessibilityIdentifier("addButton")
        } else {
            Button {
                FinFlowHaptics.medium()
                onAdd()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 56, height: 56)
                    .background(
                        Circle().fill(
                            LinearGradient(
                                colors: [FinFlowColor.brandSecondary, FinFlowColor.brand],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                    .overlay(
                        Circle().strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.70), Color.white.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                    )
                    .shadow(color: FinFlowColor.brand.opacity(0.38), radius: 14, x: 0, y: 7)
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.93))
            .accessibilityLabel("记一笔")
            .accessibilityHint("打开新增账单面板")
            .accessibilityIdentifier("addButton")
        }
    }
}

// MARK: - Native UITabBar bridge

/// A four-item native `UITabBar`. No custom background or `UITabBarAppearance`
/// is applied, so the system owns the Liquid Glass material, selection lens and
/// motion on iOS 26.
private struct NativeTabBar: UIViewRepresentable {
    @Binding var selectedTab: AppTab

    /// Temporary demo badge requested for the 账单 item. Keep it on the native
    /// tab bar item so UIKit renders the system badge beside the glass lens.
    private static let transactionsBadge = "35"

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITabBar {
        let tabBar = UITabBar()
        tabBar.translatesAutoresizingMaskIntoConstraints = true
        tabBar.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tabBar.delegate = context.coordinator
        tabBar.accessibilityIdentifier = "mainTabBar"

        // System tab bar tinting only; leaving the appearance untouched keeps
        // iOS 26's native Liquid Glass rendering intact.
        tabBar.tintColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: 0x34D399)
                : UIColor(hex: 0x047857)
        }
        tabBar.unselectedItemTintColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: 0x94A3B8)
                : UIColor(hex: 0x6B7280)
        }

        let items = AppTab.allCases.enumerated().map { index, tab -> UITabBarItem in
            let item = UITabBarItem(
                title: tab.title,
                image: UIImage(systemName: tab.symbolName),
                selectedImage: UIImage(systemName: tab.selectedSymbolName)
            )
            item.tag = index
            item.accessibilityIdentifier = "tab.\(tab.rawValue)"
            if tab == .transactions {
                item.badgeValue = Self.transactionsBadge
            }
            return item
        }

        tabBar.items = items
        tabBar.selectedItem = items[AppTab.allCases.firstIndex(of: selectedTab) ?? 0]
        return tabBar
    }

    func updateUIView(_ tabBar: UITabBar, context: Context) {
        context.coordinator.parent = self

        guard let items = tabBar.items else { return }
        for (index, item) in items.enumerated() where index < AppTab.allCases.count {
            let tab = AppTab.allCases[index]
            item.badgeValue = tab == .transactions ? Self.transactionsBadge : nil
            item.accessibilityIdentifier = "tab.\(tab.rawValue)"
        }

        let selectedIndex = AppTab.allCases.firstIndex(of: selectedTab) ?? 0
        guard items.indices.contains(selectedIndex) else { return }
        if tabBar.selectedItem !== items[selectedIndex] {
            tabBar.selectedItem = items[selectedIndex]
        }
    }

    final class Coordinator: NSObject, UITabBarDelegate {
        var parent: NativeTabBar

        init(_ parent: NativeTabBar) {
            self.parent = parent
        }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
            let tabs = AppTab.allCases
            guard tabs.indices.contains(item.tag) else { return }
            let selected = tabs[item.tag]
            if parent.selectedTab != selected {
                parent.selectedTab = selected
            }
        }
    }
}
