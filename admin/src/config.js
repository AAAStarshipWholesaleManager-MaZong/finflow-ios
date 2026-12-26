import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const adminRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

/** Minimal .env loader. Existing process environment values win. */
export function loadEnvFile(file = path.join(adminRoot, '.env')) {
  if (!fs.existsSync(file)) return;
  const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq < 1) continue;
    const key = trimmed.slice(0, eq).trim();
    if (!/^[A-Z][A-Z0-9_]*$/.test(key)) continue;
    let value = trimmed.slice(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }
    if (process.env[key] === undefined) process.env[key] = value;
  }
}

function positiveNumber(value, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

export function loadConfig(overrides = {}) {
  const env = process.env;
  const dataDirRaw = overrides.dataDir ?? env.ADMIN_DATA_DIR ?? 'data';
  const dataDir = dataDirRaw === ':memory:'
    ? ':memory:'
    : path.resolve(overrides.adminRoot ?? adminRoot, dataDirRaw);

  return {
    adminRoot: overrides.adminRoot ?? adminRoot,
    publicDir: overrides.publicDir ?? path.join(adminRoot, 'public'),
    host: overrides.host ?? env.HOST ?? '127.0.0.1',
    port: overrides.port ?? positiveNumber(env.PORT, 8788),
    dataDir,
    supabaseUrl: (overrides.supabaseUrl ?? env.SUPABASE_URL ?? '').replace(/\/+$/, ''),
    supabaseSecretKey: overrides.supabaseSecretKey ?? env.SUPABASE_SECRET_KEY ?? '',
    supabaseSyncIntervalMs: overrides.supabaseSyncIntervalMs ??
      Number(env.SUPABASE_SYNC_INTERVAL_MS ?? 60000),
    supabaseSyncMinAgeMs: overrides.supabaseSyncMinAgeMs ?? 15000,
    defaultProjectSlug: overrides.defaultProjectSlug ?? 'finflow',
    sessionTtlMs: overrides.sessionTtlMs ??
      positiveNumber(env.ADMIN_SESSION_TTL_HOURS, 12) * 60 * 60 * 1000,
    cookieSecure: overrides.cookieSecure ?? env.ADMIN_COOKIE_SECURE === '1',
    logger: overrides.logger ?? console
  };
}
