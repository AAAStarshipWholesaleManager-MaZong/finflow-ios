import { promises as fs } from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { AUTH_POLICY } from './policy.js';

const SERVER_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const SECRET_FILE = '.secret';

function parseInteger(env, name, defaultValue, { min = 1, max = Number.MAX_SAFE_INTEGER } = {}) {
  const raw = env[name];
  if (raw === undefined || raw === null || String(raw).trim() === '') return defaultValue;
  const text = String(raw).trim();
  if (!/^\d+$/.test(text)) {
    throw new Error(`${name} must be an integer.`);
  }
  const value = Number(text);
  if (!Number.isSafeInteger(value) || value < min || value > max) {
    throw new Error(`${name} must be an integer between ${min} and ${max}.`);
  }
  return value;
}

function nonEmpty(value) {
  return typeof value === 'string' && value.trim().length > 0;
}

function warnIfShortSecret(secret, warnings) {
  if (Buffer.byteLength(secret, 'utf8') < 32) {
    warnings.push(
      'AUTH_SECRET is shorter than 32 bytes; use a high-entropy secret in production.',
    );
  }
}

async function resolveAuthSecret(env, dataDir, warnings) {
  if (nonEmpty(env.AUTH_SECRET)) {
    const secret = env.AUTH_SECRET;
    warnIfShortSecret(secret, warnings);
    return secret;
  }

  await fs.mkdir(dataDir, { recursive: true, mode: 0o700 });
  const secretPath = path.join(dataDir, SECRET_FILE);

  try {
    const existing = (await fs.readFile(secretPath, 'utf8')).trim();
    if (existing.length === 0) {
      throw new Error(`${secretPath} is empty; remove it or set AUTH_SECRET.`);
    }
    warnIfShortSecret(existing, warnings);
    return existing;
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
  }

  // 32 random bytes = 64 hex characters of HMAC key material.
  const generated = randomBytes(32).toString('hex');
  let created = false;
  try {
    await fs.writeFile(secretPath, `${generated}\n`, {
      encoding: 'utf8',
      flag: 'wx',
      mode: 0o600,
    });
    created = true;
  } catch (error) {
    if (error.code !== 'EEXIST') throw error;
  }

  if (created) {
    try {
      await fs.chmod(secretPath, 0o600);
    } catch {
      // Windows and some mounted filesystems do not implement POSIX modes.
    }
    return generated;
  }

  // Another process created the file between our read and write; use theirs.
  const existing = (await fs.readFile(secretPath, 'utf8')).trim();
  if (existing.length === 0) {
    throw new Error(`${secretPath} is empty; remove it or set AUTH_SECRET.`);
  }
  warnIfShortSecret(existing, warnings);
  return existing;
}

/**
 * Load and validate all configuration. Tests pass an explicit env object so
 * they never have to mutate process.env; src/server.js passes process.env.
 */
export async function loadConfig(env = process.env) {
  const warnings = [];

  const host = nonEmpty(env.HOST) ? env.HOST.trim() : '127.0.0.1';
  const port = parseInteger(env, 'PORT', 8787, { min: 0, max: 65535 });
  const dataDir = nonEmpty(env.DATA_DIR)
    ? path.resolve(process.cwd(), env.DATA_DIR.trim())
    : path.join(SERVER_ROOT, 'data');

  const codeTtlMs = parseInteger(env, 'AUTH_CODE_TTL_MS', AUTH_POLICY.codeTtlMs);
  const sessionTtlMs = parseInteger(env, 'AUTH_SESSION_TTL_MS', AUTH_POLICY.sessionTtlMs);
  const resendCooldownMs = parseInteger(
    env,
    'AUTH_RESEND_COOLDOWN_MS',
    AUTH_POLICY.resendCooldownMs,
    { min: 0 },
  );
  const rateLimitMax = parseInteger(env, 'AUTH_RATE_LIMIT_MAX', AUTH_POLICY.rateLimitMax);
  const rateLimitWindowMs = parseInteger(
    env,
    'AUTH_RATE_LIMIT_WINDOW_MS',
    AUTH_POLICY.rateLimitWindowMs,
  );

  const resendApiKey = nonEmpty(env.RESEND_API_KEY) ? env.RESEND_API_KEY.trim() : '';
  const emailFrom = nonEmpty(env.AUTH_EMAIL_FROM) ? env.AUTH_EMAIL_FROM.trim() : '';
  if (/[\r\n]/.test(emailFrom)) {
    throw new Error('AUTH_EMAIL_FROM must not contain line breaks.');
  }
  if (/[\r\n]/.test(resendApiKey)) {
    throw new Error('RESEND_API_KEY must not contain line breaks.');
  }
  if (Boolean(resendApiKey) !== Boolean(emailFrom)) {
    warnings.push(
      'Only one of RESEND_API_KEY and AUTH_EMAIL_FROM is set; Resend email delivery is disabled.',
    );
  }

  // Deliberately strict: the documented switch is `AUTH_DEV_OUTBOX=1`.
  const devOutbox = env.AUTH_DEV_OUTBOX === '1';

  const authSecret = await resolveAuthSecret(env, dataDir, warnings);

  return Object.freeze({
    host,
    port,
    dataDir,
    dbPath: path.join(dataDir, 'db.json'),
    outboxPath: path.join(dataDir, 'outbox.log'),
    authSecret,
    resendApiKey,
    emailFrom,
    devOutbox,
    codeTtlMs,
    sessionTtlMs,
    resendCooldownMs,
    rateLimitMax,
    rateLimitWindowMs,
    warnings: Object.freeze(warnings),
  });
}
