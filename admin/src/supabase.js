import { normalizeDecimal } from './decimal.js';

const ACCOUNT_TYPES = new Set([
  'cash', 'debitCard', 'bankCard', 'wechat', 'alipay', 'paypal', 'creditCard', 'investment', 'custom'
]);
const THEME_IDS = new Set([
  'obsidian-premium', 'deep-ocean-geometric', 'cobalt-orbit', 'titanium-platinum',
  'emerald-architecture', 'pearl-linework', 'polyhedral-signature', 'graphite-facets', 'heritage-red'
]);
const NETWORKS = new Set(['visa', 'mastercard', 'unionpay', 'amex', 'jcb', 'discover']);
const MAX_LEDGER_BYTES = 512 * 1024;
const MAX_ACCOUNTS = 500;

function text(value, max, fallback = '') {
  if (value === null || value === undefined) return fallback;
  if (typeof value !== 'string' && typeof value !== 'number') return fallback;
  const valueString = String(value).trim();
  if (!valueString) return fallback;
  return valueString.slice(0, max);
}

function optionalText(value, max) {
  const result = text(value, max, '');
  return result || null;
}

function isoOrNull(value) {
  if (!value) return null;
  const stringValue = String(value);
  const date = new Date(stringValue);
  return Number.isNaN(date.getTime()) ? null : date.toISOString();
}

function normalizeColor(value) {
  const raw = text(value, 16, '').replace(/^#/, '');
  return /^[0-9a-fA-F]{6}$/.test(raw) ? `#${raw.toUpperCase()}` : '#2563EB';
}

function optionalDecimal(value) {
  if (value === null || value === undefined || value === '') return null;
  const normalized = normalizeDecimal(value, '');
  return normalized === '' ? null : normalized;
}

function bool(value) {
  return value === true || value === 1 || value === '1' || value === 'true';
}

function integer(value, fallback = 0, min = 0, max = 1_000_000) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed)) return fallback;
  return Math.min(max, Math.max(min, Math.trunc(parsed)));
}

export function normalizeLedger(raw, now = new Date()) {
  if (!raw) return null;
  let source = raw;
  if (typeof source === 'string') {
    try {
      source = JSON.parse(source);
    } catch {
      return null;
    }
  }
  if (typeof source !== 'object' || Array.isArray(source)) return null;
  if (!Array.isArray(source.accounts)) return null;
  let rawSize;
  try {
    rawSize = Buffer.byteLength(JSON.stringify(source), 'utf8');
  } catch {
    return null;
  }
  if (rawSize > MAX_LEDGER_BYTES) return null;

  const byId = new Map();
  for (const rawAccount of source.accounts.slice(0, MAX_ACCOUNTS)) {
    if (!rawAccount || typeof rawAccount !== 'object' || Array.isArray(rawAccount)) continue;
    const id = text(rawAccount.id, 128, '');
    if (!id) continue;
    const typeRaw = ACCOUNT_TYPES.has(rawAccount.type) ? rawAccount.type : 'custom';
    const networkRaw = text(rawAccount.network, 24, '').toLowerCase();
    const issuerId = optionalText(rawAccount.issuerId, 64);
    const themeId = THEME_IDS.has(rawAccount.themeId) ? rawAccount.themeId : null;
    const upperCurrency = text(rawAccount.currency, 8, 'CNY').toUpperCase();
    const currency = /^[A-Z]{3}$/.test(upperCurrency) ? upperCurrency : upperCurrency.slice(0, 3) || 'CNY';
    const account = {
      id,
      name: text(rawAccount.name, 120, '未命名账户'),
      typeRaw,
      balance: normalizeDecimal(rawAccount.balance, '0'),
      initialBalance: normalizeDecimal(rawAccount.initialBalance, '0'),
      currency,
      colorHex: normalizeColor(rawAccount.colorHex),
      icon: optionalText(rawAccount.icon, 64),
      note: text(rawAccount.note, 500, ''),
      lastFour: (text(rawAccount.lastFour, 32, '').replace(/\D/g, '').slice(-4)) || null,
      issuerId: issuerId && /^[a-z0-9_-]+$/i.test(issuerId) ? issuerId : null,
      issuerName: optionalText(rawAccount.issuerName, 80),
      customIssuerName: optionalText(rawAccount.customIssuerName, 80),
      networkRaw: NETWORKS.has(networkRaw) ? networkRaw : null,
      themeId,
      creditLimit: optionalDecimal(rawAccount.creditLimit),
      isHidden: bool(rawAccount.isHidden),
      isDefault: bool(rawAccount.isDefault),
      sortOrder: integer(rawAccount.sortOrder, 0, 0, 100000),
      transactionCount: integer(rawAccount.transactionCount, 0, 0, 10000000),
      createdAt: isoOrNull(rawAccount.createdAt),
      raw: rawAccount
    };
    byId.set(id, account);
  }

  const syncedAt = isoOrNull(source.syncedAt) ?? now.toISOString();
  return {
    syncedAt,
    ledger: {
      version: 1,
      syncedAt,
      currency: text(source.currency, 8, 'CNY'),
      summary: source.summary && typeof source.summary === 'object' ? source.summary : null,
      accounts: [...byId.values()].map(({ raw, ...account }) => account)
    },
    accounts: [...byId.values()]
  };
}

