import { AUTH_POLICY } from './policy.js';
import { HttpError, forbidden, unauthorized } from './errors.js';
import { EmailDeliveryError } from './email.js';
import {
  generateAccountId,
  generateOtp,
  generateSessionId,
  generateSessionToken,
  hashOtp,
  hashToken,
  verifyOtpHash,
} from './security.js';
import {
  isValidMode,
  normalizeDeviceName,
  normalizeEmail,
  normalizeNickname,
  nicknameError,
  validateProfilePatch,
} from './validation.js';

const AUTH_MODES = new Set(['change_email', 'delete_account']);
const ISO_CODE_RE = /^\d{6}$/;

function iso(ms) {
  return new Date(ms).toISOString();
}

function timestamp(value) {
  const ms = Date.parse(value);
  return Number.isFinite(ms) ? ms : Number.NaN;
}

function challengeKey(email, mode) {
  return `${mode}\0${email}`;
}

function isAuthMode(mode) {
  return AUTH_MODES.has(mode);
}

function sessionIsActive(session, nowMs, sessionTtlMs) {
  if (!session || session.revokedAt) return false;
  const lastActivity = timestamp(session.lastAuthenticatedActivityAt);
  return Number.isFinite(lastActivity) && nowMs - lastActivity <= sessionTtlMs;
}

function sanitizeUserAgent(value) {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed.slice(0, 512) : null;
}

/** Shape an internal account record for API responses. */
export function publicAccount(account) {
  return {
    id: account.id,
    email: account.email,
    nickname: account.nickname,
    emailVerifiedAt: account.emailVerifiedAt ?? null,
    lastEmailVerifiedAt: account.lastEmailVerifiedAt ?? account.emailVerifiedAt ?? null,
    createdAt: account.createdAt ?? null,
    lastAuthenticatedActivityAt: account.lastAuthenticatedActivityAt ?? null,
    bio: account.bio ?? '',
    birthday: account.birthday ?? null,
    country: account.country ?? '',
    city: account.city ?? '',
    timezone: account.timezone ?? null,
  };
}

function createSessionRecord(draft, account, { tokenHash, deviceName, userAgent, nowIso }) {
  let id;
  do {
    id = generateSessionId();
  } while (draft.sessions.some((session) => session.id === id));

  const session = {
    id,
    tokenHash,
    accountID: account.id,
    createdAt: nowIso,
    lastAuthenticatedActivityAt: nowIso,
    lastSeenAt: nowIso,
    deviceName: deviceName ?? null,
    userAgent: userAgent ?? null,
    revokedAt: null,
  };
  draft.sessions.push(session);
  return session;
}

function accountNotFound() {
  return new HttpError(404, 'account_not_found', 'No account is registered with this email address.');
}

function alreadyRegistered() {
  return new HttpError(409, 'already_registered', 'An account already exists for this email address.');
}

function invalidEmail() {
  return new HttpError(400, 'invalid_email', 'Enter a valid email address.');
}

function invalidMode() {
  return new HttpError(400, 'invalid_mode', 'Unsupported verification mode.');
}

function codeExpired() {
  return new HttpError(410, 'code_expired', 'The verification code has expired. Request a new code.');
}

function tooManyAttempts() {
  return new HttpError(429, 'too_many_attempts', 'Too many incorrect attempts. Request a new code.');
}

export class AuthService {
  constructor({ store, config, emailSender, rateLimiter, now = () => Date.now(), logger = console }) {
    this.store = store;
    this.config = config;
    this.emailSender = emailSender;
    this.rateLimiter = rateLimiter;
    this.now = now;
    this.logger = logger;
    this._inflight = new Map();
  }

  cleanup() {
    return this.store.cleanup(this.now(), {
      sessionTtlMs: this.config.sessionTtlMs,
      retentionMs: AUTH_POLICY.cleanupRetentionMs,
    });
  }

  // MARK: Authentication

