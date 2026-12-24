import SwiftUI

struct HomeTopBar: View {
    let name: String
    let avatarInitial: String
    let now: Date
    let hasUpdates: Bool
    let hideAmounts: Bool
    let collapsed: Bool
    let onProfile: () -> Void
    let onPulse: () -> Void
    let onToggleAmounts: () -> Void

    var body: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Button(action: onProfile) {
                Text(avatarInitial)
                    .font(.system(size: collapsed ? 13 : 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: collapsed ? 30 : 36, height: collapsed ? 30 : 36)
                    .background(Circle().fill(FinFlowColor.surfaceMuted))
                    .frame(width: collapsed ? 36 : 44, height: collapsed ? 36 : 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.92))
            .accessibilityLabel("个人中心")

            if !collapsed {
                VStack(alignment: .leading, spacing: FinFlowLayout.microSpacing) {
                    Text("\(FinFlowFormat.greeting(for: now))，\(name)")
                        .font(FinFlowFont.strong)
                        .foregroundStyle(FinFlowColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Text(FinFlowFormat.topBarDate(now))
                        .font(FinFlowFont.caption)
                        .foregroundStyle(FinFlowColor.textSecondary)
                        .lineLimit(1)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Spacer(minLength: FinFlowLayout.microSpacing)

            HStack(spacing: 0) {
                Button(action: onPulse) {
                    Image(systemName: "bell")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(FinFlowColor.ink)
                        .frame(width: 44, height: 44)
                        .overlay(alignment: .topTrailing) {
                            if hasUpdates {
                                Circle()
                                    .fill(FinFlowColor.brandInk)
                                    .frame(width: 7, height: 7)
                                    .overlay(Circle().strokeBorder(FinFlowColor.background, lineWidth: 1.5))
                                    .offset(x: -11, y: 10)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
                .accessibilityLabel(hasUpdates ? "财务动态，有新内容" : "财务动态")

                Button(action: onToggleAmounts) {
                    Image(systemName: hideAmounts ? "eye.slash" : "eye")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(FinFlowColor.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
                .accessibilityLabel(hideAmounts ? "显示金额" : "隐藏金额")
            }
        }
        .frame(height: collapsed ? 38 : FinFlowLayout.topBarHeight)
        .animation(.easeInOut(duration: 0.22), value: collapsed)
    }
}
