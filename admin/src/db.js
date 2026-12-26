import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { sumDecimals } from './decimal.js';
import { enrichAccount } from './issuers.js';

const SCHEMA = `
PRAGMA journal_mode = WAL;
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS admin_users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  email TEXT NOT NULL UNIQUE COLLATE NOCASE,
  password_hash TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS admin_sessions (
  token_hash TEXT PRIMARY KEY,
  admin_id INTEGER NOT NULL REFERENCES admin_users(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  last_seen_at TEXT NOT NULL,
  user_agent TEXT
);

CREATE TABLE IF NOT EXISTS projects (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  slug TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  accent TEXT NOT NULL DEFAULT '#5AD9F5',
  status TEXT NOT NULL DEFAULT 'active',
  source_type TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS app_users (
  id TEXT NOT NULL,
  project_id INTEGER NOT NULL REFERENCES projects(id) ON DELETE CASCADE,
  provider TEXT NOT NULL DEFAULT 'supabase',
  email TEXT,
  nickname TEXT,
  email_verified INTEGER NOT NULL DEFAULT 0,
  profile_json TEXT NOT NULL DEFAULT '{}',
  metadata_json TEXT NOT NULL DEFAULT '{}',
  ledger_json TEXT,
  ledger_synced_at TEXT,
  created_at TEXT,
  last_sign_in_at TEXT,
  synced_at TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'supabase',
  PRIMARY KEY (project_id, id)
);

CREATE TABLE IF NOT EXISTS accounts (
  id TEXT NOT NULL,
  project_id INTEGER NOT NULL,
  user_id TEXT NOT NULL,
  name TEXT NOT NULL,
  type_raw TEXT NOT NULL DEFAULT 'custom',
  type_label TEXT,
  balance TEXT NOT NULL DEFAULT '0',
  initial_balance TEXT NOT NULL DEFAULT '0',
  currency TEXT NOT NULL DEFAULT 'CNY',
  color_hex TEXT NOT NULL DEFAULT '#2563EB',
  icon TEXT,
  note TEXT NOT NULL DEFAULT '',
  last_four TEXT,
  issuer_id TEXT,
  issuer_name TEXT,
  custom_issuer_name TEXT,
  network_raw TEXT,
  theme_id TEXT,
  credit_limit TEXT,
  is_hidden INTEGER NOT NULL DEFAULT 0,
  is_default INTEGER NOT NULL DEFAULT 0,
  sort_order INTEGER NOT NULL DEFAULT 0,
  transaction_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT,
  synced_at TEXT NOT NULL,
  raw_json TEXT NOT NULL DEFAULT '{}',
  PRIMARY KEY (project_id, user_id, id),
  FOREIGN KEY (project_id, user_id) REFERENCES app_users(project_id, id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_accounts_project_user ON accounts(project_id, user_id);
CREATE INDEX IF NOT EXISTS idx_app_users_project ON app_users(project_id);

CREATE TABLE IF NOT EXISTS sync_state (
  project_id INTEGER PRIMARY KEY REFERENCES projects(id) ON DELETE CASCADE,
  last_synced_at TEXT,
  last_attempt_at TEXT,
  last_error TEXT,
  user_count INTEGER NOT NULL DEFAULT 0,
  account_count INTEGER NOT NULL DEFAULT 0
);
`;

function parseJson(value, fallback) {
  if (!value) return fallback;
  try {
    return JSON.parse(value);
  } catch {
    return fallback;
  }
}

function asCount(value) {
  return Number(value ?? 0);
}