  /**
   * Resolve a bearer token to an active session and account. Sliding activity
   * is persisted at most once per minute unless `forceTouch` is requested.
   */
  async authenticateToken(token, { forceTouch = false, nowMs = this.now() } = {}) {
    if (typeof token !== 'string' || token.length === 0 || token.length > 512) {
      throw unauthorized();
    }
    const tokenHash = hashToken(token);
    const state = this.store.read();
    const session = state.sessions.find((candidate) => candidate.tokenHash === tokenHash);
    if (!session || session.revokedAt) throw unauthorized();

    const account = state.accounts.find((candidate) => candidate.id === session.accountID);
    if (!account) throw unauthorized();

    const lastActivity = timestamp(session.lastAuthenticatedActivityAt);
    if (!Number.isFinite(lastActivity) || nowMs - lastActivity > this.config.sessionTtlMs) {
      throw unauthorized('session_expired');
    }

    const shouldTouch =
      forceTouch || nowMs - lastActivity >= AUTH_POLICY.activityTouchIntervalMs;
    if (!shouldTouch) {
      return { session, account, tokenHash, nowMs };
    }

    return this.store.transaction((draft) => {
      const currentSession = draft.sessions.find((candidate) => candidate.tokenHash === tokenHash);
      if (!currentSession || currentSession.revokedAt) throw unauthorized();

      const currentAccount = draft.accounts.find(
        (candidate) => candidate.id === currentSession.accountID,
      );
      if (!currentAccount) throw unauthorized();

      const currentLastActivity = timestamp(currentSession.lastAuthenticatedActivityAt);
      if (
        !Number.isFinite(currentLastActivity) ||
        nowMs - currentLastActivity > this.config.sessionTtlMs
      ) {
        throw unauthorized('session_expired');
      }

      const stamp = iso(nowMs);
      currentSession.lastAuthenticatedActivityAt = stamp;
      currentSession.lastSeenAt = stamp;
      currentAccount.lastAuthenticatedActivityAt = stamp;
      return {
        session: currentSession,
        account: currentAccount,
        tokenHash,
        nowMs,
      };
    });
  }