function profileFromUser(user) {
  const metadata = user.user_metadata && typeof user.user_metadata === 'object' ? user.user_metadata : {};
  const email = text(user.email, 320, '');
  const fallbackNickname = email ? email.split('@')[0] : '';
  return {
    nickname: text(metadata.nickname ?? metadata.display_name ?? metadata.full_name, 80, fallbackNickname) || null,
    profile: {
      bio: text(metadata.bio, 300, ''),
      birthday: optionalText(metadata.birthday, 20),
      country: text(metadata.country, 60, ''),
      city: text(metadata.city, 80, ''),
      timezone: optionalText(metadata.timezone, 80),
      avatarUrl: optionalText(metadata.avatar_url, 500)
    },
    metadata: (() => {
      const { finflow_ledger: _ledger, ...rest } = metadata;
      return rest;
    })()
  };
}

export function recordFromSupabaseUser(user, now = new Date()) {
  const { nickname, profile, metadata } = profileFromUser(user);
  const normalized = normalizeLedger(user.user_metadata?.finflow_ledger, now);
  const emailConfirmed = user.email_confirmed_at ?? user.confirmed_at ?? null;
  return {
    id: text(user.id, 128, ''),
    provider: text(user.app_metadata?.provider, 32, 'email'),
    email: text(user.email, 320, '') || null,
    nickname,
    verified: Boolean(emailConfirmed),
    profile,
    metadata,
    ledger: normalized?.ledger ?? null,
    ledgerSyncedAt: normalized?.syncedAt ?? null,
    accounts: normalized?.accounts ?? null,
    createdAt: isoOrNull(user.created_at),
    lastSignInAt: isoOrNull(user.last_sign_in_at),
    syncedAt: now.toISOString(),
    source: 'supabase'
  };
}

export async function fetchSupabaseUsers({ url, key, fetchImpl = fetch, perPage = 1000, maxPages = 100 }) {
  if (!url || !key) {
    const error = new Error('Supabase is not configured');
    error.code = 'supabase_not_configured';
    throw error;
  }
  const users = [];
  for (let page = 1; page <= maxPages; page += 1) {
    const endpoint = `${url}/auth/v1/admin/users?page=${page}&per_page=${perPage}`;
    let response;
    try {
      response = await fetchImpl(endpoint, {
        method: 'GET',
        headers: {
          apikey: key,
          Authorization: `Bearer ${key}`,
          Accept: 'application/json'
        },
        signal: AbortSignal.timeout(15000)
      });
    } catch (cause) {
      const error = new Error('Could not reach Supabase');
      error.code = 'supabase_unreachable';
      error.cause = cause;
      throw error;
    }
    if (!response.ok) {
      let detail = '';
      try {
        detail = (await response.text()).slice(0, 500);
      } catch {
        detail = '';
      }
      const error = new Error(`Supabase admin users request failed (${response.status})${detail ? `: ${detail}` : ''}`);
      error.code = response.status === 401 || response.status === 403 ? 'supabase_unauthorized' : 'supabase_error';
      error.status = response.status;
      throw error;
    }
    let payload;
    try {
      payload = await response.json();
    } catch {
      const error = new Error('Supabase returned invalid JSON');
      error.code = 'supabase_invalid_response';
      throw error;
    }
    const pageUsers = Array.isArray(payload.users) ? payload.users : [];
    users.push(...pageUsers);
    if (pageUsers.length < perPage) break;
  }
  return users;
}

export async function syncSupabase({ config, db, fetchImpl = fetch, logger = console }) {
  const project = db.getProjectBySlug(config.defaultProjectSlug);
  if (!project) throw new Error('Default project is missing');
  const previous = db.getSyncState(project.id);
  const now = new Date();
  db.markSyncAttempt(project.id, now.toISOString());
  try {
    const users = await fetchSupabaseUsers({
      url: config.supabaseUrl,
      key: config.supabaseSecretKey,
      fetchImpl
    });
    const seen = [];
    for (const user of users) {
      const record = recordFromSupabaseUser(user, now);
      if (!record.id) continue;
      seen.push(record.id);
      db.upsertUser(project.id, record);
      if (record.accounts) {
        db.replaceAccounts(project.id, record.id, record.accounts);
      }
    }
    db.pruneUsers(project.id, seen);
    const accountCount = Number(db.raw.prepare(
      'SELECT COUNT(*) AS n FROM accounts WHERE project_id = ?'
    ).get(project.id).n);
    const state = {
      lastSyncedAt: now.toISOString(),
      lastError: null,
      userCount: seen.length,
      accountCount
    };
    db.setSyncState(project.id, state);
    logger.info?.(`Supabase sync: ${seen.length} users, ${accountCount} accounts`);
    return { ...state, userCount: seen.length, accountCount };
  } catch (error) {
    db.setSyncState(project.id, {
      lastSyncedAt: previous.lastSyncedAt,
      lastError: error.code ? `${error.code}: ${error.message}` : error.message,
      userCount: previous.userCount,
      accountCount: previous.accountCount
    });
    logger.warn?.(`Supabase sync failed: ${error.message}`);
    throw error;
  }
}
