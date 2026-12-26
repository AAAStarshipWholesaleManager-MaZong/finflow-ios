import CryptoKit
import Foundation
import Observation

/// Owns the trusted-device session. Login state and server tokens live in the
/// Keychain; SwiftData only holds financial data and profile presentation.
@Observable
@MainActor
final class FinFlowSession {
    private struct PersistedSession: Codable {
        var account: AccountSession
        var token: String?
    }

    private static let sessionKey = "finflow.session.v2"
    private static let localAccountKey = "finflow.localAccount.v1"
    private static let legacyAccountDefaultsKey = "finflow.localAccountRecord"
    private static let legacySignedInDefaultsKey = "finflow.localAccountSignedIn"
    private static let legacyGuestDefaultsKey = "finflow.guestMode"
    private static let hashRounds = 20_000

    private let defaults: UserDefaults
    private let authClient: FinFlowAuthClient
    private var persisted: PersistedSession?
    private var lastServerTouch = Date.distantPast
    private var touchInFlight = false

    private(set) var isSignedIn: Bool = false
    private(set) var authenticationState: FinFlowAuthenticationState = .signedOut
    private(set) var localAccount: FinFlowLocalAccountRecord?
    /// Guest browsing is a foreground-only choice; every cold launch starts at
    /// the authentication gate unless a trusted session exists.
    private(set) var hasChosenGuest: Bool = false

    var accountSession: AccountSession? { persisted?.account }
    var sessionToken: String? { persisted?.token }
    var isEmailAccount: Bool { persisted?.account.kind == .email && persisted?.token != nil }
    var isLocalAccountSession: Bool { persisted?.account.kind == .local }
    var hasLocalAccount: Bool { localAccount != nil }
    var email: String? { persisted?.account.email ?? localAccount?.email }
    var signedInEmail: String? { persisted?.account.email }
    var signedInNickname: String? { persisted?.account.nickname }
    var isAuthServiceConfigured: Bool { authClient.isConfigured }
    var emailVerified: Bool { persisted?.account.emailVerifiedAt != nil }
    var localAccountEmail: String? { localAccount?.email }

    init(defaults: UserDefaults = .standard, client: FinFlowAuthClient = FinFlowAuthClient()) {
        self.defaults = defaults
        self.authClient = client
        loadLocalAccount()
        restorePersistedSession()
    }

    // MARK: Session lifecycle

    private func loadLocalAccount() {
        if let data = FinFlowKeychain.data(forKey: Self.localAccountKey),
           let record = try? JSONDecoder().decode(FinFlowLocalAccountRecord.self, from: data) {
            localAccount = record
            return
        }
        // One-time migration from the older UserDefaults storage.
        if let data = defaults.data(forKey: Self.legacyAccountDefaultsKey),
           let record = try? JSONDecoder().decode(FinFlowLocalAccountRecord.self, from: data) {
            localAccount = record
            if let encoded = try? JSONEncoder().encode(record) {
                FinFlowKeychain.set(encoded, forKey: Self.localAccountKey)
            }
            defaults.removeObject(forKey: Self.legacyAccountDefaultsKey)
        }
    }

    private func restorePersistedSession() {
        if let data = FinFlowKeychain.data(forKey: Self.sessionKey),
           let loaded = try? JSONDecoder().decode(PersistedSession.self, from: data),
           !loaded.account.isExpired() {
            persisted = loaded
            markSignedIn()
        } else if let localAccount,
                  defaults.bool(forKey: Self.legacySignedInDefaultsKey) {
            // Migrate the legacy "signed in" flag into a Keychain-backed local
            // session so existing device users keep their ledger access.
            let now = Date()
            let account = AccountSession(
                accountID: localAccount.email,
                email: localAccount.email,
                nickname: Self.defaultNickname(for: localAccount.email),
                kind: .local,
                emailVerifiedAt: nil,
                lastAuthenticatedActivityAt: now,
                lastEmailVerifiedAt: nil,
                createdAt: localAccount.createdAt
            )
            persisted = PersistedSession(account: account, token: nil)
            persistSession()
            markSignedIn()
        }
        defaults.removeObject(forKey: Self.legacySignedInDefaultsKey)
        defaults.removeObject(forKey: Self.legacyGuestDefaultsKey)
    }

