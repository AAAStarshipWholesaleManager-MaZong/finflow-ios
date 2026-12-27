import Foundation

// MARK: - Wire models

struct FinFlowAuthAccount: Codable, Equatable {
    let id: String
    var email: String
    var nickname: String
    var emailVerifiedAt: String?
    var createdAt: String?
    var bio: String?
    var birthday: String?
    var country: String?
    var city: String?
    var timezone: String?
    var lastAuthenticatedActivityAt: String?
    /// The compact ledger summary stored in Supabase Auth metadata. It is used
    /// once to seed a new per-account local store; it is never read from another
    /// account's session.
    var ledger: FinFlowLedgerSnapshot?
    /// True once the account has a password set by FinFlow. Accounts created
    /// before password sign-in existed carry no flag and are guided to set one
    /// after their next code verification.
    var hasPassword: Bool? = nil
}

struct FinFlowAuthRequestCodeResponse: Codable {
    let ok: Bool?
    let resendAfter: Int?
    let expiresIn: Int?
}

struct FinFlowAuthVerifyResponse: Codable {
    let token: String?
    let account: FinFlowAuthAccount?
    let isNewUser: Bool?
    let ok: Bool?
    let deleted: Bool?
    let refreshToken: String?
    let accessTokenExpiresAt: Date?

    init(
        token: String? = nil,
        account: FinFlowAuthAccount? = nil,
        isNewUser: Bool? = nil,
        ok: Bool? = nil,
        deleted: Bool? = nil,
        refreshToken: String? = nil,
        accessTokenExpiresAt: Date? = nil
    ) {
        self.token = token
        self.account = account
        self.isNewUser = isNewUser
        self.ok = ok
        self.deleted = deleted
        self.refreshToken = refreshToken
        self.accessTokenExpiresAt = accessTokenExpiresAt
    }
}

struct FinFlowAuthSessionResponse: Codable {
    let account: FinFlowAuthAccount
    let lastAuthenticatedActivityAt: String?
    let lastEmailVerifiedAt: String?
    let expiresInDays: Int?
    let accessToken: String?
    let refreshToken: String?
    let accessTokenExpiresAt: Date?

    init(
        account: FinFlowAuthAccount,
        lastAuthenticatedActivityAt: String? = nil,
        lastEmailVerifiedAt: String? = nil,
        expiresInDays: Int? = nil,
        accessToken: String? = nil,
        refreshToken: String? = nil,
        accessTokenExpiresAt: Date? = nil
    ) {
        self.account = account
        self.lastAuthenticatedActivityAt = lastAuthenticatedActivityAt
        self.lastEmailVerifiedAt = lastEmailVerifiedAt
        self.expiresInDays = expiresInDays
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.accessTokenExpiresAt = accessTokenExpiresAt
    }
}

struct FinFlowAuthTouchResponse: Codable {
    let ok: Bool?
    let lastAuthenticatedActivityAt: String?
}

struct FinFlowAuthSessionInfo: Codable, Identifiable, Equatable {
    let id: String
    let createdAt: String?
    let lastAuthenticatedActivityAt: String?
    let lastSeenAt: String?
    let deviceName: String?
    let current: Bool?
}

struct FinFlowAuthSessionsResponse: Codable {
    let sessions: [FinFlowAuthSessionInfo]
}

struct FinFlowAuthOKResponse: Codable {
    let ok: Bool?
    let deleted: Bool?
}

// MARK: - Errors

struct FinFlowAuthError: Error {
    let code: String
    let status: Int
    let detail: String?
    let retryAfter: Int?

    static func notConfigured() -> FinFlowAuthError {
        FinFlowAuthError(code: "not_configured", status: 0, detail: nil, retryAfter: nil)
    }

    static func network() -> FinFlowAuthError {
        FinFlowAuthError(code: "network", status: 0, detail: nil, retryAfter: nil)
    }

