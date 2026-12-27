import ActivityKit
import SwiftUI
import WidgetKit

/// Dynamic Island / lock screen feedback for automatic recording. Local
/// updates are driven by the app process; without an APNs backend a Live
/// Activity started while the app is backgrounded falls back to the last state
/// and expires via its stale date. See `FinFlowLiveActivityManager`.
struct FinFlowLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FinFlowRecordActivityAttributes.self) { context in
            lockScreenView(context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    phaseIcon(context.state.phase)
                        .font(.system(size: 20, weight: .semibold))
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.amountText)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(context.state.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                phaseIcon(context.state.phase)
                    .foregroundStyle(phaseColor(context.state.phase))
            } compactTrailing: {
                Text(context.state.amountText)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            } minimal: {
                phaseIcon(context.state.phase)
                    .foregroundStyle(phaseColor(context.state.phase))
            }
            .keylineTint(phaseColor(context.state.phase))
        }
    }

    private func lockScreenView(_ context: ActivityViewContext<FinFlowRecordActivityAttributes>) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(phaseColor(context.state.phase).opacity(0.18))
                phaseIcon(context.state.phase)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(phaseColor(context.state.phase))
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(context.state.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Text(context.state.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Text(context.state.amountText)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .activityBackgroundTint(Color(hex: 0x0B1220).opacity(0.94))
        .activitySystemActionForegroundColor(.white)
    }

    @ViewBuilder
    private func phaseIcon(_ phase: FinFlowActivityPhase) -> some View {
        switch phase {
        case .success:
            Image(systemName: "checkmark.circle.fill")
        case .pending:
            Image(systemName: "exclamationmark.circle.fill")
        case .duplicate:
            Image(systemName: "arrow.clockwise.circle.fill")
        }
    }

    private func phaseColor(_ phase: FinFlowActivityPhase) -> Color {
        switch phase {
        case .success: Color(hex: 0x6FA8FF)
        case .pending: Color(hex: 0xFFB85C)
        case .duplicate: Color(hex: 0x9BAABD)
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
