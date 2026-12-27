import ActivityKit
import Foundation

/// Starts / updates the short-lived Live Activity feedback. The app can only
/// update a Live Activity while its process is active; background updates
/// would need APNs push tokens, so this implementation intentionally uses
/// local updates only and lets the activity expire through its stale date when
/// the app is suspended. No data is collected by the Live Activity.
@MainActor
enum FinFlowLiveActivityManager {
    static func report(
        title: String,
        subtitle: String,
        amountText: String,
        status: FinFlowActivityPhase
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let phase: FinFlowActivityPhase
        switch status {
        case .success: phase = .success
        case .pending: phase = .pending
        case .duplicate: phase = .duplicate
        }
        let state = FinFlowRecordActivityAttributes.ContentState(
            title: title,
            subtitle: subtitle,
            amountText: amountText,
            phase: phase
        )
        let staleDate = Date().addingTimeInterval(status == .pending ? 14 : 8)
        let existing = Activity<FinFlowRecordActivityAttributes>.activities
        if let current = existing.first {
            Task {
                await current.update(ActivityContent(state: state, staleDate: staleDate))
                for other in existing.dropFirst() {
                    await other.end(nil, dismissalPolicy: .immediate)
                }
                scheduleEnd(current, after: staleDate.timeIntervalSinceNow)
            }
            return
        }
        let attributes = FinFlowRecordActivityAttributes(sourceLabel: "FinFlow")
        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: staleDate),
                pushType: nil
            )
            scheduleEnd(activity, after: staleDate.timeIntervalSinceNow)
        } catch {
            // Live Activities may be disabled by the user or unavailable on the
            // device. Recording has already succeeded; feedback is optional.
        }
    }

    private static func scheduleEnd(
        _ activity: Activity<FinFlowRecordActivityAttributes>,
        after seconds: TimeInterval
    ) {
        let delay = max(3, min(seconds, 20))
        Task {
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            await activity.end(nil, dismissalPolicy: .after(Date().addingTimeInterval(1.5)))
        }
    }
}
