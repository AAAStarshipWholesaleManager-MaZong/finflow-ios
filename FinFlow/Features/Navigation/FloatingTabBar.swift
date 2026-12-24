import SwiftUI

/// Bottom navigation drawn as one Liquid Glass capsule.
///
/// The four destinations and the add action share a single material surface:
/// there is no nested selection pill, no second floating button and one
/// consistent SF Symbols weight. The bar is placed by `RootView` through
/// `safeAreaInset`, so scroll views reserve its height. The root also paints an
/// opaque page-coloured band behind it, so content never shows through the bar
/// while scrolling.
struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    let onAdd: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                tabButton(tab)
            }

            Rectangle()
                .fill(FinFlowColor.hairline)
                .frame(width: 1, height: 26)
                .padding(.horizontal, FinFlowLayout.microSpacing)

            addButton
        }
        .padding(.horizontal, FinFlowLayout.tightSpacing)
        .frame(height: 60)
        .ffGlassCapsule()
        .padding(.horizontal, FinFlowLayout.pageHorizontal)
        .padding(.top, FinFlowLayout.microSpacing + 2)
        .padding(.bottom, FinFlowLayout.tightSpacing)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mainTabBar")
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selectedTab == tab

        return Button {
            guard selectedTab != tab else { return }
            FinFlowHaptics.selection()
            withAnimation(reduceMotion ? nil : FinFlowMotion.selection) {
                selectedTab = tab
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: isSelected ? tab.selectedSymbolName : tab.symbolName)
                    .font(.system(size: 17, weight: .medium))
                    .frame(height: 20)
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.94))
        .accessibilityLabel(tab.title)
        .accessibilityIdentifier("tab.\(tab.rawValue)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var addButton: some View {
        Button {
            FinFlowHaptics.medium()
            onAdd()
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(FinFlowColor.onBrand)
                .frame(width: 38, height: 38)
                .background(Circle().fill(FinFlowColor.brand))
                .frame(width: 46, height: 56)
                .contentShape(Rectangle())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.92))
        .accessibilityLabel("记一笔")
        .accessibilityHint("打开新增账单面板")
        .accessibilityIdentifier("addButton")
    }
}