    /// Validates the Keychain session at launch. Email sessions are checked
    /// against the server; a network outage keeps the trusted local window,
    /// while a revoked or expired server session signs the user out at once.
    func restore() async -> FinFlowRestoreResult {
        guard var loaded = persisted else {
            return FinFlowRestoreResult(restored: false, validatedWithServer: false)
        }
        if loaded.account.isExpired() {
            clearSession()
            return FinFlowRestoreResult(restored: false, validatedWithServer: false)
        }
        let now = Date()
        switch loaded.account.kind {
        case .local:
            loaded.account.lastAuthenticatedActivityAt = now
            persisted = loaded
            persistSession()
            markSignedIn()
            return FinFlowRestoreResult(restored: true, validatedWithServer: false)
        case .email:
            guard let token = loaded.token, !token.isEmpty else {
                clearSession()
                return FinFlowRestoreResult(restored: false, validatedWithServer: false)
            }
            do {
                let response = try await authClient.restoreSession(token: token)
                loaded.account.email = response.account.email
                loaded.account.nickname = response.account.nickname
                loaded.account.lastAuthenticatedActivityAt = FinFlowISO8601.date(from: response.lastAuthenticatedActivityAt) ?? now
                loaded.account.lastEmailVerifiedAt = FinFlowISO8601.date(from: response.lastEmailVerifiedAt) ?? loaded.account.lastEmailVerifiedAt
                loaded.account.emailVerifiedAt = FinFlowISO8601.date(from: response.account.emailVerifiedAt) ?? loaded.account.emailVerifiedAt
                persisted = loaded
                persistSession()
                markSignedIn()
                return FinFlowRestoreResult(restored: true, validatedWithServer: true)
            } catch let error as FinFlowAuthError {
                if error.isUnauthorized {
                    clearSession()
                    return FinFlowRestoreResult(restored: false, validatedWithServer: true)
                }
                // Offline / not configured: continue within the trusted window.
                loaded.account.lastAuthenticatedActivityAt = now
                persisted = loaded
                persistSession()
                markSignedIn()
                return FinFlowRestoreResult(restored: true, validatedWithServer: false)
            } catch {
                loaded.account.lastAuthenticatedActivityAt = now
                persisted = loaded
                persistSession()
                markSignedIn()
                return FinFlowRestoreResult(restored: true, validatedWithServer: false)
            }
        }
    }

    /// Synchronous local touch used when the app leaves the foreground. It
    /// never writes past the seven-day inactivity window.
    func recordLocalActivity() {
        guard isSignedIn, var loaded = persisted else { return }
        if loaded.account.isExpired() {
            clearSession()
            return
        }
        loaded.account.lastAuthenticatedActivityAt = Date()
        persisted = loaded
        persistSession()
    }

    /// Records genuine authenticated activity. Local timestamps are written to
    /// the Keychain every time; server touches are throttled to once a minute
    /// and a rejected token immediately ends the local session.
    func recordActivity(forceServer: Bool = false) async {
        guard isSignedIn, var loaded = persisted else { return }
        if loaded.account.isExpired() {
            clearSession()
            return
        }
        let now = Date()
        loaded.account.lastAuthenticatedActivityAt = now
        persisted = loaded
        persistSession()

        guard let token = loaded.token, !token.isEmpty else { return }
        if !forceServer, now.timeIntervalSince(lastServerTouch) < 60 { return }
        if touchInFlight { return }
        touchInFlight = true
        defer { touchInFlight = false }
        do {
            let response = try await authClient.touchSession(token: token)
            lastServerTouch = now
            if let serverTime = FinFlowISO8601.date(from: response.lastAuthenticatedActivityAt),
               var current = persisted {
                current.account.lastAuthenticatedActivityAt = max(now, serverTime)
                persisted = current
                persistSession()
            }
        } catch let error as FinFlowAuthError {
            if error.isUnauthorized {
                clearSession()
            }
        } catch {
            // Network failures don't discard a still-valid trusted session.
        }
    }

    func continueAsGuest() {
        hasChosenGuest = true
    }

