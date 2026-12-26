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
}

struct FinFlowAuthSessionResponse: Codable {
    let account: FinFlowAuthAccount
    let lastAuthenticatedActivityAt: String?
    let lastEmailVerifiedAt: String?
    let expiresInDays: Int?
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
        case "code_expired": return "验证码已过期，请重新获取"
        case "challenge_not_found": return "验证码已失效，请重新获取"
        case "too_many_attempts": return "尝试次数过多，请重新获取验证码"
        case "email_unavailable", "email_send_failed": return "邮件服务暂不可用，请稍后重试"
        case "invalid_email": return "请输入有效的邮箱地址"
        case "session_expired", "unauthorized": return "登录已过期，请重新登录"
        case "rate_limited": return "操作过于频繁，请稍后再试"
        case "nickname_required", "invalid_nickname": return "昵称不能为空"
        case "invalid_birthday": return "请检查生日格式"
        case "invalid_timezone": return "时区无效"
        case "forbidden": return "没有权限执行此操作"
        default: return "操作失败，请稍后重试"
        }
    }

    var displayMessage: String {
        L10n.string(messageKey)
    }
}

// MARK: - Client

/// Thin client for the FinFlow authentication service. Every code is requested,
/// generated, stored and verified by the server; the client never creates one.
struct FinFlowAuthClient {
    let baseURL: URL?
    private let session: URLSession

    init(baseURL: URL? = FinFlowAuthClient.resolvedBaseURL()) {
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        self.session = URLSession(configuration: configuration)
    }

    var isConfigured: Bool { baseURL != nil }

    /// Resolution order: DEBUG environment, a launch-argument / local override,
    /// then the Info.plist value injected at build time.
    static func resolvedBaseURL() -> URL? {
        var candidates: [String] = []
        #if DEBUG
        if let value = ProcessInfo.processInfo.environment["FINFLOW_AUTH_BASE_URL"] {
            candidates.append(value)
        }
        #endif
        if let value = UserDefaults.standard.string(forKey: "finflow.authBaseURL") {
            candidates.append(value)
        }
        if let value = Bundle.main.object(forInfoDictionaryKey: "FinFlowAuthBaseURL") as? String {
            candidates.append(value)
        }
        for raw in candidates {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let url = URL(string: trimmed),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "https" || scheme == "http",
                  url.host != nil else { continue }
            return url
        }
        return nil
    }

    func requestCode(
        email: String,
        mode: FinFlowAuthEmailMode,
        nickname: String? = nil,
        token: String? = nil
    ) async throws -> FinFlowAuthRequestCodeResponse {
        var body: [String: Any] = [
            "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
            "mode": mode.rawValue
        ]
        if let nickname, !nickname.isEmpty {
            body["nickname"] = nickname
        }
        return try await send(
            path: "v1/auth/email/request",
            method: "POST",
            body: body,
            token: token
        )
    }

    func verifyCode(
        email: String,
        code: String,
        mode: FinFlowAuthEmailMode,
        token: String? = nil
    ) async throws -> FinFlowAuthVerifyResponse {
        try await send(
            path: "v1/auth/email/verify",
            method: "POST",
            body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "code": code,
                "mode": mode.rawValue
            ],
            token: token
        )
    }

    func restoreSession(token: String) async throws -> FinFlowAuthSessionResponse {
        try await send(path: "v1/auth/session", method: "GET", token: token)
    }

    func touchSession(token: String) async throws -> FinFlowAuthTouchResponse {
        try await send(path: "v1/auth/sessions/touch", method: "POST", token: token)
    }

    func signOut(token: String) async throws {
        let _: FinFlowAuthOKResponse = try await send(
            path: "v1/auth/signout",
            method: "POST",
            token: token
        )
    }

    func listSessions(token: String) async throws -> FinFlowAuthSessionsResponse {
        try await send(path: "v1/auth/sessions", method: "GET", token: token)
    }

    func revokeSession(token: String, id: String) async throws {
        let _: FinFlowAuthOKResponse = try await send(
            path: "v1/auth/sessions/\(id)",
            method: "DELETE",
            token: token
        )
    }

    func updateProfile(token: String, fields: [String: Any]) async throws -> FinFlowAuthAccount {
        struct Response: Codable {
            let account: FinFlowAuthAccount
        }
        let response: Response = try await send(
            path: "v1/me",
            method: "PATCH",
            body: fields,
            token: token
        )
        return response.account
    }

    // MARK: Transport

    private func send<Response: Decodable>(
        path: String,
        method: String,
        body: [String: Any]? = nil,
        token: String? = nil
    ) async throws -> Response {
        guard let baseURL else { throw FinFlowAuthError.notConfigured() }
        let trimmedPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw FinFlowAuthError.invalidResponse()
        }
        let basePath = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = "/" + (basePath.isEmpty ? "" : basePath + "/") + trimmedPath
        guard let url = components.url else {
            throw FinFlowAuthError.invalidResponse()
        }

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
        throw Self.error(from: data, status: http.statusCode)
    }

    private static func error(from data: Data, status: Int) -> FinFlowAuthError {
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
}
