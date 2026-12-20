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
        HStack(spacing: 10) {
            Button(action: onProfile) {
                Text(avatarInitial)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 38, height: 38)
                    .background(
                        Circle().fill(
                            LinearGradient(
                                colors: [FinFlowColor.navy, FinFlowColor.brand],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                    .overlay(
                        Circle().strokeBorder(Color.white.opacity(0.38), lineWidth: 0.8)
                    )
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(FFPressableStyle(pressedScale: 0.92))
            .accessibilityLabel("个人中心")

            VStack(alignment: .leading, spacing: 2) {
                Text("\(FinFlowFormat.greeting(for: now))，\(name)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(FinFlowColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                Text(FinFlowFormat.topBarDate(now))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(FinFlowColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            HStack(spacing: 0) {
                Button(action: onPulse) {
                    Image(systemName: "bell")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .frame(width: 44, height: 44)
                        .overlay(alignment: .topTrailing) {
                            if hasUpdates {
                                Circle()
                                    .fill(FinFlowColor.brand)
                                    .frame(width: 8, height: 8)
                                    .overlay(Circle().strokeBorder(FinFlowColor.surface, lineWidth: 1.5))
                                    .offset(x: -11, y: 10)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
                .accessibilityLabel(hasUpdates ? "财务动态，有新内容" : "财务动态")

                Button(action: onToggleAmounts) {
                    Image(systemName: hideAmounts ? "eye.slash" : "eye")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(FinFlowColor.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(FFPressableStyle(pressedScale: 0.90, pressedOpacity: 0.85))
                .accessibilityLabel(hideAmounts ? "显示金额" : "隐藏金额")
            }
        }
        .padding(.leading, 7)
        .padding(.trailing, 4)
        .frame(height: 58)
        .ffGlass(in: Capsule(style: .continuous), interactive: true)
    }
}