    func signOut() {
        let token = persisted?.token
        clearSession()
        hasChosenGuest = false
        if let token, !token.isEmpty {
            let client = authClient
            Task.detached {
                try? await client.signOut(token: token)
            }
        }
    }

    // MARK: Email authentication

    func requestEmailCode(
        email: String,
        mode: FinFlowAuthEmailMode,
        nickname: String? = nil
    ) async throws -> FinFlowAuthRequestCodeResponse {
        var token: String?
        if mode == .changeEmail || mode == .deleteAccount {
            guard let currentToken = persisted?.token, !currentToken.isEmpty else {
                throw FinFlowAuthError(code: "unauthorized", status: 401, detail: nil, retryAfter: nil)
            }
            token = currentToken
        }
        return try await authClient.requestCode(
            email: email,
            mode: mode,
            nickname: nickname,
            token: token
        )
    }

    @discardableResult
    func verifyEmailCode(
        email: String,
        code: String,
        mode: FinFlowAuthEmailMode
    ) async throws -> FinFlowEmailVerifyOutcome {
        var token: String?
        if mode == .changeEmail || mode == .deleteAccount {
            guard let currentToken = persisted?.token, !currentToken.isEmpty else {
                throw FinFlowAuthError(code: "unauthorized", status: 401, detail: nil, retryAfter: nil)
            }
            token = currentToken
        }
        let response = try await authClient.verifyCode(
            email: email,
            code: code,
            mode: mode,
            token: token
        )
        switch mode {
        case .signin, .signup:
            guard let newToken = response.token, let account = response.account else {
                throw FinFlowAuthError.invalidResponse()
            }
            let now = Date()
            let session = AccountSession(
                accountID: account.id,
                email: account.email,
                nickname: account.nickname,
                kind: .email,
                emailVerifiedAt: FinFlowISO8601.date(from: account.emailVerifiedAt) ?? now,
                lastAuthenticatedActivityAt: now,
                lastEmailVerifiedAt: FinFlowISO8601.date(from: account.emailVerifiedAt) ?? now,
                createdAt: FinFlowISO8601.date(from: account.createdAt) ?? now
            )
            persisted = PersistedSession(account: session, token: newToken)
            persistSession()
            markSignedIn()
            lastServerTouch = now
            return .signedIn(isNewUser: response.isNewUser ?? (mode == .signup))
        case .changeEmail:
            guard let account = response.account else {
                throw FinFlowAuthError.invalidResponse()
            }
            guard var current = persisted else {
                throw FinFlowAuthError(code: "unauthorized", status: 401, detail: nil, retryAfter: nil)
            }
            let now = Date()
            current.account.email = account.email
            current.account.emailVerifiedAt = now
            current.account.lastEmailVerifiedAt = now
            current.account.lastAuthenticatedActivityAt = now
            persisted = current
            persistSession()
            return .emailChanged
        case .deleteAccount:
            guard response.deleted == true else {
                throw FinFlowAuthError.invalidResponse()
            }
            clearSession()
            return .deleted
        }
    }

    // MARK: Local fallback account

    func registerLocal(email: String, password: String, confirmPassword: String) throws {
        guard localAccount == nil else { throw FinFlowLocalAccountError.alreadyRegistered }
        let normalizedEmail = Self.normalizedEmail(email)
        guard Self.isValidEmail(normalizedEmail) else { throw FinFlowLocalAccountError.invalidEmail }
        guard password.count >= 6 else { throw FinFlowLocalAccountError.weakPassword }
        guard password == confirmPassword else { throw FinFlowLocalAccountError.passwordMismatch }

        let salt = UUID().uuidString
        let record = FinFlowLocalAccountRecord(
            email: normalizedEmail,
            salt: salt,
            passwordHash: Self.hashPassword(password, salt: salt),
            createdAt: .now
        )
        localAccount = record
        persistLocalAccount()
        completeLocalSignIn(record)
    }

