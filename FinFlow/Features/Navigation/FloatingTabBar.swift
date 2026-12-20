import SwiftUI

/// Floating Liquid Glass dock with a raised centre action.
///
/// A stock `TabView` cannot hold FinFlow's primary centre action without giving up the
/// raised button, so the dock is a custom capsule. Its glass is still rendered by the
/// system on iOS 26 (`.glassEffect` + `GlassEffectContainer`); iOS 17–25 gets the material
/// fallback defined in `ffGlass`.
struct FloatingTabBar: View {
    @Binding var selectedTab: AppTab
    let onAdd: () -> Void

    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FinFlowGlassGroup(spacing: 14) {
            HStack(spacing: 0) {
                tabButton(.home)
                tabButton(.transactions)
                addSlot
                tabButton(.statistics)
                tabButton(.profile)
            }
            .padding(.horizontal, 6)
            .frame(height: 68)
            .ffGlass(in: Capsule(style: .continuous), interactive: true)
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("FinFlow 主导航")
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
                    .font(.system(size: 18.5, weight: .semibold))
                    .foregroundStyle(isSelected ? FinFlowColor.brandInk : FinFlowColor.textSecondary)
                    .frame(height: 21)

                Text(tab.title)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? FinFlowColor.ink : FinFlowColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 46)
            .padding(.vertical, 4)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(FinFlowColor.tabSelection)
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(FinFlowColor.tabSelectionEdge, lineWidth: 0.8)
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 7, x: 0, y: 3)
                        .matchedGeometryEffect(id: "tab.selection", in: selectionNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(FFPressableStyle(pressedScale: 0.94, pressedOpacity: 0.9))
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var addSlot: some View {
        addButton
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var addButton: some View {
        if #available(iOS 26.0, *) {
            Button {
                FinFlowHaptics.medium()
                onAdd()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.glassProminent)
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
