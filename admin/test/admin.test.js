import assert from 'node:assert/strict';
import http from 'node:http';
import test from 'node:test';
import { createRequestHandler } from '../src/app.js';
import { hashPassword, isValidEmail, verifyPassword } from '../src/auth.js';
import { loadConfig } from '../src/config.js';
import { createDatabase } from '../src/db.js';
import { normalizeLedger, recordFromSupabaseUser, syncSupabase } from '../src/supabase.js';

const logger = { debug() {}, info() {}, warn() {}, error() {} };
const noopStatus = {
  configured: true,
  lastSyncedAt: '2026-12-26T00:00:00.000Z',
  lastAttemptAt: '2026-12-26T00:00:00.000Z',
  lastError: null,
  userCount: 1,
  accountCount: 2,
  syncing: false,
  intervalMs: 60000
};

function ledgerAccounts(overrides = {}) {
  return [
    {
      id: 'account-1',
      name: '招行信用卡',
      type: 'creditCard',
      balance: '-1200.50',
      initialBalance: '-1000',
      currency: 'CNY',
      colorHex: '2E3134',
      icon: 'creditcard',
      note: '日常消费',
      lastFour: '6621',
      issuerId: 'cmb',
      network: 'visa',
      themeId: 'obsidian-premium',
      creditLimit: '20000',
      isDefault: true,
      sortOrder: 1,
      transactionCount: 4,
      createdAt: '2026-01-01T00:00:00.000Z',
      ...overrides
    },
    {
      id: 'account-2',
      name: '微信支付',
      type: 'wechat',
      balance: '888',
      initialBalance: '1000',
      currency: 'CNY',
      colorHex: '#25C8ED',
      themeId: 'emerald-architecture',
      sortOrder: 2,
      transactionCount: 2
    }
  ];
}

function supabaseUser(overrides = {}) {
  return {
    id: 'user-1',
    email: 'linxi@example.test',
    email_confirmed_at: '2026-12-01T00:00:00.000Z',
    created_at: '2026-11-01T00:00:00.000Z',
    last_sign_in_at: '2026-12-20T00:00:00.000Z',
    app_metadata: { provider: 'email' },
    user_metadata: {
      nickname: 'Linxi',
      bio: 'night owl',
      city: 'Shanghai',
      country: 'CN',
      finflow_ledger: {
        version: 1,
        syncedAt: '2026-12-26T00:00:00.000Z',
        currency: 'CNY',
        accounts: ledgerAccounts()
      }
    },
    ...overrides
  };
}

async function startApp({ syncMode = 'ok' } = {}) {
  const db = createDatabase(':memory:', { logger });
  const config = loadConfig({
    dataDir: ':memory:',
    supabaseUrl: 'https://supabase.example.test',
    supabaseSecretKey: 'test-secret',
    supabaseSyncIntervalMs: 0,
    logger
  });
  const syncManager = {
    configured: true,
    status: () => ({ ...noopStatus }),
    ensureFresh() {},
    async syncNow() {
      if (syncMode === 'fail') {
        const error = new Error('upstream down');
        error.code = 'supabase_unreachable';
        throw error;
      }
      return { ok: true };
    }
  };
  const handler = createRequestHandler({ config, db, syncManager, logger });
  const server = http.createServer(handler);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  return {
    base,
    db,
    server,
    close: async () => {
      await new Promise((resolve) => server.close(resolve));
      db.close();
    }
  };
}

