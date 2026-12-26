import LocalAuthentication
import Observation
import UIKit

/// App-wide biometric protection. Every prompt goes through LocalAuthentication
/// with `.deviceOwnerAuthentication`, so Face ID / Touch ID transparently falls
/// back to the device passcode when biometrics are unavailable. FinFlow never
/// reads or stores face data and never simulates a successful prompt.
@Observable
@MainActor
final class BiometricAuthService {
    static let enabledKey = "finflow.faceIDEnabled"

    private let defaults: UserDefaults

    private(set) var isEnabled: Bool
    private(set) var biometryType: LABiometryType = .none
    private(set) var isAvailable: Bool = false
    private(set) var hasBiometric: Bool = false
    private(set) var errorKey: String?
    private(set) var errorCode: LAError.Code?

    var label: String {
        switch biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        default: return "设备密码"
        }
    }

    /// Text used on the security settings row and launch prompts.
    var protectionTitle: String {
        switch biometryType {
        case .faceID: return L10n.string("Face ID 保护")
        case .touchID: return L10n.string("Touch ID 保护")
        default: return L10n.string("设备密码保护")
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.isEnabled = defaults.bool(forKey: Self.enabledKey)
        refreshAvailability()
    }

    func refreshAvailability() {
        let context = LAContext()
        var error: NSError?
        isAvailable = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        var biometricError: NSError?
        hasBiometric = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &biometricError)
        biometryType = hasBiometric ? context.biometryType : .none
    }

    /// Prompts with the system policy and persists protection only after a real
    /// successful evaluation.
    @discardableResult
    func enable() async -> Bool {
        errorKey = nil
        errorCode = nil
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            refreshAvailability()
            errorKey = Self.messageKey(for: error)
            errorCode = (error as? LAError)?.code
            return false
        }
        biometryType = context.biometryType == .none
            ? (context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) ? context.biometryType : .none)
            : context.biometryType
        let result = await Self.evaluate(
            context: context,
            policy: .deviceOwnerAuthentication,
            reason: L10n.string("验证以开启 FinFlow 保护")
        )
        guard result.success else {
            errorKey = Self.messageKey(for: result.error)
            errorCode = result.errorCode
            return false
        }
        isEnabled = true
        defaults.set(true, forKey: Self.enabledKey)
        return true
    }

    /// Used by the lock screen. Cancellation or failure leaves the app locked.
    func authenticate(reasonKey: String = "解锁 FinFlow") async -> Bool {
        errorKey = nil
        errorCode = nil
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            errorKey = Self.messageKey(for: error)
            errorCode = (error as? LAError)?.code
            return false
        }
        let result = await Self.evaluate(
            context: context,
            policy: .deviceOwnerAuthentication,
            reason: L10n.string(reasonKey)
        )
        if !result.success {
            errorKey = Self.messageKey(for: result.error)
            errorCode = result.errorCode
        }
        return result.success
    }

    /// Caller must have confirmed with a fresh authentication or account login.
    func disable() {
        isEnabled = false
        defaults.set(false, forKey: Self.enabledKey)
        errorKey = nil
        errorCode = nil
    }

    var needsSystemSettings: Bool {
        errorCode == .biometryNotEnrolled || errorCode == .biometryNotAvailable || errorCode == .passcodeNotSet
    }

    var errorMessage: String {
        guard let errorKey else { return "" }
        return L10n.string(errorKey)
    }

    static func messageKey(for error: Error?) -> String {
        guard let laError = error as? LAError else {
            return "验证失败，请重试"
        }
        switch laError.code {
        case .biometryNotEnrolled:
            return "请先在系统设置中启用 Face ID 并录入面容"
        case .biometryNotAvailable:
            return "此设备暂不支持面容识别"
        case .passcodeNotSet:
            return "请先设置设备密码"
        case .biometryLockout:
            return "面容识别已锁定，请使用设备密码"
        case .userCancel, .appCancel, .systemCancel:
            return "验证已取消"
        case .authenticationFailed:
            return "验证失败，请重试"
        default:
            return "验证失败，请重试"
        }
    }

    private static func evaluate(
        context: LAContext,
        policy: LAPolicy,
        reason: String
    ) async -> (success: Bool, error: Error?, errorCode: LAError.Code?) {
        await withCheckedContinuation { continuation in
            context.evaluatePolicy(policy, localizedReason: reason) { success, error in
                continuation.resume(
                    returning: (success, error, (error as? LAError)?.code)
                )
            }
        }
    }
}

/// Source-compatible name used by existing views and the environment injection.
typealias FinFlowBiometricAuth = BiometricAuthService