    static func invalidResponse() -> FinFlowAuthError {
        FinFlowAuthError(code: "invalid_response", status: 0, detail: nil, retryAfter: nil)
    }

    static func unsupported() -> FinFlowAuthError {
        FinFlowAuthError(code: "not_supported", status: 0, detail: nil, retryAfter: nil)
    }

    var isUnauthorized: Bool {
        code == "unauthorized" || code == "session_expired" || status == 401
    }

    var isNotConfigured: Bool { code == "not_configured" }

    var isNetwork: Bool { code == "network" }

    var messageKey: String {
        switch code {
        case "not_configured": return "账号服务尚未配置"
        case "network": return "无法连接账号服务，请检查网络后重试"
        case "invalid_response": return "账号服务返回了无法识别的响应"
        case "account_not_found": return "该邮箱尚未注册"
        case "already_registered": return "该邮箱已注册，请直接登录"
        case "resend_cooldown": return "请稍后再重新发送验证码"
        case "invalid_code": return "验证码不正确"
        case "invalid_or_expired": return "验证码不正确或已过期"
        case "code_expired": return "验证码已过期，请重新获取"
        case "challenge_not_found": return "验证码已失效，请重新获取"
        case "too_many_attempts": return "尝试次数过多，请重新获取验证码"
        case "email_unavailable", "email_send_failed": return "邮件服务暂不可用，请稍后重试"
        case "email_login_disabled": return "邮件登录当前不可用"
        case "invalid_email": return "请输入有效的邮箱地址"
        case "session_expired", "unauthorized": return "登录已过期，请重新登录"
        case "rate_limited": return "操作过于频繁，请稍后再试"
        case "nickname_required", "invalid_nickname": return "昵称不能为空"
        case "invalid_birthday": return "请检查生日格式"
        case "invalid_timezone": return "时区无效"
        case "forbidden": return "没有权限执行此操作"
        case "signup_disabled": return "注册当前不可用"
        case "user_banned": return "账户已被停用"
        case "not_supported": return "当前账号服务不支持此操作"
        case "otp_disabled": return "该邮箱尚未注册"
        case "invalid_credentials": return "邮箱或密码不正确"
        case "email_not_confirmed": return "请先完成邮箱验证"
        case "password_not_set": return "该账户尚未设置密码，请使用验证码登录"
        case "password_signin_disabled": return "该账户暂不支持密码登录，请使用验证码登录"
        case "password_too_short": return "密码至少需要 8 位"
        case "password_too_long": return "密码过长"
        case "password_invalid": return "密码格式不正确"
        case "weak_password": return "密码强度不足，请换一个更复杂的密码"
        case "reauthentication_needed": return "请先验证当前密码"
        case "same_password": return "新密码不能与当前密码相同"
        case "too_many_attempts": return "尝试次数过多，请稍后再试"
        default: return "操作失败，请稍后重试"
        }
    }

    var displayMessage: String {
        L10n.string(messageKey)
    }
}

// MARK: - Provider

enum FinFlowAuthProvider: Equatable {
    case custom(baseURL: URL)
    case supabase(url: URL, key: String)

    var isSupabase: Bool {
        if case .supabase = self { return true }
        return false
    }
}

// MARK: - Supabase JSON helpers

private enum FinFlowJSONValue: Codable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: FinFlowJSONValue])
    case array([FinFlowJSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: FinFlowJSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([FinFlowJSONValue].self) {
            self = .array(value)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let value): return value
        case .number(let value): return String(value)
        case .bool(let value): return value ? "true" : "false"
        default: return nil
        }
    }
}

