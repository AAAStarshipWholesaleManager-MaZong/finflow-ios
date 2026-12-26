import crypto from 'node:crypto';

export const SESSION_COOKIE = 'finflow_admin_session';

const SCRYPT_N = 16384;
const SCRYPT_R = 8;
const SCRYPT_P = 1;
const KEY_LENGTH = 64;

export function normalizeEmail(value) {
  return String(value ?? '').trim().toLowerCase();
}

export function isValidEmail(value) {
  const email = normalizeEmail(value);
  if (!email || email.length > 254) return false;
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return false;
  const [local] = email.split('@');
  return local.length > 0 && local.length <= 64;
}

export function validatePassword(value) {
  if (typeof value !== 'string') return 'invalid_password';
  if (value.length < 10 || value.length > 200) return 'invalid_password';
  if (!value.trim()) return 'invalid_password';
  return null;
}

export function hashPassword(password) {
  const salt = crypto.randomBytes(16);
  const hash = crypto.scryptSync(password, salt, KEY_LENGTH, {
    N: SCRYPT_N, r: SCRYPT_R, p: SCRYPT_P
  });
  return `scrypt$${SCRYPT_N}$${SCRYPT_R}$${SCRYPT_P}$${salt.toString('base64url')}$${hash.toString('base64url')}`;
}

export function verifyPassword(password, encoded) {
  if (typeof password !== 'string' || typeof encoded !== 'string') return false;
  const parts = encoded.split('$');
  if (parts.length !== 6 || parts[0] !== 'scrypt') return false;
  const N = Number(parts[1]);
  const r = Number(parts[2]);
  const p = Number(parts[3]);
  if (!Number.isInteger(N) || !Number.isInteger(r) || !Number.isInteger(p)) return false;
  try {
    const salt = Buffer.from(parts[4], 'base64url');
    const expected = Buffer.from(parts[5], 'base64url');
    const actual = crypto.scryptSync(password, salt, expected.length, { N, r, p });
    return actual.length === expected.length && crypto.timingSafeEqual(actual, expected);
  } catch {
    return false;
  }
}

export function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

export function createSession(db, { adminId, userAgent, config }) {
  const token = crypto.randomBytes(32).toString('base64url');
  const expiresAt = new Date(Date.now() + config.sessionTtlMs).toISOString();
  db.createAdminSession({
    tokenHash: hashToken(token),
    adminId,
    expiresAt,
    userAgent: typeof userAgent === 'string' ? userAgent.slice(0, 300) : null
  });
  return { token, expiresAt };
}

export function parseCookies(header) {
  const result = {};
  if (!header) return result;
  for (const part of String(header).split(';')) {
    const eq = part.indexOf('=');
    if (eq < 1) continue;
    const key = part.slice(0, eq).trim();
    const value = part.slice(eq + 1).trim();
    try {
      result[key] = decodeURIComponent(value);
    } catch {
      result[key] = value;
    }
  }
  return result;
}

export function buildSessionCookie(config, token, maxAgeSeconds) {
  const parts = [
    `${SESSION_COOKIE}=${encodeURIComponent(token)}`,
    'Path=/',
    'HttpOnly',
    'SameSite=Strict',
    `Max-Age=${Math.max(0, Math.floor(maxAgeSeconds))}`
  ];
  if (config.cookieSecure) parts.push('Secure');
  return parts.join('; ');
}

export function clearSessionCookie(config) {
  return buildSessionCookie(config, '', 0);
}

export class LoginRateLimiter {
  constructor({ windowMs = 15 * 60 * 1000, max = 8 } = {}) {
    this.windowMs = windowMs;
    this.max = max;
    this.failures = new Map();
  }

  _recent(key, now) {
    const current = this.failures.get(key) ?? [];
    const cutoff = now - this.windowMs;
    const recent = current.filter((timestamp) => timestamp > cutoff);
    if (recent.length) this.failures.set(key, recent);
    else this.failures.delete(key);
    return recent;
  }

  check(key, now = Date.now()) {
    const recent = this._recent(key, now);
    if (recent.length < this.max) return { allowed: true };
    return {
      allowed: false,
      retryAfter: Math.max(1, Math.ceil((recent[0] + this.windowMs - now) / 1000))
    };
  }

  fail(key, now = Date.now()) {
    const recent = this._recent(key, now);
    recent.push(now);
    this.failures.set(key, recent);
  }

  succeed(key) {
    this.failures.delete(key);
  }
}