export function createDatabase(dataDir, { logger = console } = {}) {
  if (dataDir !== ':memory:') {
    fs.mkdirSync(dataDir, { recursive: true });
  }
  const file = dataDir === ':memory:' ? ':memory:' : path.join(dataDir, 'admin.db');
  const db = new DatabaseSync(file);
  db.exec(SCHEMA);
  logger.debug?.(`Admin database ready: ${file}`);

  const nowIso = () => new Date().toISOString();
  const tx = (fn) => {
    db.exec('BEGIN IMMEDIATE');
    try {
      const result = fn();
      db.exec('COMMIT');
      return result;
    } catch (error) {
      db.exec('ROLLBACK');
      throw error;
    }
  };

  // Seed project 1. It is data, not a demo fixture.
  db.prepare(`
    INSERT OR IGNORE INTO projects (slug, name, description, accent, status, source_type, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    'finflow',
    'FinFlow',
    '个人财务 · iOS',
    '#D4AF37',
    'active',
    'supabase',
    nowIso()
  );
  db.prepare(`
    INSERT OR IGNORE INTO sync_state (project_id) SELECT id FROM projects WHERE slug = 'finflow'
  `).run();

  const api = {
    raw: db,
    file,
    nowIso,
    close: () => db.close(),

    // --- admins ---
    hasAdmin() {
      return asCount(db.prepare('SELECT COUNT(*) AS n FROM admin_users').get().n) > 0;
    },
    createAdmin(email, passwordHash) {
      return tx(() => {
        const result = db.prepare(
          'INSERT INTO admin_users (email, password_hash, created_at) VALUES (?, ?, ?)'
        ).run(email, passwordHash, nowIso());
        return { id: Number(result.lastInsertRowid), email, createdAt: nowIso() };
      });
    },
    findAdminByEmail(email) {
      return db.prepare('SELECT * FROM admin_users WHERE email = ? COLLATE NOCASE').get(email) ?? null;
    },
    findAdminById(id) {
      return db.prepare('SELECT id, email, created_at AS createdAt FROM admin_users WHERE id = ?').get(id) ?? null;
    },
    createAdminSession({ tokenHash, adminId, expiresAt, userAgent }) {
      const now = nowIso();
      db.prepare(`
        INSERT INTO admin_sessions (token_hash, admin_id, created_at, expires_at, last_seen_at, user_agent)
        VALUES (?, ?, ?, ?, ?, ?)
      `).run(tokenHash, adminId, now, expiresAt, now, userAgent ?? null);
    },
    findAdminSession(tokenHash) {
      return db.prepare(`
        SELECT s.token_hash AS tokenHash, s.created_at AS createdAt, s.expires_at AS expiresAt,
               s.last_seen_at AS lastSeenAt, a.id AS adminId, a.email AS email
        FROM admin_sessions s
        JOIN admin_users a ON a.id = s.admin_id
        WHERE s.token_hash = ?
      `).get(tokenHash) ?? null;
    },
    touchAdminSession(tokenHash) {
      db.prepare('UPDATE admin_sessions SET last_seen_at = ? WHERE token_hash = ?').run(nowIso(), tokenHash);
    },
    deleteAdminSession(tokenHash) {
      db.prepare('DELETE FROM admin_sessions WHERE token_hash = ?').run(tokenHash);
    },
    deleteExpiredAdminSessions(now = nowIso()) {
      db.prepare('DELETE FROM admin_sessions WHERE expires_at <= ?').run(now);
    },

    // --- projects ---
    listProjects() {
      return db.prepare(`
        SELECT p.id, p.slug, p.name, p.description, p.accent, p.status, p.source_type AS sourceType,
               p.created_at AS createdAt,
               (SELECT COUNT(*) FROM app_users u WHERE u.project_id = p.id) AS userCount,
               (SELECT COUNT(*) FROM accounts a WHERE a.project_id = p.id) AS cardCount
        FROM projects p
        ORDER BY p.id ASC
      `).all().map((row) => ({
        ...row,
        userCount: asCount(row.userCount),
        cardCount: asCount(row.cardCount)
      }));
    },
    getProjectBySlug(slug) {
      return db.prepare(`
        SELECT id, slug, name, description, accent, status, source_type AS sourceType,
               created_at AS createdAt
        FROM projects WHERE slug = ?
      `).get(slug) ?? null;
    },
    getProjectById(id) {
      return db.prepare(`
        SELECT id, slug, name, description, accent, status, source_type AS sourceType,
               created_at AS createdAt
        FROM projects WHERE id = ?
      `).get(id) ?? null;
    },
    createProject({ name, description = '', accent = '#5AD9F5', status = 'active', sourceType = 'pending' }) {
      const base = name
        .toLowerCase()
        .replace(/[^a-z0-9]+/g, '-')
        .replace(/^-+|-+$/g, '')
        .slice(0, 40);
      let slug = base || `project-${crypto.randomUUID().slice(0, 8)}`;
      let suffix = 1;
      while (db.prepare('SELECT 1 FROM projects WHERE slug = ?').get(slug)) {
        slug = `${base || 'project'}-${suffix++}`;
      }
      const result = db.prepare(`
        INSERT INTO projects (slug, name, description, accent, status, source_type, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?)
      `).run(slug, name, description, accent, status, sourceType, nowIso());
      return api.getProjectById(Number(result.lastInsertRowid));
    },

    // --- users and accounts ---
    upsertUser(projectId, record) {
      db.prepare(`
        INSERT INTO app_users (
          id, project_id, provider, email, nickname, email_verified, profile_json, metadata_json,
          ledger_json, ledger_synced_at, created_at, last_sign_in_at, synced_at, source
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(project_id, id) DO UPDATE SET
          provider = excluded.provider,
          email = excluded.email,
          nickname = excluded.nickname,
          email_verified = excluded.email_verified,
          profile_json = excluded.profile_json,
          metadata_json = excluded.metadata_json,
          ledger_json = COALESCE(excluded.ledger_json, app_users.ledger_json),
          ledger_synced_at = COALESCE(excluded.ledger_synced_at, app_users.ledger_synced_at),
          created_at = excluded.created_at,
          last_sign_in_at = excluded.last_sign_in_at,
          synced_at = excluded.synced_at,
          source = excluded.source
      `).run(
        record.id,
        projectId,
        record.provider ?? 'supabase',
        record.email ?? null,
        record.nickname ?? null,
        record.verified ? 1 : 0,
        JSON.stringify(record.profile ?? {}),
        JSON.stringify(record.metadata ?? {}),
        record.ledger ? JSON.stringify(record.ledger) : null,
        record.ledgerSyncedAt ?? null,
        record.createdAt ?? null,
        record.lastSignInAt ?? null,
        record.syncedAt ?? nowIso(),
        record.source ?? 'supabase'
      );
    },
    replaceAccounts(projectId, userId, accounts) {
      tx(() => {
        db.prepare('DELETE FROM accounts WHERE project_id = ? AND user_id = ?').run(projectId, userId);
        const insert = db.prepare(`
          INSERT INTO accounts (
            id, project_id, user_id, name, type_raw, type_label, balance, initial_balance, currency,
            color_hex, icon, note, last_four, issuer_id, issuer_name, custom_issuer_name,
            network_raw, theme_id, credit_limit, is_hidden, is_default, sort_order,
            transaction_count, created_at, synced_at, raw_json
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        `);
        for (const account of accounts) {
          insert.run(
            account.id,
            projectId,
            userId,
            account.name,
            account.typeRaw,
            account.typeLabel ?? null,
            account.balance,
            account.initialBalance,
            account.currency,
            account.colorHex,
            account.icon,
            account.note,
            account.lastFour,
            account.issuerId,
            account.issuerName,
            account.customIssuerName,
            account.networkRaw ?? null,
            account.themeId,
            account.creditLimit,
            account.isHidden ? 1 : 0,
            account.isDefault ? 1 : 0,
            account.sortOrder,
            account.transactionCount,
            account.createdAt,
            nowIso(),
            JSON.stringify(account.raw ?? {})
          );
        }
      });
    },
    pruneUsers(projectId, keepIds) {
      if (keepIds.length === 0) {
        db.prepare('DELETE FROM app_users WHERE project_id = ?').run(projectId);
        return;
      }
      const placeholders = keepIds.map(() => '?').join(',');
      db.prepare(`DELETE FROM app_users WHERE project_id = ? AND id NOT IN (${placeholders})`)
        .run(projectId, ...keepIds);
    },
    _userView(row) {
      if (!row) return null;
      const cardCount = asCount(row.card_count ?? row.cardCount);
      return {
        id: row.id,
        projectId: row.project_id ?? row.projectId,
        provider: row.provider,
        email: row.email,
        nickname: row.nickname,
        verified: Boolean(row.email_verified ?? row.emailVerified),
        profile: parseJson(row.profile_json ?? row.profileJson, {}),
        metadata: parseJson(row.metadata_json ?? row.metadataJson, {}),
        hasLedger: Boolean(row.ledger_synced_at ?? row.ledgerSyncedAt),
        ledgerSyncedAt: row.ledger_synced_at ?? row.ledgerSyncedAt ?? null,
        createdAt: row.created_at ?? row.createdAt ?? null,
        lastSignInAt: row.last_sign_in_at ?? row.lastSignInAt ?? null,
        syncedAt: row.synced_at ?? row.syncedAt ?? null,
        source: row.source,
        cardCount
      };
    },
    listUsers({ projectId, query = '', filter = 'all', sort = 'recent', limit = 100, offset = 0 }) {
      const where = ['u.project_id = ?'];
      const params = [projectId];
      const q = String(query ?? '').trim().slice(0, 100);
      if (q) {
        where.push("(u.email LIKE ? ESCAPE '\\' OR u.nickname LIKE ? ESCAPE '\\')");
        const like = `%${q.replace(/[\\%_]/g, (m) => `\\${m}`)}%`;
        params.push(like, like);
      }
      if (filter === 'verified') where.push('u.email_verified = 1');
      else if (filter === 'unverified') where.push('u.email_verified = 0');
      else if (filter === 'synced') where.push('u.ledger_synced_at IS NOT NULL');
      else if (filter === 'carded') where.push('(SELECT COUNT(*) FROM accounts a WHERE a.project_id = u.project_id AND a.user_id = u.id) > 0');

      const orderBy = {
        recent: 'COALESCE(u.last_sign_in_at, u.created_at) DESC, u.id DESC',
        created: 'u.created_at DESC, u.id DESC',
        email: 'u.email COLLATE NOCASE ASC',
        cards: 'card_count DESC, COALESCE(u.last_sign_in_at, u.created_at) DESC'
      }[sort] ?? 'COALESCE(u.last_sign_in_at, u.created_at) DESC, u.id DESC';

      const whereSql = where.join(' AND ');
      const total = asCount(db.prepare(`SELECT COUNT(*) AS n FROM app_users u WHERE ${whereSql}`).get(...params).n);
      const safeLimit = Math.min(Math.max(1, Number(limit) || 100), 100);
      const safeOffset = Math.max(0, Number(offset) || 0);
      const rows = db.prepare(`
        SELECT u.*,
          (SELECT COUNT(*) FROM accounts a WHERE a.project_id = u.project_id AND a.user_id = u.id) AS card_count
        FROM app_users u
        WHERE ${whereSql}
        ORDER BY ${orderBy}
        LIMIT ? OFFSET ?
      `).all(...params, safeLimit, safeOffset);
      return { users: rows.map((row) => api._userView(row)), total };
    },
    getUser(projectId, id) {
      const row = db.prepare(`
        SELECT u.*,
          (SELECT COUNT(*) FROM accounts a WHERE a.project_id = u.project_id AND a.user_id = u.id) AS card_count
        FROM app_users u WHERE u.project_id = ? AND u.id = ?
      `).get(projectId, id);
      if (!row) return null;
      return { ...api._userView(row), accounts: api.listUserAccounts(projectId, id) };
    },
    _accountView(row) {
      return enrichAccount({
        id: row.id,
        userId: row.user_id,
        name: row.name,
        typeRaw: row.type_raw,
        typeLabel: row.type_label,
        balance: row.balance,
        initialBalance: row.initial_balance,
        currency: row.currency,
        colorHex: row.color_hex,
        icon: row.icon,
        note: row.note,
        lastFour: row.last_four,
        issuerId: row.issuer_id,
        issuerName: row.issuer_name,
        customIssuerName: row.custom_issuer_name,
        networkRaw: row.network_raw,
        themeId: row.theme_id,
        creditLimit: row.credit_limit,
        isHidden: Boolean(row.is_hidden),
        isDefault: Boolean(row.is_default),
        sortOrder: asCount(row.sort_order),
        transactionCount: asCount(row.transaction_count),
        createdAt: row.created_at,
        owner: row.owner_email !== undefined ? {
          id: row.user_id,
          email: row.owner_email,
          nickname: row.owner_nickname,
          cardCount: asCount(row.owner_card_count)
        } : undefined
      });
    },
    listUserAccounts(projectId, userId) {
      return db.prepare(`
        SELECT * FROM accounts
        WHERE project_id = ? AND user_id = ?
        ORDER BY sort_order ASC, created_at ASC, id ASC
      `).all(projectId, userId).map((row) => api._accountView(row));
    },
    listAccounts({ projectId, query = '', userId = '' }) {
      const where = ['a.project_id = ?'];
      const params = [projectId];
      if (userId) {
        where.push('a.user_id = ?');
        params.push(String(userId));
      }
      const q = String(query ?? '').trim().slice(0, 100);
      if (q) {
        const like = `%${q.replace(/[\\%_]/g, (m) => `\\${m}`)}%`;
        where.push(`(
          a.name LIKE ? ESCAPE '\\' OR a.issuer_name LIKE ? ESCAPE '\\' OR
          a.last_four LIKE ? ESCAPE '\\' OR u.email LIKE ? ESCAPE '\\' OR u.nickname LIKE ? ESCAPE '\\'
        )`);
        params.push(like, like, like, like, like);
      }
      const rows = db.prepare(`
        SELECT a.*, u.email AS owner_email, u.nickname AS owner_nickname,
          (SELECT COUNT(*) FROM accounts a2 WHERE a2.project_id = a.project_id AND a2.user_id = a.user_id) AS owner_card_count
        FROM accounts a
        JOIN app_users u ON u.project_id = a.project_id AND u.id = a.user_id
        WHERE ${where.join(' AND ')}
        ORDER BY COALESCE(u.nickname, u.email) COLLATE NOCASE ASC, a.sort_order ASC, a.created_at ASC
      `).all(...params);
      return rows.map((row) => api._accountView(row));
    },
    overview(projectId) {
      const totals = db.prepare(`
        SELECT COUNT(*) AS totalUsers,
               COALESCE(SUM(CASE WHEN email_verified = 1 THEN 1 ELSE 0 END), 0) AS verifiedUsers,
               COALESCE(SUM(CASE WHEN ledger_synced_at IS NOT NULL THEN 1 ELSE 0 END), 0) AS syncedUsers,
               COALESCE(SUM(CASE WHEN email_verified = 0 THEN 1 ELSE 0 END), 0) AS unverifiedUsers
        FROM app_users WHERE project_id = ?
      `).get(projectId);
      const accountRows = db.prepare('SELECT id, user_id, balance, currency FROM accounts WHERE project_id = ?')
        .all(projectId);
      const byCurrency = new Map();
      for (const row of accountRows) {
        const currency = row.currency || 'CNY';
        if (!byCurrency.has(currency)) byCurrency.set(currency, []);
        byCurrency.get(currency).push(row.balance);
      }
      const balancesByCurrency = [...byCurrency.entries()].map(([currency, values]) => ({
        currency,
        amount: sumDecimals(values)
      }));
      const recentUsers = db.prepare(`
        SELECT u.*,
          (SELECT COUNT(*) FROM accounts a WHERE a.project_id = u.project_id AND a.user_id = u.id) AS card_count
        FROM app_users u
        WHERE u.project_id = ?
        ORDER BY COALESCE(u.last_sign_in_at, u.created_at) DESC, u.id DESC
        LIMIT 6
      `).all(projectId).map((row) => api._userView(row));
      const recentAccounts = db.prepare(`
        SELECT a.*, u.email AS owner_email, u.nickname AS owner_nickname,
          (SELECT COUNT(*) FROM accounts a2 WHERE a2.project_id = a.project_id AND a2.user_id = a.user_id) AS owner_card_count
        FROM accounts a
        JOIN app_users u ON u.project_id = a.project_id AND u.id = a.user_id
        WHERE a.project_id = ?
        ORDER BY a.synced_at DESC, a.sort_order ASC
        LIMIT 8
      `).all(projectId).map((row) => api._accountView(row));
      return {
        stats: {
          totalUsers: asCount(totals.totalUsers),
          verifiedUsers: asCount(totals.verifiedUsers),
          unverifiedUsers: asCount(totals.unverifiedUsers),
          syncedUsers: asCount(totals.syncedUsers),
          cardCount: accountRows.length,
          balancesByCurrency
        },
        recentUsers,
        recentAccounts
      };
    },

    // --- sync state ---
    getSyncState(projectId) {
      const row = db.prepare('SELECT * FROM sync_state WHERE project_id = ?').get(projectId);
      if (!row) {
        return { lastSyncedAt: null, lastAttemptAt: null, lastError: null, userCount: 0, accountCount: 0 };
      }
      return {
        lastSyncedAt: row.last_synced_at,
        lastAttemptAt: row.last_attempt_at,
        lastError: row.last_error,
        userCount: asCount(row.user_count),
        accountCount: asCount(row.account_count)
      };
    },
    markSyncAttempt(projectId, at = nowIso()) {
      db.prepare(`
        INSERT INTO sync_state (project_id, last_attempt_at) VALUES (?, ?)
        ON CONFLICT(project_id) DO UPDATE SET last_attempt_at = excluded.last_attempt_at
      `).run(projectId, at);
    },
    setSyncState(projectId, { lastSyncedAt = null, lastError = null, userCount = 0, accountCount = 0 }) {
      db.prepare(`
        INSERT INTO sync_state (project_id, last_synced_at, last_attempt_at, last_error, user_count, account_count)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(project_id) DO UPDATE SET
          last_synced_at = CASE WHEN excluded.last_synced_at IS NOT NULL THEN excluded.last_synced_at ELSE sync_state.last_synced_at END,
          last_attempt_at = excluded.last_attempt_at,
          last_error = excluded.last_error,
          user_count = excluded.user_count,
          account_count = excluded.account_count
      `).run(projectId, lastSyncedAt, nowIso(), lastError, userCount, accountCount);
    }
  };

  return api;
}