  async getSession(token) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: true, nowMs });
    return {
      account: publicAccount(auth.account),
      lastAuthenticatedActivityAt: auth.session.lastAuthenticatedActivityAt,
      lastEmailVerifiedAt:
        auth.account.lastEmailVerifiedAt ?? auth.account.emailVerifiedAt ?? null,
      expiresInDays: AUTH_POLICY.sessionExpiresInDays,
    };
  }

  async touchSession(token) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: true, nowMs });
    return {
      ok: true,
      lastAuthenticatedActivityAt: auth.session.lastAuthenticatedActivityAt,
    };
  }

  async signOut(token) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    await this.store.transaction((draft) => {
      const session = draft.sessions.find((candidate) => candidate.tokenHash === auth.tokenHash);
      if (!session || session.revokedAt) throw unauthorized();
      session.revokedAt = iso(nowMs);
    });
    return { ok: true };
  }

  async listSessions(token) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    const state = this.store.read();
    const sessions = state.sessions
      .filter(
        (session) =>
          session.accountID === auth.account.id &&
          sessionIsActive(session, nowMs, this.config.sessionTtlMs),
      )
      .sort((a, b) => {
        const difference = timestamp(b.createdAt) - timestamp(a.createdAt);
        if (Number.isFinite(difference) && difference !== 0) return difference;
        return String(a.id).localeCompare(String(b.id));
      })
      .map((session) => ({
        id: session.id,
        createdAt: session.createdAt,
        lastAuthenticatedActivityAt: session.lastAuthenticatedActivityAt,
        lastSeenAt: session.lastSeenAt,
        deviceName: session.deviceName ?? null,
        current: session.id === auth.session.id,
        revoked: false,
      }));
    return { sessions };
  }

  async revokeSession(token, id) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    if (typeof id !== 'string' || id.length === 0 || id.length > 100) {
      throw new HttpError(404, 'session_not_found', 'Session not found.');
    }

    await this.store.transaction((draft) => {
      const session = draft.sessions.find(
        (candidate) => candidate.id === id && candidate.accountID === auth.account.id,
      );
      if (!session || !sessionIsActive(session, nowMs, this.config.sessionTtlMs)) {
        throw new HttpError(404, 'session_not_found', 'Session not found.');
      }
      session.revokedAt = iso(nowMs);
    });
    return { ok: true };
  }

  // MARK: Profile

  async getMe(token) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    return { account: publicAccount(auth.account) };
  }

  async updateMe(token, body) {
    const nowMs = this.now();
    const auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    const updates = validateProfilePatch(body);
    if (Object.keys(updates).length === 0) {
      return { account: publicAccount(auth.account) };
    }

    return this.store.transaction((draft) => {
      const account = draft.accounts.find((candidate) => candidate.id === auth.account.id);
      if (!account) throw unauthorized();
      Object.assign(account, updates);
      return { account: publicAccount(account) };
    });
  }

  // MARK: Email verification requests

  async _invalidateChallenge(email, mode) {
    const state = this.store.read();
    if (!state.challenges.some((challenge) => challenge.email === email && challenge.mode === mode)) {
      return;
    }
    await this.store.transaction((draft) => {
      draft.challenges = draft.challenges.filter(
        (challenge) => !(challenge.email === email && challenge.mode === mode),
      );
    });
  }

  _releaseReservation(key, reservation) {
    if (this._inflight.get(key) === reservation) this._inflight.delete(key);
  }

  async requestEmailCode(input, { ip, token }) {
    const mode = input.mode;
    if (!isValidMode(mode)) throw invalidMode();
    const nowMs = this.now();

    // Authenticate before doing other work for the modes that require it.
    let auth = null;
    if (isAuthMode(mode)) {
      if (!token) throw unauthorized();
      auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    }

    const email = normalizeEmail(input.email);
    if (!email) throw invalidEmail();

    const state = this.store.read();
    let account = null;
    if (auth) {
      account = state.accounts.find((candidate) => candidate.id === auth.account.id);
      if (!account) throw unauthorized();
    }

    if (mode === 'signin') {
      if (!state.accounts.some((candidate) => candidate.email === email)) {
        throw accountNotFound();
      }
    } else if (mode === 'signup') {
      if (state.accounts.some((candidate) => candidate.email === email)) {
        throw alreadyRegistered();
      }
    } else if (mode === 'change_email') {
      // A new email must not belong to any account, including this one.
      if (state.accounts.some((candidate) => candidate.email === email)) {
        throw alreadyRegistered();
      }
    } else if (mode === 'delete_account') {
      if (email !== account.email) {
        throw new HttpError(
          400,
          'email_mismatch',
          'The email address does not match the current account email.',
        );
      }
    }

    let nickname = null;
    if (mode === 'signup') {
      const nicknameResult = normalizeNickname(input.nickname);
      if (!nicknameResult.ok) throw nicknameError(nicknameResult.reason);
      nickname = nicknameResult.value;
    }

    if (this.emailSender.channel === 'unavailable') {
      // No provider means no usable challenge for this key, including any old one.
      await this._invalidateChallenge(email, mode);
      throw new HttpError(
        503,
        'email_unavailable',
        'Email delivery is not configured on this server.',
      );
    }

    const key = challengeKey(email, mode);
    const existing = state.challenges.find(
      (challenge) => challenge.email === email && challenge.mode === mode,
    );
    const inflight = this._inflight.get(key);
    const lastSentMs = existing ? timestamp(existing.lastSentAt) : Number.NaN;
    const referenceMs = Math.max(
      Number.isFinite(lastSentMs) ? lastSentMs : 0,
      inflight ? inflight.startedAt : 0,
    );
    if (this.config.resendCooldownMs > 0 && referenceMs > 0) {
      const remainingMs = referenceMs + this.config.resendCooldownMs - nowMs;
      if (remainingMs > 0) {
        throw new HttpError(
          429,
          'resend_cooldown',
          'Please wait before requesting another code.',
          { retryAfter: Math.max(1, Math.ceil(remainingMs / 1000)) },
        );
      }
    }

    const rateLimit = this.rateLimiter.consume(ip || 'unknown', nowMs);
    if (!rateLimit.allowed) {
      throw new HttpError(
        429,
        'rate_limited',
        'Too many verification code requests. Please try again later.',
        { retryAfter: rateLimit.retryAfter },
      );
    }

    // Synchronous reservation closes the race between two concurrent requests
    // for the same email+mode without holding the store lock over the network.
    const reservation = { startedAt: nowMs };
    this._inflight.set(key, reservation);

    try {
      const code = generateOtp();
      const codeHash = hashOtp(this.config.authSecret, { email, mode, code });

      try {
        await this.emailSender.sendOtp({ to: email, mode, code, nowMs });
      } catch (error) {
        await this._invalidateChallenge(email, mode).catch((cleanupError) => {
          this.logger?.error?.('[finflow-auth] Could not invalidate a failed email challenge.', cleanupError);
        });
        if (error instanceof EmailDeliveryError) {
          const isUnavailable = error.code === 'email_unavailable';
          throw new HttpError(
            503,
            isUnavailable ? 'email_unavailable' : 'email_send_failed',
            isUnavailable
              ? 'Email delivery is not configured on this server.'
              : 'The verification email could not be sent. Please try again.',
          );
        }
        throw error;
      }

      const commitNow = this.now();
      const challenge = {
        email,
        mode,
        codeHash,
        expiresAt: iso(commitNow + this.config.codeTtlMs),
        createdAt: iso(commitNow),
        attempts: 0,
        accountID: account ? account.id : null,
        nickname,
        lastSentAt: iso(commitNow),
        consumed: false,
        consumedAt: null,
      };

      await this.store.transaction((draft) => {
        // A successful request replaces any prior challenge for the key.
        draft.challenges = draft.challenges.filter(
          (candidate) => !(candidate.email === email && candidate.mode === mode),
        );
        draft.challenges.push(challenge);
      });
    } finally {
      this._releaseReservation(key, reservation);
    }

    return {
      ok: true,
      resendAfter: AUTH_POLICY.resendAfterSeconds,
      expiresIn: AUTH_POLICY.codeExpiresInSeconds,
    };
  }

  // MARK: Email verification

  async verifyEmailCode(input, { token, userAgent }) {
    const mode = input.mode;
    if (!isValidMode(mode)) throw invalidMode();
    const nowMs = this.now();

    let auth = null;
    if (isAuthMode(mode)) {
      if (!token) throw unauthorized();
      auth = await this.authenticateToken(token, { forceTouch: false, nowMs });
    }

    const email = normalizeEmail(input.email);
    if (!email) throw invalidEmail();
    if (typeof input.code !== 'string') {
      throw new HttpError(400, 'invalid_code', 'The verification code is incorrect.');
    }
    const code = input.code;

    let deviceName = null;
    if (mode === 'signup' || mode === 'signin') {
      const device = normalizeDeviceName(input.deviceName);
      if (!device.ok) {
        throw new HttpError(400, 'invalid_device_name', 'Device name must be at most 80 characters.');
      }
      deviceName = device.value;
    }
    const safeUserAgent = sanitizeUserAgent(userAgent);

    // A token is generated only when verification succeeds; until then it does
    // not exist anywhere (only its hash would be stored).
    const newToken = mode === 'signup' || mode === 'signin' ? generateSessionToken() : null;
    const newTokenHash = newToken ? hashToken(newToken) : null;

    return this.store.transaction((draft) => {
      const challenge = draft.challenges.find(
        (candidate) => candidate.email === email && candidate.mode === mode,
      );
      if (!challenge) {
        throw new HttpError(
          404,
          'challenge_not_found',
          'No active verification request was found. Request a new code.',
        );
      }
      if (challenge.consumed) throw codeExpired();
      const expiresAt = timestamp(challenge.expiresAt);
      if (!Number.isFinite(expiresAt) || expiresAt <= nowMs) throw codeExpired();
      if ((challenge.attempts ?? 0) >= AUTH_POLICY.codeMaxAttempts) throw tooManyAttempts();

      let account = null;
      if (auth) {
        // Re-check that the token's session is still usable inside the write
        // transaction, in case a sign-out raced this verification.
        const tokenSession = draft.sessions.find(
          (session) => session.tokenHash === auth.tokenHash && !session.revokedAt,
        );
        if (!tokenSession || tokenSession.accountID !== auth.account.id) {
          throw unauthorized();
        }
        if (!sessionIsActive(tokenSession, nowMs, this.config.sessionTtlMs)) {
          throw unauthorized('session_expired');
        }
        if (challenge.accountID !== auth.account.id) {
          throw forbidden('This verification code belongs to a different account.');
        }
        account = draft.accounts.find((candidate) => candidate.id === auth.account.id);
        if (!account) throw unauthorized();
      }

      if (mode === 'delete_account' && challenge.email !== account.email) {
        // The account email changed after this code was requested. The code
        // was sent to the old address and must not authorise a deletion.
        throw new HttpError(
          400,
          'invalid_code',
          'This verification code is no longer valid. Request a new code.',
        );
      }

      const codeIsValid =
        ISO_CODE_RE.test(code) &&
        verifyOtpHash(this.config.authSecret, {
          email,
          mode,
          code,
          expectedHash: challenge.codeHash,
        });

      if (!codeIsValid) {
        const attempts = (challenge.attempts ?? 0) + 1;
        challenge.attempts = attempts;
        if (attempts >= AUTH_POLICY.codeMaxAttempts) {
          const error = tooManyAttempts();
          error.persistState = true;
          throw error;
        }
        const error = new HttpError(400, 'invalid_code', 'The verification code is incorrect.');
        // The attempt counter must be saved even though the request fails.
        error.persistState = true;
        throw error;
      }

      const nowIso = iso(nowMs);

      if (mode === 'signup') {
        if (draft.accounts.some((candidate) => candidate.email === email)) {
          throw alreadyRegistered();
        }
        const nicknameResult = normalizeNickname(challenge.nickname);
        if (!nicknameResult.ok) throw nicknameError(nicknameResult.reason);

        const newAccount = {
          id: generateAccountId(),
          email,
          nickname: nicknameResult.value,
          emailVerifiedAt: nowIso,
          lastEmailVerifiedAt: nowIso,
          createdAt: nowIso,
          lastAuthenticatedActivityAt: nowIso,
          bio: '',
          birthday: null,
          country: '',
          city: '',
          timezone: null,
        };
        draft.accounts.push(newAccount);
        createSessionRecord(draft, newAccount, {
          tokenHash: newTokenHash,
          deviceName,
          userAgent: safeUserAgent,
          nowIso,
        });
        challenge.consumed = true;
        challenge.consumedAt = nowIso;
        return {
          token: newToken,
          account: publicAccount(newAccount),
          isNewUser: true,
          expiresInDays: AUTH_POLICY.sessionExpiresInDays,
        };
      }

      if (mode === 'signin') {
        const signInAccount = draft.accounts.find((candidate) => candidate.email === email);
        if (!signInAccount) throw accountNotFound();

        signInAccount.lastAuthenticatedActivityAt = nowIso;
        signInAccount.lastEmailVerifiedAt = nowIso;
        if (!signInAccount.emailVerifiedAt) signInAccount.emailVerifiedAt = nowIso;

        createSessionRecord(draft, signInAccount, {
          tokenHash: newTokenHash,
          deviceName,
          userAgent: safeUserAgent,
          nowIso,
        });
        challenge.consumed = true;
        challenge.consumedAt = nowIso;
        return {
          token: newToken,
          account: publicAccount(signInAccount),
          isNewUser: false,
          expiresInDays: AUTH_POLICY.sessionExpiresInDays,
        };
      }

      if (mode === 'change_email') {
        const changingAccount = draft.accounts.find((candidate) => candidate.id === auth.account.id);
        if (!changingAccount) throw unauthorized();
        if (
          draft.accounts.some(
            (candidate) => candidate.email === email && candidate.id !== changingAccount.id,
          )
        ) {
          throw alreadyRegistered();
        }

        const oldEmail = changingAccount.email;
        changingAccount.email = email;
        changingAccount.emailVerifiedAt = nowIso;
        changingAccount.lastEmailVerifiedAt = nowIso;

        // Codes sent to the old address (and pending deletion codes) must not
        // remain usable after the address changes. The current challenge is
        // kept and marked consumed so replays receive `code_expired`.
        draft.challenges = draft.challenges.filter(
          (candidate) =>
            candidate === challenge ||
            (candidate.email !== oldEmail &&
              !(candidate.accountID === changingAccount.id && candidate.mode === 'delete_account')),
        );
        challenge.consumed = true;
        challenge.consumedAt = nowIso;
        return { ok: true, account: publicAccount(changingAccount) };
      }

      // mode === 'delete_account'
      const deletingAccount = draft.accounts.find((candidate) => candidate.id === auth.account.id);
      if (!deletingAccount) throw unauthorized();
      if (challenge.email !== deletingAccount.email) {
        throw new HttpError(
          400,
          'invalid_code',
          'This verification code is no longer valid. Request a new code.',
        );
      }

      const accountId = deletingAccount.id;
      const accountEmail = deletingAccount.email;
      draft.accounts = draft.accounts.filter((candidate) => candidate.id !== accountId);
      draft.sessions = draft.sessions.filter((session) => session.accountID !== accountId);
      draft.challenges = draft.challenges.filter(
        (candidate) => candidate.accountID !== accountId && candidate.email !== accountEmail,
      );
      return { ok: true, deleted: true };
    });
  }
}
