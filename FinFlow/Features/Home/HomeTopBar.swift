import SwiftUI

struct HomeTopBar: View {
    let name: String
    let avatarInitial: String
    let now: Date
    let hasUpdates: Bool
    let hideAmounts: Bool
    let onProfile: () -> Void
    let onPulse: () -> Void
    let onToggleAmounts: () -> Void

    var body: some View {
        HStack(spacing: FinFlowLayout.groupSpacing) {
            Button(action: onProfile) {
                Text(avatarInitial)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(FinFlowColor.surfaceMuted))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.92))
            .accessibilityLabel("个人中心")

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
        .frame(height: FinFlowLayout.topBarHeight)
    }
}