    func signInLocal(email: String, password: String) throws {
        guard let localAccount else { throw FinFlowLocalAccountError.missingAccount }
        let normalizedEmail = Self.normalizedEmail(email)
        guard normalizedEmail == localAccount.email,
              Self.hashPassword(password, salt: localAccount.salt) == localAccount.passwordHash else {
            throw FinFlowLocalAccountError.wrongCredentials
        }
        completeLocalSignIn(localAccount)
    }

    /// Local account only; an email account's session expiry always requires a
    /// fresh server-verified email code.
    func signInWithLocalBiometrics() throws {
        guard let localAccount else { throw FinFlowLocalAccountError.missingAccount }
        completeLocalSignIn(localAccount)
    }

    func deleteLocalAccount() {
        localAccount = nil
        FinFlowKeychain.remove(Self.localAccountKey)
        defaults.removeObject(forKey: Self.legacyAccountDefaultsKey)
        if persisted?.account.kind == .local {
            clearSession()
        }
        hasChosenGuest = false
    }

    func updateSessionNickname(_ nickname: String) {
        guard var current = persisted else { return }
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        current.account.nickname = trimmed
        persisted = current
        persistSession()
    }

    // MARK: Remote profile and sessions

    func updateRemoteProfile(fields: [String: Any]) async throws {
        guard let token = persisted?.token, !token.isEmpty else { return }
        let account = try await authClient.updateProfile(token: token, fields: fields)
        guard var current = persisted else { return }
        current.account.email = account.email
        current.account.nickname = account.nickname
        if let verified = FinFlowISO8601.date(from: account.emailVerifiedAt) {
            current.account.emailVerifiedAt = verified
        }
        persisted = current
        persistSession()
    }

    func fetchSessions() async throws -> [FinFlowAuthSessionInfo] {
        guard let token = persisted?.token, !token.isEmpty else {
            return []
        }
        let response = try await authClient.listSessions(token: token)
        return response.sessions
    }

    func revokeSession(id: String) async throws {
        guard let token = persisted?.token, !token.isEmpty else { return }
        try await authClient.revokeSession(token: token, id: id)
        if currentSessionID == id {
            clearSession()
        }
    }

    /// The server does not expose the token hash. The current row is identified
    /// by the `current` flag in the list rather than by comparing secrets.
    private(set) var currentSessionID: String?

    func rememberCurrentSession(id: String?) {
        currentSessionID = id
    }

    // MARK: Persistence

    private func completeLocalSignIn(_ record: FinFlowLocalAccountRecord) {
        let now = Date()
        let session = AccountSession(
            accountID: record.email,
            email: record.email,
            nickname: Self.defaultNickname(for: record.email),
            kind: .local,
            emailVerifiedAt: nil,
            lastAuthenticatedActivityAt: now,
            lastEmailVerifiedAt: nil,
            createdAt: now
        )
        persisted = PersistedSession(account: session, token: nil)
        persistSession()
        markSignedIn()
    }

    private func markSignedIn() {
        isSignedIn = true
        authenticationState = .signedIn
        hasChosenGuest = false
    }

    private func clearSession() {
        persisted = nil
        isSignedIn = false
        authenticationState = .signedOut
        currentSessionID = nil
        lastServerTouch = .distantPast
        FinFlowKeychain.remove(Self.sessionKey)
    }

    private func persistSession() {
        guard let persisted, let data = try? JSONEncoder().encode(persisted) else { return }
        FinFlowKeychain.set(data, forKey: Self.sessionKey)
    }

    private func persistLocalAccount() {
        guard let localAccount, let data = try? JSONEncoder().encode(localAccount) else { return }
        FinFlowKeychain.set(data, forKey: Self.localAccountKey)
    }

    private static func normalizedEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func defaultNickname(for email: String) -> String {
        let prefix = email.split(separator: "@").first.map(String.init) ?? ""
        return prefix.isEmpty ? "朋友" : prefix
    }

    private static func isValidEmail(_ email: String) -> Bool {
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1]
        return domain.contains(".") && !domain.hasPrefix(".") && !domain.hasSuffix(".")
    }

    private static func hashPassword(_ password: String, salt: String) -> String {
        var digest = Data((salt + ":" + password).utf8)
        for _ in 0..<hashRounds {
            digest = Data(SHA256.hash(data: digest))
        }
        return digest.base64EncodedString()
    }
}
