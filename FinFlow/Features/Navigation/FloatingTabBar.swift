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
/// Layout: one HStack with a 12 pt gap and 16 pt page margins. The 64 pt tab bar
/// capsule and the independent 60 pt glass add button share the same vertical
/// centre line; because UIKit draws the glass capsule above its frame centre,
/// the add button carries an optical lift token. The row is placed by `RootView`
/// through `safeAreaInset`, so scrolled content always clears the navigation.
struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    let onAdd: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        GeometryReader { proxy in
            let slotWidth = max(
                0,
                proxy.size.width
                    - (FinFlowLayout.pageHorizontal * 2)
                    - FinFlowLayout.navigationSpacing
                    - FinFlowLayout.addButtonDiameter
            )

            HStack(spacing: FinFlowLayout.navigationSpacing) {
                // Keep the HStack slot narrow enough for the add button, but let
                // UIKit draw its glass capsule wider than the slot to compensate
                // for UITabBar's internal horizontal insets. The visible capsule
                // gets the width while the add button keeps its 60 pt slot.
                ZStack {
                    NativeTabBar(selectedTab: $selectedTab, locale: locale)
                        .frame(
                            width: slotWidth + (FinFlowLayout.tabBarGlassOverflow * 2),
                            height: FinFlowLayout.navigationHeight
                        )
                }
                .frame(width: slotWidth, height: FinFlowLayout.navigationHeight)

                addButton
                    .frame(
                        width: FinFlowLayout.addButtonDiameter,
                        height: FinFlowLayout.addButtonDiameter
                    )
                    .frame(height: FinFlowLayout.navigationHeight, alignment: .center)
                    .offset(y: -FinFlowLayout.addButtonOpticalLift)
            }
            .padding(.horizontal, FinFlowLayout.pageHorizontal)
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
        }
        .frame(height: FinFlowLayout.navigationHeight)
        .padding(.bottom, FinFlowLayout.navigationBottomGap)
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.medium()
            onAdd()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(FinFlowColor.ink)
                .frame(
                    width: FinFlowLayout.addButtonDiameter,
                    height: FinFlowLayout.addButtonDiameter
                )
                .contentShape(Circle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.94))
        .ffGlassCircle(interactive: true)
        .accessibilityLabel("记一笔")
        .accessibilityHint("打开新增账单面板")
        .accessibilityIdentifier("addButton")
    }
}

// MARK: - Native UITabBar bridge

/// A four-item native `UITabBar`. No custom background or `UITabBarAppearance`
/// is applied, so the system owns the Liquid Glass material, selection lens and
/// motion on iOS 26.
private struct NativeTabBar: UIViewRepresentable {
    @Binding var selectedTab: AppTab
    let locale: Locale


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
                ? UIColor(hex: 0xF5F7FA)
                : UIColor(hex: 0x0B0D12)
        }
        tabBar.unselectedItemTintColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: 0xAAB4C0)
                : UIColor(hex: 0x6F7984)
        }
        // Keep the system Liquid Glass bar but ask UIKit not to draw an extra
        // opaque selection-indicator image; the selected icon/text colour is
        // the only selection cue needed in the redesigned navigation.
        tabBar.selectionIndicatorImage = UIImage()

        let items = AppTab.allCases.enumerated().map { index, tab -> UITabBarItem in
            let item = UITabBarItem(
                title: L10n.string(tab.title, locale: locale),
                image: UIImage(systemName: tab.symbolName),
                selectedImage: UIImage(systemName: tab.selectedSymbolName)
            )
            item.tag = index
            item.accessibilityIdentifier = "tab.\(tab.rawValue)"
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
            item.badgeValue = nil
            item.title = L10n.string(tab.title, locale: locale)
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