private struct FinFlowSupabaseUser: Decodable {
    let id: String
    let email: String?
    let userMetadata: [String: FinFlowJSONValue]?
    let emailConfirmedAt: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case email
        case userMetadata = "user_metadata"
        case emailConfirmedAt = "email_confirmed_at"
        case createdAt = "created_at"
    }

    var authAccount: FinFlowAuthAccount {
        let metadata = userMetadata ?? [:]
        let fallbackName = (email ?? "").split(separator: "@").first.map(String.init) ?? ""
        let nickname = metadata["nickname"]?.stringValue
            ?? metadata["display_name"]?.stringValue
            ?? metadata["full_name"]?.stringValue
            ?? fallbackName
        let birthday = metadata["birthday"]?.stringValue
        let timezone = metadata["timezone"]?.stringValue
        let ledger: FinFlowLedgerSnapshot? = {
            guard let value = metadata["finflow_ledger"],
                  let data = try? JSONEncoder().encode(value) else { return nil }
            return try? JSONDecoder().decode(FinFlowLedgerSnapshot.self, from: data)
        }()
        return FinFlowAuthAccount(
            id: id,
            email: email ?? "",
            nickname: nickname,
            emailVerifiedAt: emailConfirmedAt,
            createdAt: createdAt,
            bio: metadata["bio"]?.stringValue,
            birthday: (birthday?.isEmpty == true) ? nil : birthday,
            country: metadata["country"]?.stringValue,
            city: metadata["city"]?.stringValue,
            timezone: (timezone?.isEmpty == true) ? nil : timezone,
            lastAuthenticatedActivityAt: nil,
            ledger: ledger,
            hasPassword: metadata["finflow_password_set"]?.stringValue == "true"
        )
    }
}

private struct FinFlowSupabaseSession: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int?
    let expiresAt: Double?
    let user: FinFlowSupabaseUser

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
        case expiresAt = "expires_at"
        case user
    }

    var accessTokenExpiry: Date? {
        if let expiresAt {
            return Date(timeIntervalSince1970: expiresAt)
        }
        if let expiresIn {
            return Date().addingTimeInterval(TimeInterval(expiresIn))
        }
        return nil
    }
}

// MARK: - Client

/// Account-service client. The shipping app talks to Supabase Auth (the
/// user-supplied project) over its REST API. A self-hosted FinFlow auth server
/// remains available as a developer/CI override for end-to-end tests.
struct FinFlowAuthClient {
    let provider: FinFlowAuthProvider?
    private let session: URLSession

    init(provider: FinFlowAuthProvider? = FinFlowAuthClient.resolvedProvider()) {
        self.provider = provider
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        self.session = URLSession(configuration: configuration)
    }

    var isConfigured: Bool { provider != nil }
    var usesSupabase: Bool { provider?.isSupabase == true }

