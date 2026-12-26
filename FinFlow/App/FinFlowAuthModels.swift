import Foundation

enum FinFlowSessionKind: String, Codable {
    case local
    case email
}

/// How long a trusted-device session may stay idle before the user is asked to
/// verify their email again. Activity refreshes this timestamp.
enum FinFlowSessionPolicy {
    static let inactivityInterval: TimeInterval = 7 * 24 * 60 * 60
    static let resendCooldown: Int = 60
    static let codeLifetime: Int = 600
}

/// The account-facing part of the session. It is safe to expose to the UI and
/// deliberately contains no password or hash material.
struct AccountSession: Codable, Equatable {
    var accountID: String
    var email: String
    var nickname: String
    var kind: FinFlowSessionKind
    var emailVerifiedAt: Date?
    var lastAuthenticatedActivityAt: Date
    var lastEmailVerifiedAt: Date?
    var createdAt: Date

    var expiresAt: Date {
        lastAuthenticatedActivityAt.addingTimeInterval(FinFlowSessionPolicy.inactivityInterval)
    }

    func isExpired(now: Date = .now) -> Bool {
        now.timeIntervalSince(lastAuthenticatedActivityAt) > FinFlowSessionPolicy.inactivityInterval
    }
}

enum FinFlowAuthenticationState: String, Codable {
    case signedOut
    case signedIn
}

/// Local-only identity. The password is stored as a salted SHA-256 digest in
/// the Keychain; this is the legacy device account and never sent to a server.
struct FinFlowLocalAccountRecord: Codable {
    let email: String
    let salt: String
    let passwordHash: String
    let createdAt: Date
}

enum FinFlowLocalAccountError: Error {
    case invalidEmail
    case weakPassword
    case passwordMismatch
    case alreadyRegistered
    case missingAccount
    case wrongCredentials

    var messageKey: String {
        switch self {
        case .invalidEmail: "请输入有效的邮箱地址"
        case .weakPassword: "密码至少需要 6 位"
        case .passwordMismatch: "两次输入的密码不一致"
        case .alreadyRegistered: "本机账户已存在"
        case .missingAccount: "请先创建本机账户"
        case .wrongCredentials: "邮箱或密码不正确"
        }
    }
}

enum FinFlowAuthEmailMode: String, Codable {
    case signin
    case signup
    case changeEmail = "change_email"
    case deleteAccount = "delete_account"
}

enum FinFlowEmailVerifyOutcome {
    case signedIn(isNewUser: Bool)
    case emailChanged
    case deleted
}

struct FinFlowRestoreResult {
    let restored: Bool
    let validatedWithServer: Bool
}

enum FinFlowISO8601 {
    private static let withFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func date(from value: String?) -> Date? {
        guard let value else { return nil }
        return withFractional.date(from: value) ?? plain.date(from: value)
    }

    static func string(from date: Date) -> String {
        withFractional.string(from: date)
    }
}

enum FinFlowBirthday {
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func string(from date: Date) -> String {
        formatter.string(from: date)
    }

    static func date(from string: String) -> Date? {
        formatter.date(from: string)
    }
}