async function request(base, path, { method = 'GET', body, cookie, guard = false } = {}) {
  const headers = { Accept: 'application/json' };
  if (guard) headers['X-FinFlow-Admin'] = '1';
  if (body !== undefined) headers['Content-Type'] = 'application/json';
  if (cookie) headers.Cookie = cookie;
  const response = await fetch(`${base}${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined
  });
  const text = await response.text();
  let json = null;
  try {
    json = JSON.parse(text);
  } catch {
    json = null;
  }
  const cookies = response.headers.getSetCookie?.() ?? [];
  return {
    status: response.status,
    headers: response.headers,
    json,
    text,
    setCookie: cookies[0] || null
  };
}

async function setupAdmin(base) {
  const response = await request(base, '/api/admin/setup', {
    method: 'POST',
    guard: true,
    body: { email: 'admin@finflow.local', password: 'console-test-password' }
  });
  assert.equal(response.status, 201);
  assert.ok(response.setCookie, 'setup should issue a session cookie');
  return response.setCookie.split(';')[0];
}

async function seedConnectedUser(db) {
  const project = db.getProjectBySlug('finflow');
  const record = recordFromSupabaseUser(supabaseUser());
  db.upsertUser(project.id, record);
  db.replaceAccounts(project.id, record.id, record.accounts);
  return project;
}

test('password hashing uses a fresh salt and verifies only the original password', () => {
  const first = hashPassword('correct-horse-battery');
  const second = hashPassword('correct-horse-battery');
  assert.notEqual(first, second);
  assert.equal(verifyPassword('correct-horse-battery', first), true);
  assert.equal(verifyPassword('wrong-password', first), false);
  assert.equal(verifyPassword('', first), false);
  assert.equal(verifyPassword('anything', 'not-a-hash'), false);
  assert.equal(isValidEmail(' Linxi@Example.com '), true);
  assert.equal(isValidEmail('not-an-email'), false);
});

test('ledger normalization sanitizes account fields and removes raw duplicates', () => {
  const primary = {
    ...ledgerAccounts()[0],
    id: 'account-1',
    size: 123,
    colorHex: '2E3134',
    lastFour: '•••• 6621',
    network: 'Visitor',
    balance: '12.345',
    hidden: 'ignored',
    isHidden: 'true'
  };
  const normalized = normalizeLedger({
    syncedAt: '2026-12-26T00:00:00.000Z',
    accounts: [
      primary,
      { ...primary, name: '密名卡' },
      { id: 'too-big', themeId: 'not-a-theme', network: 'nope', type: 'not-a-type' }
    ]
  });
  assert.ok(normalized);
  assert.equal(normalized.accounts.length, 2);
  const first = normalized.accounts.find((account) => account.id === 'account-1');
  assert.equal(first.name, '密名卡');
  assert.equal(first.lastFour, '6621');
  assert.equal(first.colorHex, '#2E3134');
  assert.equal(first.currency, 'CNY');
  assert.equal(first.networkRaw, null);
  assert.equal(first.balance, '12.345');
  assert.equal(first.isHidden, true);
  assert.equal(first.raw.id, 'account-1');
  const ledgerFirst = normalized.ledger.accounts.find((account) => account.id === 'account-1');
  assert.equal(ledgerFirst.raw, undefined);
  const second = normalized.accounts.find((account) => account.id === 'too-big');
  assert.equal(second.typeRaw, 'custom');
  assert.equal(second.themeId, null);
  assert.equal(second.currency, 'CNY');
  assert.equal(normalizeLedger({ accounts: 'nope' }), null);
  assert.equal(normalizeLedger('not json'), null);
});

test('Supabase users map profile metadata and account summaries', () => {
  const record = recordFromSupabaseUser(supabaseUser());
  assert.equal(record.nickname, 'Linxi');
  assert.equal(record.verified, true);
  assert.equal(record.profile.city, 'Shanghai');
  assert.equal(record.accounts.length, 2);
  assert.equal(record.accounts[0].currency, 'CNY');
  assert.equal(record.accounts[0].networkRaw, 'visa');
  assert.equal(record.accounts[0].lastFour, '6621');
  assert.equal(record.ledger.version, 1);
  assert.equal(record.ledger.raw, undefined);
  assert.equal(record.metadata.finflow_ledger, undefined);

  const incomplete = recordFromSupabaseUser({
    id: 'incomplete',
    email: 'incomplete@example.test',
    user_metadata: {}
  });
  assert.equal(incomplete.verified, false);
  assert.equal(incomplete.accounts, null);
  assert.equal(incomplete.nickname, 'incomplete');
});

test('syncSupabase replaces accounts from metadata and prunes removed auth users', async () => {
  const db = createDatabase(':memory:', { logger });
  const config = loadConfig({
    dataDir: ':memory:',
    supabaseUrl: 'https://supabase.example.test',
    supabaseSecretKey: 'test-secret',
    supabaseSyncIntervalMs: 0,
    logger
  });
  let users = [supabaseUser()];
  const fetchImpl = async (url) => {
    assert.match(String(url), /\/auth\/v1\/admin\/users\?page=1&per_page=1000$/);
    return new Response(JSON.stringify({ users, aud: 'authenticated' }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' }
    });
  };
  const project = db.getProjectBySlug('finflow');

  const first = await syncSupabase({ config, db, fetchImpl, logger });
  assert.equal(first.userCount, 1);
  assert.equal(first.accountCount, 2);
  let user = db.getUser(project.id, 'user-1');
  assert.equal(user.hasLedger, true);
  assert.equal(user.verified, true);
  assert.equal(user.accounts.length, 2);
  assert.equal(user.accounts[0].typeLabel, '信用卡');
  assert.equal(user.accounts[0].balance, '-1200.5');
  assert.equal(user.accounts[0].issuerName, '招商银行');

  // Remove the ledger key: cached cards should remain available.
  users = [supabaseUser({ user_metadata: { nickname: 'Linxi', finflow_ledger: undefined } })];
  const second = await syncSupabase({ config, db, fetchImpl, logger });
  assert.equal(second.accountCount, 2);
  assert.equal(db.getUser(project.id, 'user-1').accounts.length, 2);

  // An explicit empty account list clears the cached cards.
  users = [supabaseUser({
    user_metadata: { nickname: 'Linxi', finflow_ledger: { version: 1, accounts: [] } }
  })];
  const third = await syncSupabase({ config, db, fetchImpl, logger });
  assert.equal(third.accountCount, 0);
  assert.equal(db.getUser(project.id, 'user-1').accounts.length, 0);

  // Users removed from Supabase disappear from the console (and cascade cards).
  users = [];
  const fourth = await syncSupabase({ config, db, fetchImpl, logger });
  assert.equal(fourth.userCount, 0);
  assert.equal(db.getUser(project.id, 'user-1'), null);
  assert.equal(db.getSyncState(project.id).userCount, 0);
  db.close();
});

test('syncSupabase records a useful error without destroying cached data', async () => {
  const db = createDatabase(':memory:', { logger });
  const config = loadConfig({
    dataDir: ':memory:',
    supabaseUrl: 'https://supabase.example.test',
    supabaseSecretKey: 'test-secret',
    supabaseSyncIntervalMs: 0,
    logger
  });
  const project = db.getProjectBySlug('finflow');
  const record = recordFromSupabaseUser(supabaseUser());
  db.upsertUser(project.id, record);
  db.replaceAccounts(project.id, record.id, record.accounts);
  db.setSyncState(project.id, { lastSyncedAt: '2026-12-20T00:00:00.000Z', userCount: 1, accountCount: 2 });

  const fetchImpl = async () => new Response(JSON.stringify({ message: 'bad key' }), { status: 401 });
  await assert.rejects(syncSupabase({ config, db, fetchImpl, logger }), (error) => error.code === 'supabase_unauthorized');
  const state = db.getSyncState(project.id);
  assert.equal(state.lastSyncedAt, '2026-12-20T00:00:00.000Z');
  assert.match(state.lastError, /^supabase_unauthorized:/);
  assert.equal(state.userCount, 1);
  assert.equal(state.accountCount, 2);
  assert.equal(db.getUser(project.id, 'user-1').accounts.length, 2);
  db.close();
});

test('admin setup, login, guard header and session cookie work together', async (t) => {
  const app = await startApp();
  t.after(() => app.close());

  const initial = await request(app.base, '/api/admin/status');
  assert.equal(initial.status, 200);
  assert.equal(initial.json.needsSetup, true);

  const noGuard = await request(app.base, '/api/admin/setup', {
    method: 'POST',
    body: { email: 'admin@finflow.local', password: 'console-test-password' }
  });
  assert.equal(noGuard.status, 403);

  const cookie = await setupAdmin(app.base);
  const secondSetup = await request(app.base, '/api/admin/setup', {
    method: 'POST',
    guard: true,
    body: { email: 'other@finflow.local', password: 'console-test-password' }
  });
  assert.equal(secondSetup.status, 409);

  const noAuth = await request(app.base, '/api/admin/projects');
  assert.equal(noAuth.status, 401);

  const session = await request(app.base, '/api/admin/session', { cookie });
  assert.equal(session.status, 200);
  assert.equal(session.json.admin.email, 'admin@finflow.local');

  const wrong = await request(app.base, '/api/admin/login', {
    method: 'POST',
    guard: true,
    body: { email: 'admin@finflow.local', password: 'wrong-password' }
  });
  assert.equal(wrong.status, 401);
  assert.equal(wrong.json.error.code, 'invalid_credentials');

  const login = await request(app.base, '/api/admin/login', {
    method: 'POST',
    guard: true,
    body: { email: 'admin@finflow.local', password: 'console-test-password' }
  });
  assert.equal(login.status, 200);
  assert.ok(login.setCookie.includes('HttpOnly'));
  assert.ok(login.setCookie.includes('SameSite=Strict'));

  const logout = await request(app.base, '/api/admin/logout', {
    method: 'POST',
    guard: true,
    cookie: login.setCookie.split(';')[0]
  });
  assert.equal(logout.status, 200);
  assert.match(logout.setCookie, /Max-Age=0/);
  const afterLogout = await request(app.base, '/api/admin/session', { cookie: login.setCookie.split(';')[0] });
  assert.equal(afterLogout.status, 401);
});

test('authenticated admin APIs list users, account cards, overview and projects', async (t) => {
  const app = await startApp();
  t.after(() => app.close());
  const cookie = await setupAdmin(app.base);
  const project = await seedConnectedUser(app.db);

  const overview = await request(app.base, '/api/admin/overview?project=finflow', { cookie });
  assert.equal(overview.status, 200);
  assert.equal(overview.json.stats.totalUsers, 1);
  assert.equal(overview.json.stats.verifiedUsers, 1);
  assert.equal(overview.json.stats.cardCount, 2);
  assert.deepEqual(overview.json.stats.balancesByCurrency, [{ currency: 'CNY', amount: '-312.50' }]);

  const users = await request(app.base, '/api/admin/users?project=finflow&q=linxi', { cookie });
  assert.equal(users.status, 200);
  assert.equal(users.json.total, 1);
  assert.equal(users.json.users[0].cardCount, 2);
  assert.equal(users.json.users[0].nickname, 'Linxi');

  const noMatch = await request(app.base, '/api/admin/users?project=finflow&q=zzz', { cookie });
  assert.equal(noMatch.json.total, 0);

  const detail = await request(app.base, '/api/admin/users/user-1?project=finflow', { cookie });
  assert.equal(detail.status, 200);
  assert.equal(detail.json.user.accounts.length, 2);
  assert.equal(detail.json.user.accounts[0].issuerLogo, 'BankLogo_cmb');
  assert.equal(detail.json.user.accounts[0].themeId, 'obsidian-premium');

  const missing = await request(app.base, '/api/admin/users/nope?project=finflow', { cookie });
  assert.equal(missing.status, 404);

  const cards = await request(app.base, '/api/admin/cards?project=finflow&q=招行', { cookie });
  assert.equal(cards.status, 200);
  assert.equal(cards.json.cards.length, 1);
  assert.equal(cards.json.cards[0].owner.email, 'linxi@example.test');
  assert.equal(cards.json.cards[0].owner.cardCount, 2);

  const createProject = await request(app.base, '/api/admin/projects', {
    method: 'POST',
    guard: true,
    cookie,
    body: { name: 'Campus AI', description: '另一个项目', accent: '#3478F6' }
  });
  assert.equal(createProject.status, 201);
  assert.equal(createProject.json.project.sourceType, 'pending');
  assert.equal(createProject.json.project.slug, 'campus-ai');

  const projectList = await request(app.base, '/api/admin/projects', { cookie });
  assert.equal(projectList.json.projects.length, 2);
  assert.equal(projectList.json.projects[0].userCount, 1);
  assert.equal(projectList.json.projects[1].userCount, 0);

  const noGuard = await request(app.base, '/api/admin/projects', {
    method: 'POST',
    cookie,
    body: { name: 'No Guard' }
  });
  assert.equal(noGuard.status, 403);

  const pendingOverview = await request(app.base, '/api/admin/overview?project=campus-ai', { cookie });
  assert.equal(pendingOverview.status, 200);
  assert.equal(pendingOverview.json.stats.totalUsers, 0);
  assert.equal(pendingOverview.json.project.id, project.id + 1);
});

test('sync endpoint reports success and sanitized upstream failures', async (t) => {
  const okApp = await startApp();
  t.after(() => okApp.close());
  const okCookie = await setupAdmin(okApp.base);
  const ok = await request(okApp.base, '/api/admin/sync', { method: 'POST', guard: true, cookie: okCookie, body: {} });
  assert.equal(ok.status, 200);
  assert.equal(ok.json.ok, true);

  const failApp = await startApp({ syncMode: 'fail' });
  t.after(() => failApp.close());
  const failCookie = await setupAdmin(failApp.base);
  const failed = await request(failApp.base, '/api/admin/sync', { method: 'POST', guard: true, cookie: failCookie, body: {} });
  assert.equal(failed.status, 502);
  assert.equal(failed.json.error.code, 'supabase_unreachable');
  assert.doesNotMatch(JSON.stringify(failed.json), /upstream down/);
});

test('static console shell is served with a strict CSP and no directory listing', async (t) => {
  const app = await startApp();
  t.after(() => app.close());
  const page = await request(app.base, '/');
  assert.equal(page.status, 200);
  assert.match(page.headers.get('content-type'), /^text\/html/);
  assert.match(page.headers.get('content-security-policy'), /default-src 'self'/);
  assert.match(page.text, /FinFlow Console/);

  const script = await request(app.base, '/app.js');
  assert.equal(script.status, 200);
  assert.match(script.headers.get('content-type'), /^text\/javascript/);

  const icon = await request(app.base, '/assets/app-icon.png');
  assert.equal(icon.status, 200);
  assert.equal(icon.headers.get('content-type'), 'image/png');

  const missing = await request(app.base, '/not-here');
  assert.equal(missing.status, 404);
});