    /// Resolution order:
    /// 1. FINFLOW_AUTH_BASE_URL (environment) / finflow.authBaseURL (launch arg)
    ///    selects the self-hosted test server;
    /// 2. Supabase URL + publishable key from environment or Info.plist;
    /// 3. FinFlowAuthBaseURL from Info.plist.
    static func resolvedProvider() -> FinFlowAuthProvider? {
        let environment = ProcessInfo.processInfo.environment

        if let raw = environment["FINFLOW_AUTH_BASE_URL"],
           let url = validBaseURL(raw, allowHTTP: true) {
            return .custom(baseURL: url)
        }
        if let raw = UserDefaults.standard.string(forKey: "finflow.authBaseURL"),
           let url = validBaseURL(raw, allowHTTP: true) {
            return .custom(baseURL: url)
        }

        let envSupabaseURL = environment["FINFLOW_SUPABASE_URL"]
        let envSupabaseKey = environment["FINFLOW_SUPABASE_KEY"]
        if let rawURL = envSupabaseURL, let key = envSupabaseKey,
           let url = validBaseURL(rawURL, allowHTTP: false),
           !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .supabase(url: url, key: key.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        if let rawURL = Bundle.main.object(forInfoDictionaryKey: "FinFlowSupabaseURL") as? String,
           let key = Bundle.main.object(forInfoDictionaryKey: "FinFlowSupabasePublishableKey") as? String,
           let url = validBaseURL(rawURL, allowHTTP: false),
           !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .supabase(url: url, key: key.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        if let raw = Bundle.main.object(forInfoDictionaryKey: "FinFlowAuthBaseURL") as? String,
           let url = validBaseURL(raw, allowHTTP: true) {
            return .custom(baseURL: url)
        }
        return nil
    }

    private static func validBaseURL(_ raw: String, allowHTTP: Bool) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              url.host != nil else { return nil }
        if scheme == "https" { return url }
        if allowHTTP, scheme == "http" { return url }
        return nil
    }

    // MARK: Request code

    func requestCode(
        email: String,
        mode: FinFlowAuthEmailMode,
        nickname: String? = nil,
        token: String? = nil
    ) async throws -> FinFlowAuthRequestCodeResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        switch provider {
        case .custom(let baseURL):
            var body: [String: Any] = [
                "email": normalizedEmail,
                "mode": mode.rawValue
            ]
            if let nickname, !nickname.isEmpty {
                body["nickname"] = nickname
            }
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/email/request",
                method: "POST",
                body: body,
                token: token
            )

        case .supabase(let url, let key):
            switch mode {
            case .signup:
                return try await supabaseSignupRequest(
                    baseURL: url,
                    key: key,
                    email: normalizedEmail,
                    nickname: nickname
                )
            case .signin:
                do {
                    try await supabaseRequestOTP(
                        baseURL: url,
                        key: key,
                        email: normalizedEmail,
                        createUser: false,
                        metadata: nil
                    )
                } catch let error as FinFlowAuthError where error.code == "otp_disabled" {
                    throw FinFlowAuthError(
                        code: "account_not_found",
                        status: error.status,
                        detail: error.detail,
                        retryAfter: nil
                    )
                }
                return FinFlowAuthRequestCodeResponse(ok: true, resendAfter: 60, expiresIn: 600)
            case .changeEmail, .deleteAccount:
                throw FinFlowAuthError.unsupported()
            }
        }
    }

    private func supabaseSignupRequest(
        baseURL: URL,
        key: String,
        email: String,
        nickname: String?
    ) async throws -> FinFlowAuthRequestCodeResponse {
        // Probe with create_user=false first so an existing account is reported
        // instead of silently receiving a sign-in code from the registration flow.
        do {
            try await supabaseRequestOTP(
                baseURL: baseURL,
                key: key,
                email: email,
                createUser: false,
                metadata: nil
            )
            throw FinFlowAuthError(code: "already_registered", status: 409, detail: nil, retryAfter: nil)
        } catch let error as FinFlowAuthError {
            if error.code == "already_registered" { throw error }
            guard error.code == "otp_disabled" else { throw error }
        }

        // Unknown email: create_user=true creates the unconfirmed auth user and
        // sends Supabase's signup confirmation message. The account becomes
        // usable only after the server verifies the code below.
        let metadata: [String: Any] = ["nickname": nickname?.isEmpty == false ? nickname! : email]
        do {
            try await supabaseRequestOTP(
                baseURL: baseURL,
                key: key,
                email: email,
                createUser: true,
                metadata: metadata
            )
        } catch let error as FinFlowAuthError where error.code == "otp_disabled" {
            throw FinFlowAuthError(
                code: "signup_disabled",
                status: error.status,
                detail: error.detail,
                retryAfter: nil
            )
        }
        return FinFlowAuthRequestCodeResponse(ok: true, resendAfter: 60, expiresIn: 600)
    }

    private func supabaseRequestOTP(
        baseURL: URL,
        key: String,
        email: String,
        createUser: Bool,
        metadata: [String: Any]?
    ) async throws {
        var body: [String: Any] = [
            "email": email,
            "create_user": createUser
        ]
        if let metadata {
            body["data"] = metadata
        }
        _ = try await supabaseData(
            baseURL: baseURL,
            key: key,
            path: "auth/v1/otp",
            method: "POST",
            body: body,
            accessToken: nil
        )
    }

    // MARK: Password sign-in

    /// Password sign-in against Supabase's email/password grant. Accounts that
    /// were created before passwords existed have no password; Supabase reports
    /// that as invalid_credentials, which the UI presents as "use the code".
    func signInWithPassword(email: String, password: String) async throws -> FinFlowAuthVerifyResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch provider {
        case .custom(let baseURL):
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/password/signin",
                method: "POST",
                body: ["email": normalizedEmail, "password": password]
            )
        case .supabase(let url, let key):
            let data: Data
            do {
                data = try await supabaseData(
                    baseURL: url,
                    key: key,
                    path: "auth/v1/token",
                    method: "POST",
                    body: ["email": normalizedEmail, "password": password],
                    accessToken: nil,
                    queryItems: [URLQueryItem(name: "grant_type", value: "password")]
                )
            } catch let error as FinFlowAuthError
                where error.code == "unauthorized"
                || error.code == "session_expired"
                || error.code == "invalid_grant" {
                throw FinFlowAuthError(
                    code: "invalid_credentials",
                    status: error.status,
                    detail: error.detail,
                    retryAfter: nil
                )
            }
            let decoded: FinFlowSupabaseSession = try decodeSupabase(data)
            return FinFlowAuthVerifyResponse(
                token: decoded.accessToken,
                account: decoded.user.authAccount,
                isNewUser: false,
                ok: true,
                deleted: nil,
                refreshToken: decoded.refreshToken,
                accessTokenExpiresAt: decoded.accessTokenExpiry
            )
        }
    }

    /// Sets or changes the account password. Supabase requires a valid access
    /// token; for an account that already has a password, setPassword should be
    /// preceded by a fresh password sign-in or a code verification so the change
    /// is always explicitly authorised.
    func setPassword(token: String, password: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .custom(let baseURL):
            let _: FinFlowAuthOKResponse = try await sendCustom(
                baseURL: baseURL,
                path: "v1/me/password",
                method: "POST",
                body: ["password": password],
                token: token
            )
        case .supabase(let url, let key):
            _ = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/user",
                method: "PUT",
                body: ["password": password],
                accessToken: token
            )
        }
    }

    func verifyCurrentPassword(email: String, password: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch provider {
        case .custom(let baseURL):
            let _: FinFlowAuthOKResponse = try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/password/verify",
                method: "POST",
                body: ["email": normalizedEmail, "password": password],
                token: nil
            )
        case .supabase(let url, let key):
            do {
                _ = try await supabaseData(
                    baseURL: url,
                    key: key,
                    path: "auth/v1/token",
                    method: "POST",
                    body: ["email": normalizedEmail, "password": password],
                    accessToken: nil,
                    queryItems: [URLQueryItem(name: "grant_type", value: "password")]
                )
            } catch let error as FinFlowAuthError where error.code == "unauthorized" {
                throw FinFlowAuthError(code: "invalid_credentials", status: error.status, detail: nil, retryAfter: nil)
            }
        }
    }

    // MARK: Verify code

    func verifyCode(
        email: String,
        code: String,
        mode: FinFlowAuthEmailMode,
        token: String? = nil
    ) async throws -> FinFlowAuthVerifyResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        switch provider {
        case .custom(let baseURL):
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/email/verify",
                method: "POST",
                body: [
                    "email": normalizedEmail,
                    "code": code,
                    "mode": mode.rawValue
                ],
                token: token
            )

        case .supabase(let url, let key):
            guard mode == .signin || mode == .signup else {
                throw FinFlowAuthError.unsupported()
            }
            let data = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/verify",
                method: "POST",
                body: [
                    "type": "email",
                    "email": normalizedEmail,
                    "token": code
                ],
                accessToken: nil
            )
            let decoded: FinFlowSupabaseSession = try decodeSupabase(data)
            return FinFlowAuthVerifyResponse(
                token: decoded.accessToken,
                account: decoded.user.authAccount,
                isNewUser: mode == .signup,
                ok: true,
                deleted: nil,
                refreshToken: decoded.refreshToken,
                accessTokenExpiresAt: decoded.accessTokenExpiry
            )
        }
    }

    // MARK: Session

    func restoreSession(
        token: String,
        refreshToken: String? = nil,
        accessTokenExpiresAt: Date? = nil
    ) async throws -> FinFlowAuthSessionResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }

        switch provider {
        case .custom(let baseURL):
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/session",
                method: "GET",
                token: token
            )

        case .supabase(let url, let key):
            if let refreshToken, !refreshToken.isEmpty {
                let session = try await supabaseRefresh(
                    baseURL: url,
                    key: key,
                    refreshToken: refreshToken
                )
                return supabaseSessionResponse(session: session)
            }
            let data = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/user",
                method: "GET",
                accessToken: token
            )
            let user: FinFlowSupabaseUser = try decodeSupabase(data)
            return FinFlowAuthSessionResponse(
                account: user.authAccount,
                lastAuthenticatedActivityAt: Self.isoString(from: Date()),
                lastEmailVerifiedAt: user.emailConfirmedAt,
                expiresInDays: 7
            )
        }
    }

    private func supabaseRefresh(
        baseURL: URL,
        key: String,
        refreshToken: String
    ) async throws -> FinFlowSupabaseSession {
        let data = try await supabaseData(
            baseURL: baseURL,
            key: key,
            path: "auth/v1/token",
            method: "POST",
            body: ["refresh_token": refreshToken],
            accessToken: nil,
            queryItems: [URLQueryItem(name: "grant_type", value: "refresh_token")]
        )
        return try decodeSupabase(data)
    }

    private func supabaseSessionResponse(session: FinFlowSupabaseSession) -> FinFlowAuthSessionResponse {
        let now = Date()
        return FinFlowAuthSessionResponse(
            account: session.user.authAccount,
            lastAuthenticatedActivityAt: Self.isoString(from: now),
            lastEmailVerifiedAt: session.user.emailConfirmedAt,
            expiresInDays: 7,
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
            accessTokenExpiresAt: session.accessTokenExpiry ?? now.addingTimeInterval(3600)
        )
    }

    func touchSession(token: String) async throws -> FinFlowAuthTouchResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .custom(let baseURL):
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/sessions/touch",
                method: "POST",
                token: token
            )
        case .supabase:
            // Supabase Auth has no per-request touch endpoint; the 7-day
            // inactivity window is enforced locally and the refresh token is
            // validated on every launch.
            return FinFlowAuthTouchResponse(ok: true, lastAuthenticatedActivityAt: nil)
        }
    }

    func signOut(token: String, refreshToken: String? = nil) async throws {
        guard let provider else { return }
        switch provider {
        case .custom(let baseURL):
            let _: FinFlowAuthOKResponse = try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/signout",
                method: "POST",
                token: token
            )
        case .supabase(let url, let key):
            do {
                try await supabaseLogout(baseURL: url, key: key, accessToken: token)
            } catch let error as FinFlowAuthError where error.isUnauthorized {
                if let refreshToken, !refreshToken.isEmpty {
                    let refreshed = try await supabaseRefresh(baseURL: url, key: key, refreshToken: refreshToken)
                    try await supabaseLogout(baseURL: url, key: key, accessToken: refreshed.accessToken)
                } else {
                    throw error
                }
            }
        }
    }

    private func supabaseLogout(baseURL: URL, key: String, accessToken: String) async throws {
        _ = try await supabaseData(
            baseURL: baseURL,
            key: key,
            path: "auth/v1/logout",
            method: "POST",
            accessToken: accessToken
        )
    }

    /// Revokes all other Supabase sessions for this user (scope=others).
    func revokeOtherSessions(token: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .supabase(let url, let key):
            _ = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/logout",
                method: "POST",
                accessToken: token,
                queryItems: [URLQueryItem(name: "scope", value: "others")]
            )
        case .custom:
            throw FinFlowAuthError.unsupported()
        }
    }

    func listSessions(token: String) async throws -> FinFlowAuthSessionsResponse {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .custom(let baseURL):
            return try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/sessions",
                method: "GET",
                token: token
            )
        case .supabase:
            return FinFlowAuthSessionsResponse(sessions: [])
        }
    }

    func revokeSession(token: String, id: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .custom(let baseURL):
            let _: FinFlowAuthOKResponse = try await sendCustom(
                baseURL: baseURL,
                path: "v1/auth/sessions/\(id)",
                method: "DELETE",
                token: token
            )
        case .supabase:
            throw FinFlowAuthError.unsupported()
        }
    }

    // MARK: Profile, email change, deletion

    func updateProfile(token: String, fields: [String: Any]) async throws -> FinFlowAuthAccount {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .custom(let baseURL):
            struct Response: Codable {
                let account: FinFlowAuthAccount
            }
            let response: Response = try await sendCustom(
                baseURL: baseURL,
                path: "v1/me",
                method: "PATCH",
                body: fields,
                token: token
            )
            return response.account

        case .supabase(let url, let key):
            var payload: [String: Any] = fields
            for (key, value) in payload where value is NSNull {
                payload[key] = ""
            }
            let data = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/user",
                method: "PUT",
                body: ["data": payload],
                accessToken: token
            )
            let user: FinFlowSupabaseUser = try decodeSupabase(data)
            return user.authAccount
        }
    }

    func requestEmailChangeSupabase(newEmail: String, token: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .supabase(let url, let key):
            _ = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/user",
                method: "PUT",
                body: ["email": newEmail],
                accessToken: token
            )
        case .custom:
            throw FinFlowAuthError.unsupported()
        }
    }

    func deleteSupabaseAccount(token: String) async throws {
        guard let provider else { throw FinFlowAuthError.notConfigured() }
        switch provider {
        case .supabase(let url, let key):
            _ = try await supabaseData(
                baseURL: url,
                key: key,
                path: "auth/v1/user",
                method: "DELETE",
                accessToken: token
            )
        case .custom:
            throw FinFlowAuthError.unsupported()
        }
    }

    // MARK: Custom transport

    private func sendCustom<Response: Decodable>(
        baseURL: URL,
        path: String,
        method: String,
        body: [String: Any]? = nil,
        token: String? = nil
    ) async throws -> Response {
        let url = try Self.url(baseURL: baseURL, path: path, queryItems: [])
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("FinFlow-iOS", forHTTPHeaderField: "X-FinFlow-Client")
        request.setValue("FinFlow-iOS/1.0 (CFNetwork)", forHTTPHeaderField: "User-Agent")
        if let token, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw FinFlowAuthError.network()
        }
        guard let http = response as? HTTPURLResponse else {
            throw FinFlowAuthError.invalidResponse()
        }
        if (200..<300).contains(http.statusCode) {
            do {
                return try JSONDecoder().decode(Response.self, from: data)
            } catch {
                throw FinFlowAuthError.invalidResponse()
            }
        }
        throw Self.customError(from: data, status: http.statusCode)
    }

    private static func customError(from data: Data, status: Int) -> FinFlowAuthError {
        struct Envelope: Decodable {
            struct Detail: Decodable {
                let code: String?
                let message: String?
                let retryAfter: Int?
                let retry_after: Int?
            }
            let error: Detail?
        }
        let decoded = try? JSONDecoder().decode(Envelope.self, from: data)
        let detail = decoded?.error
        return FinFlowAuthError(
            code: detail?.code ?? (status == 401 ? "unauthorized" : "request_failed"),
            status: status,
            detail: detail?.message,
            retryAfter: detail?.retryAfter ?? detail?.retry_after
        )
    }

    // MARK: Supabase transport

    private func supabaseData(
        baseURL: URL,
        key: String,
        path: String,
        method: String,
        body: [String: Any]? = nil,
        accessToken: String? = nil,
        queryItems: [URLQueryItem] = []
    ) async throws -> Data {
        let url = try Self.url(baseURL: baseURL, path: path, queryItems: queryItems)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("FinFlow-iOS", forHTTPHeaderField: "X-FinFlow-Client")
        request.setValue("FinFlow-iOS/1.0 (CFNetwork)", forHTTPHeaderField: "User-Agent")
        if let accessToken, !accessToken.isEmpty {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body, options: [])
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw FinFlowAuthError.network()
        }
        guard let http = response as? HTTPURLResponse else {
            throw FinFlowAuthError.invalidResponse()
        }
        if (200..<300).contains(http.statusCode) {
            return data
        }
        throw Self.supabaseError(from: data, status: http.statusCode)
    }

    private static func supabaseError(from data: Data, status: Int) -> FinFlowAuthError {
        struct Envelope: Decodable {
            let code: Int?
            let errorCode: String?
            let msg: String?
            let message: String?
            let error: String?
            let errorDescription: String?

            enum CodingKeys: String, CodingKey {
                case code
                case errorCode = "error_code"
                case msg
                case message
                case error
                case errorDescription = "error_description"
            }
        }
        let envelope = try? JSONDecoder().decode(Envelope.self, from: data)
        let rawCode = envelope?.errorCode
            ?? envelope?.error
            ?? (status == 429 ? "rate_limited" : (status == 401 ? "unauthorized" : "request_failed"))
        let detail = envelope?.msg ?? envelope?.message ?? envelope?.errorDescription

        let code: String
        var retryAfter: Int?
        switch rawCode {
        case "otp_expired":
            code = "invalid_or_expired"
        case "invalid_otp", "invalid_token":
            code = "invalid_code"
        case "over_email_send_rate_limit", "over_request_rate_limit", "rate_limit_exceeded":
            code = "rate_limited"
            retryAfter = 60
        case "email_address_invalid":
            code = "invalid_email"
        case "validation_failed":
            code = (detail?.localizedCaseInsensitiveContains("email") == true)
                ? "invalid_email"
                : "request_failed"
        case "user_not_found":
            code = "account_not_found"
        case "user_already_exists", "email_exists":
            code = "already_registered"
        case "email_provider_disabled":
            code = "email_login_disabled"
        case "signup_disabled":
            code = "signup_disabled"
        case "user_banned":
            code = "user_banned"
        case "invalid_grant", "refresh_token_not_found", "refresh_token_already_used", "session_not_found":
            code = "session_expired"
        case "bad_jwt", "no_authorization":
            code = "unauthorized"
        case "otp_disabled", "not_supported", "password_not_set":
            code = rawCode
        case "invalid_credentials", "invalid_login_credentials":
            code = "invalid_credentials"
        case "weak_password":
            code = "weak_password"
        case "same_password":
            code = "same_password"
        case "reauthentication_needed":
            code = "reauthentication_needed"
        case "email_not_confirmed":
            code = "email_not_confirmed"
        default:
            if status == 401 { code = "unauthorized" }
            else if status == 429 { code = "rate_limited"; retryAfter = 60 }
            else { code = rawCode }
        }
        return FinFlowAuthError(code: code, status: status, detail: detail, retryAfter: retryAfter)
    }

    private func decodeSupabase<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw FinFlowAuthError.invalidResponse()
        }
    }

    private static func url(baseURL: URL, path: String, queryItems: [URLQueryItem]) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw FinFlowAuthError.invalidResponse()
        }
        let basePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let trimmedPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = "/" + (basePath.isEmpty ? "" : basePath + "/") + trimmedPath
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else { throw FinFlowAuthError.invalidResponse() }
        return url
    }

    private static func isoString(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}
