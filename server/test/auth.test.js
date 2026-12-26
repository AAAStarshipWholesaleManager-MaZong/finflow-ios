import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';

import { createApp } from '../src/app.js';

const TEST_SECRET = 'finflow-test-secret-0123456789abcdef0123456789abcdef';
const START_MS = Date.parse('2026-06-01T12:00:00.000Z');
const START_ISO = new Date(START_MS).toISOString();
const silentLogger = Object.freeze({
  info() {},
  log() {},
  warn() {},
  error() {},
});

function iso(ms) {
  return new Date(ms).toISOString();
}

function advance(ctx, milliseconds) {
  ctx.clock.now += milliseconds;
  return iso(ctx.clock.now);
}

function wrongCode(code) {
  return code === '000000' ? '000001' : '000000';
}

function assertError(res, status, code) {
  assert.equal(
    res.status,
    status,
    `expected HTTP ${status}, received ${res.status}: ${res.text}`,
  );
  assert.ok(res.json && typeof res.json === 'object', 'error response must be JSON');
  assert.deepEqual(Object.keys(res.json), ['error']);
  assert.equal(res.json.error.code, code);
  assert.equal(typeof res.json.error.message, 'string');
  assert.ok(res.json.error.message.length > 0);
  return res.json.error;
}

async function launchAuthServer({
  dataDir,
  clock,
  env = {},
  now,
  fetchImpl,
  logger = silentLogger,
} = {}) {
  const dir = dataDir ?? (await mkdtemp(path.join(tmpdir(), 'finflow-auth-test-')));
  const activeClock = clock ?? { now: START_MS };
  const effectiveNow = now ?? (() => activeClock.now);
  const effectiveEnv = {
    HOST: '127.0.0.1',
    PORT: '0',
    DATA_DIR: dir,
    AUTH_DEV_OUTBOX: '1',
    AUTH_SECRET: TEST_SECRET,
    ...env,
  };

  const app = await createApp({
    env: effectiveEnv,
    now: effectiveNow,
    logger,
    fetchImpl,
  });

  await new Promise((resolve, reject) => {
    const onError = (error) => {
      app.server.removeListener('listening', onListening);
      reject(error);
    };
    const onListening = () => {
      app.server.removeListener('error', onError);
      resolve();
    };
    app.server.once('error', onError);
    app.server.once('listening', onListening);
    app.server.listen(0, '127.0.0.1');
  });

  const baseUrl = `http://127.0.0.1:${app.server.address().port}`;

  async function request(method, route, options = {}) {
    const headers = { Accept: 'application/json', ...(options.headers ?? {}) };
    let body;
    if (options.rawBody !== undefined) {
      body = options.rawBody;
      if (options.contentType !== undefined) headers['Content-Type'] = options.contentType;
    } else if (options.body !== undefined) {
      body = JSON.stringify(options.body);
      headers['Content-Type'] = 'application/json';
    }
    if (options.token) headers.Authorization = `Bearer ${options.token}`;

    const response = await fetch(`${baseUrl}${route}`, { method, headers, body });
    const text = await response.text();
    let json = null;
    try {
      json = text.length > 0 ? JSON.parse(text) : null;
    } catch {
      json = null;
    }
    return { status: response.status, headers: response.headers, json, text };
  }

  async function readOutbox() {
    try {
      const raw = await readFile(path.join(dir, 'outbox.log'), 'utf8');
      return raw
        .split('\n')
        .filter((line) => line.trim().length > 0)
        .map((line) => JSON.parse(line));
    } catch (error) {
      if (error.code === 'ENOENT') return [];
      throw error;
    }
  }

  async function latestMail(email) {
    const messages = await readOutbox();
    return messages.filter((message) => message.to === email).at(-1);
  }

  async function readDb() {
    return JSON.parse(await readFile(path.join(dir, 'db.json'), 'utf8'));
  }

  return {
    app,
    dataDir: dir,
    baseUrl,
    clock: activeClock,
    request,
    readOutbox,
    latestMail,
    readDb,
    close: () => app.close(),
  };
}

async function startAuthServer(options = {}) {
  const server = await launchAuthServer(options);
  return {
    ...server,
    async close() {
      try {
        await server.close();
      } finally {
        await rm(server.dataDir, { recursive: true, force: true });
      }
    },
  };
}

async function withServer(options, fn) {
  const server = await startAuthServer(options);
  try {
    return await fn(server);
  } finally {
    await server.close();
  }
}

async function requestCode(ctx, { email, mode, nickname, token }) {
  const body = { email, mode };
  if (nickname !== undefined) body.nickname = nickname;
  const res = await ctx.request('POST', '/v1/auth/email/request', { body, token });
  return res;
}

async function verifyCode(ctx, { email, code, mode, token, deviceName }) {
  const body = { email, code, mode };
  if (deviceName !== undefined) body.deviceName = deviceName;
  return ctx.request('POST', '/v1/auth/email/verify', { body, token });
}

async function createAccount(ctx, email, { nickname = 'Test User', deviceName } = {}) {
  const request = await requestCode(ctx, { email, mode: 'signup', nickname });
  assert.equal(request.status, 200, `signup request failed: ${request.text}`);
  const mail = await ctx.latestMail(email);
  assert.ok(mail, `expected a signup email for ${email}`);
  assert.match(mail.code, /^\d{6}$/);

  const verify = await verifyCode(ctx, {
    email,
    code: mail.code,
    mode: 'signup',
    deviceName,
  });
  assert.equal(verify.status, 200, `signup verification failed: ${verify.text}`);
  return { request, mail, verify, token: verify.json.token, account: verify.json.account };
}

async function signIn(ctx, email, { deviceName } = {}) {
  const request = await requestCode(ctx, { email, mode: 'signin' });
  assert.equal(request.status, 200, `signin request failed: ${request.text}`);
  const mail = await ctx.latestMail(email);
  assert.ok(mail, `expected a signin email for ${email}`);

  const verify = await verifyCode(ctx, {
    email,
    code: mail.code,
    mode: 'signin',
    deviceName,
  });
  assert.equal(verify.status, 200, `signin verification failed: ${verify.text}`);
  return { request, mail, verify, token: verify.json.token, account: verify.json.account };
}

test('GET /health reports service state and all responses carry security headers', async () => {
  await withServer({}, async (ctx) => {
    const health = await ctx.request('GET', '/health');
    assert.equal(health.status, 200);
    assert.deepEqual(health.json, {
      ok: true,
      service: 'finflow-auth',
      emailConfigured: false,
    });
    assert.equal(health.headers.get('content-type'), 'application/json; charset=utf-8');
    assert.equal(health.headers.get('cache-control'), 'no-store');
    assert.equal(health.headers.get('x-content-type-options'), 'nosniff');
    assert.equal(health.headers.get('x-frame-options'), 'DENY');
    assert.equal(health.headers.get('referrer-policy'), 'no-referrer');
    assert.ok(health.headers.get('content-security-policy').includes("default-src 'none'"));
    assert.equal(health.headers.get('access-control-allow-origin'), null);

    const wrongMethod = await ctx.request('POST', '/health', { body: {} });
    assertError(wrongMethod, 405, 'method_not_allowed');
    assert.equal(wrongMethod.headers.get('allow'), 'GET');
    assert.equal(wrongMethod.headers.get('x-content-type-options'), 'nosniff');
  });
});

test('signup OTP is server-generated, six digits, only in the dev outbox, and never in the API response', async () => {
  await withServer({}, async (ctx) => {
    const email = 'new.user@example.com';
    const response = await ctx.request('POST', '/v1/auth/email/request', {
      body: { email: '  New.User@Example.COM  ', mode: 'signup', nickname: '  Ada Lovelace  ' },
    });
    assert.equal(response.status, 200, response.text);
    assert.deepEqual(response.json, { ok: true, resendAfter: 60, expiresIn: 600 });

    const outbox = await ctx.readOutbox();
    assert.equal(outbox.length, 1);
    const mail = outbox[0];
    assert.deepEqual(Object.keys(mail).sort(), ['code', 'sentAt', 'subject', 'text', 'to']);
    assert.equal(mail.to, email);
    assert.equal(mail.subject, 'FinFlow 验证码');
    assert.match(mail.code, /^\d{6}$/);
    assert.equal(mail.code.length, 6);
    assert.equal(mail.sentAt, START_ISO);
    assert.ok(mail.text.includes(`验证码：${mail.code}`));
    assert.ok(mail.text.includes('10 分钟内有效'));
    assert.ok(mail.text.includes('你正在创建 FinFlow 账户。'));

    assert.ok(!response.text.includes(mail.code), 'the API must not echo the code');
    assert.equal(Object.hasOwn(response.json, 'code'), false);

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 0, 'requesting a code must not create an account');
    assert.equal(db.sessions.length, 0);
    assert.equal(db.challenges.length, 1);
    const challenge = db.challenges[0];
    assert.equal(Object.hasOwn(challenge, 'code'), false);
    assert.match(challenge.codeHash, /^[0-9a-f]{64}$/);
    assert.equal(challenge.email, email);
    assert.equal(challenge.mode, 'signup');
    assert.equal(challenge.nickname, 'Ada Lovelace');
    assert.equal(challenge.attempts, 0);
    assert.equal(challenge.consumed, false);
    assert.equal(challenge.accountID, null);
    assert.equal(challenge.createdAt, START_ISO);
    assert.equal(challenge.lastSentAt, START_ISO);
    assert.equal(challenge.expiresAt, iso(START_MS + 600_000));
  });
});

test('signup verification creates the account only after the correct code and replay returns 410', async () => {
  await withServer({}, async (ctx) => {
    const email = 'ada@example.com';
    const request = await requestCode(ctx, { email, mode: 'signup', nickname: 'Ada' });
    assert.equal(request.status, 200, request.text);
    const mail = await ctx.latestMail(email);
    assert.ok(mail);

    const wrong = await verifyCode(ctx, {
      email,
      code: wrongCode(mail.code),
      mode: 'signup',
    });
    assertError(wrong, 400, 'invalid_code');
    let db = await ctx.readDb();
    assert.equal(db.accounts.length, 0, 'a wrong code must not create an account');
    assert.equal(db.sessions.length, 0);
    assert.equal(db.challenges[0].attempts, 1);

    const verify = await verifyCode(ctx, { email, code: mail.code, mode: 'signup' });
    assert.equal(verify.status, 200, verify.text);
    assert.equal(verify.json.isNewUser, true);
    assert.equal(verify.json.expiresInDays, 7);
    assert.match(verify.json.token, /^[A-Za-z0-9_-]{43}$/);

    const { id, ...rest } = verify.json.account;
    assert.match(id, /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
    assert.deepEqual(rest, {
      email,
      nickname: 'Ada',
      emailVerifiedAt: START_ISO,
      lastEmailVerifiedAt: START_ISO,
      createdAt: START_ISO,
      lastAuthenticatedActivityAt: START_ISO,
      bio: '',
      birthday: null,
      country: '',
      city: '',
      timezone: null,
    });

    db = await ctx.readDb();
    assert.equal(db.accounts.length, 1);
    assert.equal(db.accounts[0].id, id);
    assert.equal(db.sessions.length, 1);
    assert.equal(db.challenges[0].consumed, true);
    assert.equal(db.challenges[0].attempts, 1);

    const session = db.sessions[0];
    assert.match(session.id, /^[A-Za-z0-9_-]{16}$/);
    assert.equal(
      session.tokenHash,
      createHash('sha256').update(verify.json.token).digest('hex'),
    );
    assert.notEqual(session.tokenHash, verify.json.token);
    assert.equal(JSON.stringify(db).includes(verify.json.token), false);
    assert.equal(session.accountID, id);
    assert.equal(session.deviceName, null);
    assert.equal(session.revokedAt, null);
    assert.equal(session.lastAuthenticatedActivityAt, START_ISO);
    assert.equal(session.lastSeenAt, START_ISO);

    const replay = await verifyCode(ctx, { email, code: mail.code, mode: 'signup' });
    assertError(replay, 410, 'code_expired');
    db = await ctx.readDb();
    assert.equal(db.accounts.length, 1);
    assert.equal(db.sessions.length, 1);

    const restored = await ctx.request('GET', '/v1/auth/session', {
      token: verify.json.token,
    });
    assert.equal(restored.status, 200, restored.text);
    assert.equal(restored.json.expiresInDays, 7);
    assert.equal(restored.json.account.email, email);
    assert.equal(restored.json.lastAuthenticatedActivityAt, START_ISO);
    assert.equal(restored.json.lastEmailVerifiedAt, START_ISO);
  });
});

test('signup rejects an existing account and signin rejects an unknown account without creating data', async () => {
  await withServer({}, async (ctx) => {
    const existingEmail = 'existing@example.com';
    const existing = await createAccount(ctx, existingEmail, { nickname: 'Existing' });
    assert.equal(existing.verify.json.isNewUser, true);
    const before = await ctx.readOutbox();
    assert.equal(before.length, 1);

    const duplicateSignup = await requestCode(ctx, {
      email: existingEmail,
      mode: 'signup',
      nickname: 'Another',
    });
    assertError(duplicateSignup, 409, 'already_registered');

    const unknownSignin = await requestCode(ctx, {
      email: 'nobody@example.com',
      mode: 'signin',
    });
    assertError(unknownSignin, 404, 'account_not_found');

    const after = await ctx.readOutbox();
    assert.equal(after.length, 1, 'rejected requests must not deliver email');
    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 1);
    assert.equal(db.accounts[0].email, existingEmail);
    assert.equal(db.accounts.some((account) => account.email === 'nobody@example.com'), false);
    assert.equal(db.sessions.length, 1);
    assert.equal(db.challenges.length, 1);
  });
});

test('signin works for an existing account, keeps the account identity, and refreshes verification timestamps', async () => {
  await withServer({}, async (ctx) => {
    const email = 'ada@example.com';
    const created = await createAccount(ctx, email, {
      nickname: 'Ada',
      deviceName: 'iPhone 17 Pro',
    });

    const signInAt = advance(ctx, 5_000);
    const signedIn = await signIn(ctx, email, { deviceName: 'MacBook Pro' });
    assert.equal(signedIn.verify.json.isNewUser, false);
    assert.equal(signedIn.verify.json.expiresInDays, 7);
    assert.notEqual(signedIn.token, created.token);
    assert.equal(signedIn.account.id, created.account.id);
    assert.equal(signedIn.account.email, email);
    assert.equal(signedIn.account.nickname, 'Ada');
    assert.equal(signedIn.account.emailVerifiedAt, START_ISO);
    assert.equal(signedIn.account.createdAt, START_ISO);
    assert.equal(signedIn.account.lastEmailVerifiedAt, signInAt);
    assert.equal(signedIn.account.lastAuthenticatedActivityAt, signInAt);

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 1);
    assert.equal(db.sessions.length, 2);
    const newSession = db.sessions.find(
      (session) => session.tokenHash === createHash('sha256').update(signedIn.token).digest('hex'),
    );
    assert.ok(newSession);
    assert.equal(newSession.deviceName, 'MacBook Pro');
    assert.equal(newSession.lastAuthenticatedActivityAt, signInAt);

    const me = await ctx.request('GET', '/v1/me', { token: signedIn.token });
    assert.equal(me.status, 200, me.text);
    assert.equal(me.json.account.email, email);
    assert.equal(me.json.account.nickname, 'Ada');

    const oldSession = await ctx.request('GET', '/v1/auth/session', { token: created.token });
    assert.equal(oldSession.status, 200, 'signing in on a new device must not revoke other sessions');
  });
});

test('wrong codes increment attempts and lock the challenge at five, while four wrong codes still allow success', async () => {
  await withServer({}, async (ctx) => {
    const email = 'locked@example.com';
    const request = await requestCode(ctx, { email, mode: 'signup', nickname: 'Locked' });
    assert.equal(request.status, 200, request.text);
    const mail = await ctx.latestMail(email);
    assert.ok(mail);
    const wrong = wrongCode(mail.code);

    for (let attempt = 1; attempt <= 4; attempt += 1) {
      const response = await verifyCode(ctx, { email, code: wrong, mode: 'signup' });
      assertError(response, 400, 'invalid_code');
      const db = await ctx.readDb();
      assert.equal(db.challenges[0].attempts, attempt);
      assert.equal(db.challenges[0].consumed, false);
      assert.equal(db.accounts.length, 0);
    }

    const fifth = await verifyCode(ctx, { email, code: wrong, mode: 'signup' });
    assertError(fifth, 429, 'too_many_attempts');
    let db = await ctx.readDb();
    assert.equal(db.challenges[0].attempts, 5);
    assert.equal(db.challenges[0].consumed, false);
    assert.equal(db.accounts.length, 0);

    const correctAfterLock = await verifyCode(ctx, {
      email,
      code: mail.code,
      mode: 'signup',
    });
    assertError(correctAfterLock, 429, 'too_many_attempts');
    db = await ctx.readDb();
    assert.equal(db.challenges[0].attempts, 5);
    assert.equal(db.accounts.length, 0);
    assert.equal(db.sessions.length, 0);
    assert.equal((await ctx.readOutbox()).length, 1);

    // A different challenge is unaffected and succeeds after four wrong guesses.
    const emailTwo = 'four-wrong@example.com';
    const requestTwo = await requestCode(ctx, {
      email: emailTwo,
      mode: 'signup',
      nickname: 'Four Wrong',
    });
    assert.equal(requestTwo.status, 200, requestTwo.text);
    const mailTwo = await ctx.latestMail(emailTwo);
    assert.ok(mailTwo);
    const wrongTwo = wrongCode(mailTwo.code);
    for (let attempt = 1; attempt <= 4; attempt += 1) {
      const response = await verifyCode(ctx, { email: emailTwo, code: wrongTwo, mode: 'signup' });
      assertError(response, 400, 'invalid_code');
    }
    const success = await verifyCode(ctx, {
      email: emailTwo,
      code: mailTwo.code,
      mode: 'signup',
    });
    assert.equal(success.status, 200, success.text);
    assert.equal(success.json.isNewUser, true);
    const dbAfter = await ctx.readDb();
    assert.equal(dbAfter.accounts.length, 1);
    assert.equal(dbAfter.challenges.find((challenge) => challenge.email === emailTwo).attempts, 4);
  });
});

test('expired codes return 410 and are purged only after the retention window', async () => {
  await withServer({ env: { AUTH_CODE_TTL_MS: '1000' } }, async (ctx) => {
    const email = 'expiring@example.com';
    const request = await requestCode(ctx, { email, mode: 'signup', nickname: 'Expiring' });
    assert.equal(request.status, 200, request.text);
    assert.equal(request.json.expiresIn, 600, 'public metadata keeps the documented 600 seconds');
    const mail = await ctx.latestMail(email);
    assert.ok(mail);

    advance(ctx, 1_001);
    const expired = await verifyCode(ctx, { email, code: mail.code, mode: 'signup' });
    assertError(expired, 410, 'code_expired');

    let db = await ctx.readDb();
    assert.equal(db.accounts.length, 0, 'an expired code must not create an account');
    assert.equal(db.challenges.length, 1, 'recently expired challenges stay for a 410 response');

    advance(ctx, 86_400_000);
    const health = await ctx.request('GET', '/health');
    assert.equal(health.status, 200);
    db = await ctx.readDb();
    assert.equal(db.challenges.length, 0, 'cleanup on a later request removes the expired challenge');

    const afterCleanup = await verifyCode(ctx, { email, code: mail.code, mode: 'signup' });
    assertError(afterCleanup, 404, 'challenge_not_found');
  });
});

test('resend cooldown is enforced per email and mode and clears after 60 seconds', async () => {
  await withServer({}, async (ctx) => {
    const email = 'cooldown@example.com';
    const first = await requestCode(ctx, { email, mode: 'signup', nickname: 'Cooldown' });
    assert.equal(first.status, 200, first.text);
    const firstMail = await ctx.latestMail(email);
    assert.ok(firstMail);
    assert.equal((await ctx.readOutbox()).length, 1);

    const immediate = await requestCode(ctx, { email, mode: 'signup', nickname: 'Cooldown' });
    const immediateError = assertError(immediate, 429, 'resend_cooldown');
    assert.ok(immediateError.retryAfter >= 1 && immediateError.retryAfter <= 60);
    assert.equal(immediate.headers.get('retry-after'), String(immediateError.retryAfter));
    assert.equal((await ctx.readOutbox()).length, 1);
    let db = await ctx.readDb();
    assert.equal(db.challenges.length, 1);
    assert.equal(db.challenges[0].lastSentAt, START_ISO);

    advance(ctx, 58_000);
    const stillCoolingDown = await requestCode(ctx, {
      email,
      mode: 'signup',
      nickname: 'Cooldown',
    });
    const coolingError = assertError(stillCoolingDown, 429, 'resend_cooldown');
    assert.equal(coolingError.retryAfter, 2);
    assert.equal((await ctx.readOutbox()).length, 1);

    advance(ctx, 2_000);
    const allowed = await requestCode(ctx, { email, mode: 'signup', nickname: 'Cooldown' });
    assert.equal(allowed.status, 200, allowed.text);
    assert.equal((await ctx.readOutbox()).length, 2);
    const secondMail = await ctx.latestMail(email);
    assert.ok(secondMail);
    assert.match(secondMail.code, /^\d{6}$/);
    db = await ctx.readDb();
    assert.equal(db.challenges.length, 1, 'a new request replaces the previous challenge');
    assert.equal(db.challenges[0].attempts, 0);
    assert.equal(db.challenges[0].consumed, false);
    assert.equal(db.challenges[0].createdAt, iso(START_MS + 60_000));

    const verify = await verifyCode(ctx, {
      email,
      code: secondMail.code,
      mode: 'signup',
    });
    assert.equal(verify.status, 200, verify.text);
  });
});

test('session restore and touch refresh sliding activity, while ordinary requests are throttled to once a minute', async () => {
  await withServer({}, async (ctx) => {
    const created = await createAccount(ctx, 'activity@example.com', { nickname: 'Activity' });
    const token = created.token;

    const restored = await ctx.request('GET', '/v1/auth/session', { token });
    assert.equal(restored.status, 200, restored.text);
    assert.equal(restored.json.lastAuthenticatedActivityAt, START_ISO);
    assert.equal(restored.json.account.lastAuthenticatedActivityAt, START_ISO);
    assert.equal(restored.json.lastEmailVerifiedAt, START_ISO);
    assert.equal(restored.json.expiresInDays, 7);

    advance(ctx, 30_000);
    const throttled = await ctx.request('GET', '/v1/me', { token });
    assert.equal(throttled.status, 200, throttled.text);
    assert.equal(
      throttled.json.account.lastAuthenticatedActivityAt,
      START_ISO,
      'ordinary authenticated requests must not touch more than once per minute',
    );

    advance(ctx, 31_000);
    const touched = await ctx.request('GET', '/v1/me', { token });
    assert.equal(touched.status, 200, touched.text);
    assert.equal(touched.json.account.lastAuthenticatedActivityAt, iso(START_MS + 61_000));

    advance(ctx, 30_000);
    const forcedRestore = await ctx.request('GET', '/v1/auth/session', { token });
    assert.equal(forcedRestore.status, 200, forcedRestore.text);
    assert.equal(forcedRestore.json.lastAuthenticatedActivityAt, iso(START_MS + 91_000));
    assert.equal(forcedRestore.json.account.lastAuthenticatedActivityAt, iso(START_MS + 91_000));

    advance(ctx, 10_000);
    const touch = await ctx.request('POST', '/v1/auth/sessions/touch', { token });
    assert.equal(touch.status, 200, touch.text);
    assert.deepEqual(touch.json, {
      ok: true,
      lastAuthenticatedActivityAt: iso(START_MS + 101_000),
    });

    const db = await ctx.readDb();
    const session = db.sessions[0];
    assert.equal(session.lastAuthenticatedActivityAt, iso(START_MS + 101_000));
    assert.equal(session.lastSeenAt, iso(START_MS + 101_000));
    assert.equal(db.accounts[0].lastAuthenticatedActivityAt, iso(START_MS + 101_000));

    const invalidTouch = await ctx.request('POST', '/v1/auth/sessions/touch', {
      token: 'not-a-real-token',
    });
    assertError(invalidTouch, 401, 'unauthorized');
  });
});

test('sessions expire after the configured sliding TTL and cannot be revived by an expired request', async () => {
  await withServer({ env: { AUTH_SESSION_TTL_MS: '1000' } }, async (ctx) => {
    const created = await createAccount(ctx, 'sliding@example.com', { nickname: 'Sliding' });
    const token = created.token;

    // Exactly at the TTL boundary is still valid; this request slides it forward.
    advance(ctx, 1_000);
    const boundary = await ctx.request('GET', '/v1/auth/session', { token });
    assert.equal(boundary.status, 200, boundary.text);
    assert.equal(boundary.json.lastAuthenticatedActivityAt, iso(START_MS + 1_000));
    assert.equal(boundary.json.expiresInDays, 7, 'public metadata keeps the documented 7 days');

    advance(ctx, 1_001);
    for (const [method, route] of [
      ['GET', '/v1/auth/session'],
      ['GET', '/v1/me'],
      ['GET', '/v1/auth/sessions'],
      ['POST', '/v1/auth/sessions/touch'],
      ['POST', '/v1/auth/signout'],
    ]) {
      const response = await ctx.request(method, route, { token });
      assertError(response, 401, 'session_expired');
    }

    const db = await ctx.readDb();
    assert.equal(db.sessions.length, 1, 'expired sessions stay briefly so 401 can say session_expired');
    assert.equal(db.sessions[0].revokedAt, null);

    // A fresh sign-in with the configured short TTL still works.
    const fresh = await signIn(ctx, 'sliding@example.com');
    assert.equal(fresh.verify.json.isNewUser, false);
    assert.equal(fresh.account.id, created.account.id);
  });
});

test('signout revokes only the current session and rejects the revoked token', async () => {
  await withServer({}, async (ctx) => {
    const email = 'signout@example.com';
    const first = await createAccount(ctx, email, { nickname: 'Signout' });
    const second = await signIn(ctx, email);

    const signOut = await ctx.request('POST', '/v1/auth/signout', { token: first.token });
    assert.equal(signOut.status, 200, signOut.text);
    assert.deepEqual(signOut.json, { ok: true });

    for (const route of ['/v1/auth/session', '/v1/me', '/v1/auth/sessions']) {
      const response = await ctx.request('GET', route, { token: first.token });
      assertError(response, 401, 'unauthorized');
    }
    const secondSignOut = await ctx.request('POST', '/v1/auth/signout', { token: first.token });
    assertError(secondSignOut, 401, 'unauthorized');

    const other = await ctx.request('GET', '/v1/auth/session', { token: second.token });
    assert.equal(other.status, 200, 'signing out one session must not revoke the other');
    assert.equal(other.json.account.email, email);

    const db = await ctx.readDb();
    assert.equal(db.sessions.length, 2);
    assert.equal(db.sessions.filter((session) => session.revokedAt !== null).length, 1);
    assert.equal(db.accounts.length, 1, 'signout must not delete the account');

    const noToken = await ctx.request('POST', '/v1/auth/signout');
    assertError(noToken, 401, 'unauthorized');
  });
});

test('session listing and revocation are scoped to the owning account', async () => {
  await withServer({}, async (ctx) => {
    const email = 'sessions@example.com';
    const first = await createAccount(ctx, email, {
      nickname: 'Sessions',
      deviceName: 'iPhone 17 Pro',
    });
    const listAt = advance(ctx, 1_000);
    const second = await signIn(ctx, email, { deviceName: 'iPad' });

    const listed = await ctx.request('GET', '/v1/auth/sessions', { token: second.token });
    assert.equal(listed.status, 200, listed.text);
    assert.deepEqual(Object.keys(listed.json), ['sessions']);
    assert.equal(listed.json.sessions.length, 2);
    const current = listed.json.sessions.find((session) => session.current === true);
    const other = listed.json.sessions.find((session) => session.current === false);
    assert.ok(current);
    assert.ok(other);
    assert.equal(listed.json.sessions[0].id, current.id, 'newest session is listed first');
    assert.deepEqual(Object.keys(current).sort(), [
      'createdAt',
      'current',
      'deviceName',
      'id',
      'lastAuthenticatedActivityAt',
      'lastSeenAt',
      'revoked',
    ]);
    assert.equal(current.deviceName, 'iPad');
    assert.equal(current.revoked, false);
    assert.equal(current.createdAt, listAt);
    assert.equal(current.lastAuthenticatedActivityAt, listAt);
    assert.equal(current.lastSeenAt, listAt);
    assert.equal(other.deviceName, 'iPhone 17 Pro');
    assert.equal(other.current, false);
    assert.equal(other.createdAt, START_ISO);

    const third = await createAccount(ctx, 'other-owner@example.com', { nickname: 'Owner' });
    const thirdList = await ctx.request('GET', '/v1/auth/sessions', { token: third.token });
    assert.equal(thirdList.status, 200, thirdList.text);
    assert.equal(thirdList.json.sessions.length, 1);
    assert.equal(thirdList.json.sessions[0].current, true);

    const crossAccountRevoke = await ctx.request(
      'DELETE',
      `/v1/auth/sessions/${encodeURIComponent(current.id)}`,
      { token: third.token },
    );
    assertError(crossAccountRevoke, 404, 'session_not_found');
    const stillBoth = await ctx.request('GET', '/v1/auth/sessions', { token: second.token });
    assert.equal(stillBoth.json.sessions.length, 2);

    const revokeOther = await ctx.request(
      'DELETE',
      `/v1/auth/sessions/${encodeURIComponent(other.id)}`,
      { token: second.token },
    );
    assert.equal(revokeOther.status, 200, revokeOther.text);
    assert.deepEqual(revokeOther.json, { ok: true });

    const revokedOther = await ctx.request('GET', '/v1/auth/session', { token: first.token });
    assertError(revokedOther, 401, 'unauthorized');

    const oneLeft = await ctx.request('GET', '/v1/auth/sessions', { token: second.token });
    assert.equal(oneLeft.status, 200, oneLeft.text);
    assert.equal(oneLeft.json.sessions.length, 1);
    assert.equal(oneLeft.json.sessions[0].current, true);

    const revokeAgain = await ctx.request(
      'DELETE',
      `/v1/auth/sessions/${encodeURIComponent(other.id)}`,
      { token: second.token },
    );
    assertError(revokeAgain, 404, 'session_not_found');

    const revokeCurrent = await ctx.request(
      'DELETE',
      `/v1/auth/sessions/${encodeURIComponent(current.id)}`,
      { token: second.token },
    );
    assert.equal(revokeCurrent.status, 200, revokeCurrent.text);
    assert.deepEqual(revokeCurrent.json, { ok: true });

    const afterCurrentRevoke = await ctx.request('GET', '/v1/auth/session', {
      token: second.token,
    });
    assertError(afterCurrentRevoke, 401, 'unauthorized');
    const listAfterCurrentRevoke = await ctx.request('GET', '/v1/auth/sessions', {
      token: second.token,
    });
    assertError(listAfterCurrentRevoke, 401, 'unauthorized');
  });
});

test('change_email requires auth, delivers the code to the new address, and keeps the existing session', async () => {
  await withServer({}, async (ctx) => {
    const oldEmail = 'old@example.com';
    const newEmail = 'new@example.com';
    const takenEmail = 'taken@example.com';
    const original = await createAccount(ctx, oldEmail, { nickname: 'Original' });
    const taken = await createAccount(ctx, takenEmail, { nickname: 'Taken' });
    assert.equal((await ctx.readOutbox()).length, 2);
    advance(ctx, 1_000);

    const noAuthRequest = await requestCode(ctx, {
      email: newEmail,
      mode: 'change_email',
    });
    assertError(noAuthRequest, 401, 'unauthorized');

    const takenRequest = await requestCode(ctx, {
      email: takenEmail,
      mode: 'change_email',
      token: original.token,
    });
    assertError(takenRequest, 409, 'already_registered');

    const sameEmailRequest = await requestCode(ctx, {
      email: oldEmail,
      mode: 'change_email',
      token: original.token,
    });
    assertError(sameEmailRequest, 409, 'already_registered');
    assert.equal((await ctx.readOutbox()).length, 2, 'rejected change requests must not send email');

    const changeRequest = await requestCode(ctx, {
      email: newEmail,
      mode: 'change_email',
      token: original.token,
    });
    assert.equal(changeRequest.status, 200, changeRequest.text);
    assert.equal((await ctx.readOutbox()).length, 3);
    const mail = await ctx.latestMail(newEmail);
    assert.ok(mail);
    assert.ok(mail.text.includes('你正在更换 FinFlow 账户的邮箱地址。'));

    const noAuthVerify = await verifyCode(ctx, {
      email: newEmail,
      code: mail.code,
      mode: 'change_email',
    });
    assertError(noAuthVerify, 401, 'unauthorized');

    const wrongAccountVerify = await verifyCode(ctx, {
      email: newEmail,
      code: mail.code,
      mode: 'change_email',
      token: taken.token,
    });
    assertError(wrongAccountVerify, 403, 'forbidden');

    let db = await ctx.readDb();
    assert.equal(db.accounts.find((account) => account.id === original.account.id).email, oldEmail);
    assert.equal(
      db.challenges.find(
        (challenge) => challenge.email === newEmail && challenge.mode === 'change_email',
      ).consumed,
      false,
    );

    const changeVerify = await verifyCode(ctx, {
      email: newEmail,
      code: mail.code,
      mode: 'change_email',
      token: original.token,
    });
    assert.equal(changeVerify.status, 200, changeVerify.text);
    assert.deepEqual(Object.keys(changeVerify.json), ['ok', 'account']);
    assert.equal(changeVerify.json.ok, true);
    assert.equal(changeVerify.json.account.id, original.account.id);
    assert.equal(changeVerify.json.account.email, newEmail);
    assert.equal(changeVerify.json.account.nickname, 'Original');
    assert.equal(changeVerify.json.account.createdAt, START_ISO);
    assert.equal(changeVerify.json.account.emailVerifiedAt, iso(START_MS + 1_000));
    assert.equal(changeVerify.json.account.lastEmailVerifiedAt, iso(START_MS + 1_000));

    const stillSignedIn = await ctx.request('GET', '/v1/auth/session', {
      token: original.token,
    });
    assert.equal(stillSignedIn.status, 200, 'existing sessions remain valid after email change');
    assert.equal(stillSignedIn.json.account.email, newEmail);

    const oldSignin = await requestCode(ctx, { email: oldEmail, mode: 'signin' });
    assertError(oldSignin, 404, 'account_not_found');

    const newSignin = await signIn(ctx, newEmail);
    assert.equal(newSignin.account.id, original.account.id);
    assert.equal(newSignin.account.email, newEmail);

    db = await ctx.readDb();
    assert.equal(db.accounts.length, 2);
    assert.equal(db.accounts.filter((account) => account.email === newEmail).length, 1);
    assert.equal(db.accounts.filter((account) => account.email === oldEmail).length, 0);
    assert.equal(db.accounts.find((account) => account.id === taken.account.id).email, takenEmail);

    const replay = await verifyCode(ctx, {
      email: newEmail,
      code: mail.code,
      mode: 'change_email',
      token: original.token,
    });
    assertError(replay, 410, 'code_expired');
  });
});

test('delete_account requires auth, uses the current email, and removes the account, sessions and challenges', async () => {
  await withServer({}, async (ctx) => {
    const email = 'delete@example.com';
    const first = await createAccount(ctx, email, { nickname: 'Delete Me' });
    const second = await signIn(ctx, email);
    let db = await ctx.readDb();
    assert.equal(db.sessions.length, 2);
    const outboxBefore = (await ctx.readOutbox()).length;

    const wrongEmail = await requestCode(ctx, {
      email: 'someone-else@example.com',
      mode: 'delete_account',
      token: first.token,
    });
    assertError(wrongEmail, 400, 'email_mismatch');
    assert.equal((await ctx.readOutbox()).length, outboxBefore);

    const noAuth = await requestCode(ctx, { email, mode: 'delete_account' });
    assertError(noAuth, 401, 'unauthorized');
    assert.equal((await ctx.readOutbox()).length, outboxBefore);

    const deleteRequest = await requestCode(ctx, {
      email,
      mode: 'delete_account',
      token: first.token,
    });
    assert.equal(deleteRequest.status, 200, deleteRequest.text);
    assert.equal((await ctx.readOutbox()).length, outboxBefore + 1);
    const mail = await ctx.latestMail(email);
    assert.ok(mail);
    assert.ok(mail.text.includes('你正在确认删除 FinFlow 账户。'));

    const noAuthVerify = await verifyCode(ctx, {
      email,
      code: mail.code,
      mode: 'delete_account',
    });
    assertError(noAuthVerify, 401, 'unauthorized');

    const deleted = await verifyCode(ctx, {
      email,
      code: mail.code,
      mode: 'delete_account',
      token: first.token,
    });
    assert.equal(deleted.status, 200, deleted.text);
    assert.deepEqual(deleted.json, { ok: true, deleted: true });

    db = await ctx.readDb();
    assert.equal(db.accounts.length, 0, 'account data must be removed');
    assert.equal(db.sessions.length, 0, 'all sessions must be removed');
    assert.equal(db.challenges.length, 0, 'account-related challenges must be removed');

    for (const token of [first.token, second.token]) {
      for (const route of ['/v1/auth/session', '/v1/me', '/v1/auth/sessions']) {
        const response = await ctx.request('GET', route, { token });
        assertError(response, 401, 'unauthorized');
      }
    }

    const signinAfterDelete = await requestCode(ctx, { email, mode: 'signin' });
    assertError(signinAfterDelete, 404, 'account_not_found');

    // The address is free again after deletion.
    const signupAgain = await requestCode(ctx, {
      email,
      mode: 'signup',
      nickname: 'Reborn',
    });
    assert.equal(signupAgain.status, 200, signupAgain.text);
    db = await ctx.readDb();
    assert.equal(db.accounts.length, 0, 'requesting a new signup code still does not create an account');
  });
});

test('PATCH /v1/me validates and persists only the supported profile fields', async () => {
  await withServer({}, async (ctx) => {
    const email = 'profile@example.com';
    const created = await createAccount(ctx, email, { nickname: 'Profile' });
    const token = created.token;

    const valid = await ctx.request('PATCH', '/v1/me', {
      token,
      body: {
        nickname: '  Ada Byron  ',
        bio: 'Mathematician',
        birthday: '2000-02-29',
        country: 'United Kingdom',
        city: 'London',
        timezone: 'Europe/London',
      },
    });
    assert.equal(valid.status, 200, valid.text);
    assert.deepEqual(Object.keys(valid.json), ['account']);
    assert.equal(valid.json.account.nickname, 'Ada Byron');
    assert.equal(valid.json.account.bio, 'Mathematician');
    assert.equal(valid.json.account.birthday, '2000-02-29');
    assert.equal(valid.json.account.country, 'United Kingdom');
    assert.equal(valid.json.account.city, 'London');
    assert.equal(valid.json.account.timezone, 'Europe/London');
    assert.equal(valid.json.account.email, email);

    const fetched = await ctx.request('GET', '/v1/me', { token });
    assert.equal(fetched.status, 200, fetched.text);
    assert.deepEqual(fetched.json.account, valid.json.account);

    const cleared = await ctx.request('PATCH', '/v1/me', {
      token,
      body: {
        birthday: null,
        timezone: null,
        bio: '',
        country: '',
        city: '',
      },
    });
    assert.equal(cleared.status, 200, cleared.text);
    assert.equal(cleared.json.account.birthday, null);
    assert.equal(cleared.json.account.timezone, null);
    assert.equal(cleared.json.account.bio, '');
    assert.equal(cleared.json.account.country, '');
    assert.equal(cleared.json.account.city, '');
    assert.equal(cleared.json.account.nickname, 'Ada Byron');

    const empty = await ctx.request('PATCH', '/v1/me', { token, body: {} });
    assert.equal(empty.status, 200, empty.text);
    assert.deepEqual(empty.json.account, cleared.json.account);

    const boundary = await ctx.request('PATCH', '/v1/me', {
      token,
      body: {
        nickname: 'n'.repeat(40),
        bio: 'b'.repeat(300),
        country: 'c'.repeat(60),
        city: 'd'.repeat(80),
        timezone: 'UTC',
        birthday: '2024-02-29',
      },
    });
    assert.equal(boundary.status, 200, boundary.text);
    assert.equal(boundary.json.account.nickname.length, 40);

    const invalidCases = [
      [{ email: 'evil@example.com' }, 'immutable_field'],
      [{ role: 'admin' }, 'immutable_field'],
      [{ notAField: true }, 'unknown_field'],
      [{ nickname: '   ' }, 'nickname_required'],
      [{ nickname: 'n'.repeat(41) }, 'invalid_nickname'],
      [{ nickname: 42 }, 'invalid_nickname'],
      [{ bio: 'b'.repeat(301) }, 'invalid_bio'],
      [{ bio: 42 }, 'invalid_bio'],
      [{ birthday: '2023-02-29' }, 'invalid_birthday'],
      [{ birthday: '1990-1-1' }, 'invalid_birthday'],
      [{ country: 'c'.repeat(61) }, 'invalid_country'],
      [{ city: 'd'.repeat(81) }, 'invalid_city'],
      [{ timezone: 'Mars/Olympus' }, 'invalid_timezone'],
      [{ timezone: 5 }, 'invalid_timezone'],
    ];
    for (const [body, code] of invalidCases) {
      const response = await ctx.request('PATCH', '/v1/me', { token, body });
      assertError(response, 400, code);
    }

    const beforeAtomic = await ctx.request('GET', '/v1/me', { token });
    const mixed = await ctx.request('PATCH', '/v1/me', {
      token,
      body: { nickname: 'Changed', bio: 42 },
    });
    assertError(mixed, 400, 'invalid_bio');
    const afterAtomic = await ctx.request('GET', '/v1/me', { token });
    assert.deepEqual(afterAtomic.json.account, beforeAtomic.json.account);
    assert.equal(afterAtomic.json.account.email, email);

    const noAuth = await ctx.request('PATCH', '/v1/me', {
      body: { nickname: 'Anonymous' },
    });
    assertError(noAuth, 401, 'unauthorized');

    const deleteNotAllowed = await ctx.request('DELETE', '/v1/me', { token });
    assertError(deleteNotAllowed, 405, 'method_not_allowed');
    assert.equal(deleteNotAllowed.headers.get('allow'), 'GET, PATCH');

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 1, 'deletion is only available through the email OTP flow');
    assert.equal(db.accounts[0].email, email);
  });
});

test('all protected endpoints reject a missing or malformed bearer token', async () => {
  await withServer({}, async (ctx) => {
    const calls = [
      ['GET', '/v1/auth/session', undefined],
      ['GET', '/v1/me', undefined],
      ['GET', '/v1/auth/sessions', undefined],
      ['POST', '/v1/auth/signout', undefined],
      ['POST', '/v1/auth/sessions/touch', undefined],
      ['DELETE', '/v1/auth/sessions/some-session-id', undefined],
      ['PATCH', '/v1/me', { nickname: 'Anonymous' }],
      [
        'POST',
        '/v1/auth/email/request',
        { email: 'nobody@example.com', mode: 'change_email' },
      ],
      [
        'POST',
        '/v1/auth/email/request',
        { email: 'nobody@example.com', mode: 'delete_account' },
      ],
      [
        'POST',
        '/v1/auth/email/verify',
        { email: 'nobody@example.com', mode: 'change_email', code: '123456' },
      ],
      [
        'POST',
        '/v1/auth/email/verify',
        { email: 'nobody@example.com', mode: 'delete_account', code: '123456' },
      ],
    ];

    for (const [method, route, body] of calls) {
      const response = await ctx.request(method, route, { body });
      const error = assertError(response, 401, 'unauthorized');
      assert.equal(error.message.length > 0, true);
      assert.match(response.headers.get('www-authenticate') ?? '', /^Bearer /);
    }

    const malformed = await ctx.request('GET', '/v1/auth/session', {
      headers: { Authorization: 'Token abc' },
    });
    assertError(malformed, 401, 'unauthorized');

    const unknownToken = await ctx.request('GET', '/v1/me', {
      headers: { Authorization: 'Bearer definitely-not-a-session-token' },
    });
    assertError(unknownToken, 401, 'unauthorized');

    const emptyBearer = await ctx.request('GET', '/v1/auth/sessions', {
      headers: { Authorization: 'Bearer ' },
    });
    assertError(emptyBearer, 401, 'unauthorized');

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 0);
    assert.equal(db.sessions.length, 0);
    assert.equal(db.challenges.length, 0);
    assert.equal((await ctx.readOutbox()).length, 0);
  });
});

test('transport and validation errors use the JSON error envelope, reject oversized bodies, and never create data', async () => {
  await withServer({}, async (ctx) => {
    const invalidJson = await ctx.request('POST', '/v1/auth/email/request', {
      rawBody: '{"email":',
      contentType: 'application/json',
    });
    assertError(invalidJson, 400, 'invalid_json');
    assert.equal(invalidJson.headers.get('x-content-type-options'), 'nosniff');

    const emptyBody = await ctx.request('POST', '/v1/auth/email/request', {
      rawBody: '',
      contentType: 'application/json',
    });
    assertError(emptyBody, 400, 'invalid_json');

    const arrayBody = await ctx.request('POST', '/v1/auth/email/request', {
      body: [1, 2, 3],
    });
    assertError(arrayBody, 400, 'invalid_request');

    const missingMode = await ctx.request('POST', '/v1/auth/email/request', {
      body: { email: 'valid@example.com' },
    });
    assertError(missingMode, 400, 'invalid_mode');

    const invalidMode = await ctx.request('POST', '/v1/auth/email/request', {
      body: { email: 'valid@example.com', mode: 'magic' },
    });
    assertError(invalidMode, 400, 'invalid_mode');

    const invalidEmail = await ctx.request('POST', '/v1/auth/email/request', {
      body: { email: 'not-an-email', mode: 'signup', nickname: 'Valid' },
    });
    assertError(invalidEmail, 400, 'invalid_email');

    const missingNickname = await ctx.request('POST', '/v1/auth/email/request', {
      body: { email: 'valid@example.com', mode: 'signup' },
    });
    assertError(missingNickname, 400, 'nickname_required');

    const wrongContentType = await ctx.request('POST', '/v1/auth/email/request', {
      rawBody: JSON.stringify({
        email: 'valid@example.com',
        mode: 'signup',
        nickname: 'Valid',
      }),
      contentType: 'text/plain',
    });
    assertError(wrongContentType, 415, 'unsupported_media_type');

    const oversized = await ctx.request('POST', '/v1/auth/email/request', {
      body: {
        email: 'big@example.com',
        mode: 'signup',
        nickname: 'Big',
        padding: 'x'.repeat(33 * 1024),
      },
    });
    assertError(oversized, 413, 'payload_too_large');

    const missingRoute = await ctx.request('GET', '/v1/unknown');
    assertError(missingRoute, 404, 'not_found');

    const wrongMethod = await ctx.request('GET', '/v1/auth/email/request');
    assertError(wrongMethod, 405, 'method_not_allowed');
    assert.equal(wrongMethod.headers.get('allow'), 'POST');

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 0);
    assert.equal(db.sessions.length, 0);
    assert.equal(db.challenges.length, 0);
    assert.equal((await ctx.readOutbox()).length, 0);
  });
});

test('Resend delivery is used when configured, and provider failures return 503 without a usable challenge', async () => {
  const calls = [];
  let fail = false;
  const fetchImpl = async (url, init) => {
    calls.push({ url, init });
    if (fail) {
      return new Response(JSON.stringify({ message: 'provider down' }), {
        status: 502,
        headers: { 'content-type': 'application/json' },
      });
    }
    return new Response(JSON.stringify({ id: 'email_123' }), {
      status: 200,
      headers: { 'content-type': 'application/json' },
    });
  };

  await withServer(
    {
      env: {
        AUTH_DEV_OUTBOX: '1',
        RESEND_API_KEY: 're_test_key',
        AUTH_EMAIL_FROM: 'FinFlow <no-reply@example.com>',
      },
      fetchImpl,
    },
    async (ctx) => {
      const health = await ctx.request('GET', '/health');
      assert.equal(health.status, 200);
      assert.deepEqual(health.json, {
        ok: true,
        service: 'finflow-auth',
        emailConfigured: true,
      });

      const email = 'resend@example.com';
      const request = await requestCode(ctx, {
        email,
        mode: 'signup',
        nickname: 'Resend',
      });
      assert.equal(request.status, 200, request.text);
      assert.equal(calls.length, 1);
      const call = calls[0];
      assert.equal(call.url, 'https://api.resend.com/emails');
      assert.equal(call.init.method, 'POST');
      assert.equal(call.init.headers.Authorization, 'Bearer re_test_key');
      assert.equal(call.init.headers['Content-Type'], 'application/json');
      const payload = JSON.parse(call.init.body);
      assert.equal(payload.from, 'FinFlow <no-reply@example.com>');
      assert.deepEqual(payload.to, [email]);
      assert.equal(payload.subject, 'FinFlow 验证码');
      assert.ok(payload.text.includes('10 分钟内有效'));
      assert.ok(payload.text.includes('你正在创建 FinFlow 账户。'));
      const match = /验证码：(\d{6})/.exec(payload.text);
      assert.ok(match, 'Resend text must contain the generated code');
      assert.ok(payload.html.includes(match[1]), 'HTML must contain the generated code');
      assert.ok(!request.text.includes(match[1]), 'the code must not be returned by the API');

      const verify = await verifyCode(ctx, {
        email,
        code: match[1],
        mode: 'signup',
      });
      assert.equal(verify.status, 200, verify.text);
      assert.equal(verify.json.isNewUser, true);
      assert.deepEqual(await ctx.readOutbox(), [], 'Resend takes precedence over the dev outbox');

      fail = true;
      const failedEmail = 'resend-failure@example.com';
      const failed = await requestCode(ctx, {
        email: failedEmail,
        mode: 'signup',
        nickname: 'Failure',
      });
      assertError(failed, 503, 'email_send_failed');
      const db = await ctx.readDb();
      assert.equal(db.accounts.length, 1);
      assert.equal(
        db.challenges.some((challenge) => challenge.email === failedEmail),
        false,
        'a failed delivery must not leave a usable challenge',
      );
      assert.equal(calls.length, 2);
      assert.deepEqual(await ctx.readOutbox(), []);
    },
  );
});

test('missing email configuration returns 503 email_unavailable and stores no challenge', async () => {
  await withServer({ env: { AUTH_DEV_OUTBOX: '0' } }, async (ctx) => {
    const health = await ctx.request('GET', '/health');
    assert.equal(health.status, 200);
    assert.equal(health.json.emailConfigured, false);

    const request = await requestCode(ctx, {
      email: 'unavailable@example.com',
      mode: 'signup',
      nickname: 'Unavailable',
    });
    assertError(request, 503, 'email_unavailable');

    const db = await ctx.readDb();
    assert.equal(db.accounts.length, 0);
    assert.equal(db.sessions.length, 0);
    assert.equal(db.challenges.length, 0);
    assert.deepEqual(await ctx.readOutbox(), []);
  });
});

test('per-IP rate limiting rejects excess sends and recovers when the window passes', async () => {
  await withServer(
    { env: { AUTH_RATE_LIMIT_MAX: '2', AUTH_RATE_LIMIT_WINDOW_MS: '60000' } },
    async (ctx) => {
      for (let index = 0; index < 2; index += 1) {
        const response = await requestCode(ctx, {
          email: `rate-${index}@example.com`,
          mode: 'signup',
          nickname: 'Rate',
        });
        assert.equal(response.status, 200, response.text);
      }
      assert.equal((await ctx.readOutbox()).length, 2);

      const limited = await requestCode(ctx, {
        email: 'rate-2@example.com',
        mode: 'signup',
        nickname: 'Rate',
      });
      const limitedError = assertError(limited, 429, 'rate_limited');
      assert.equal(limitedError.retryAfter, 60);
      assert.equal(limited.headers.get('retry-after'), '60');
      assert.equal((await ctx.readOutbox()).length, 2);

      advance(ctx, 59_000);
      const stillLimited = await requestCode(ctx, {
        email: 'rate-3@example.com',
        mode: 'signup',
        nickname: 'Rate',
      });
      const stillLimitedError = assertError(stillLimited, 429, 'rate_limited');
      assert.equal(stillLimitedError.retryAfter, 1);
      assert.equal((await ctx.readOutbox()).length, 2);

      advance(ctx, 1_000);
      const recovered = await requestCode(ctx, {
        email: 'rate-4@example.com',
        mode: 'signup',
        nickname: 'Rate',
      });
      assert.equal(recovered.status, 200, recovered.text);
      assert.equal((await ctx.readOutbox()).length, 3);

      const db = await ctx.readDb();
      assert.equal(db.challenges.length, 3);
    },
  );
});

test('turning email delivery off invalidates a previously issued challenge for the key', async () => {
  const dataDir = await mkdtemp(path.join(tmpdir(), 'finflow-auth-unavailable-'));
  const clock = { now: START_MS };
  let server;
  try {
    server = await launchAuthServer({ dataDir, clock });
    const email = 'stale-challenge@example.com';
    const first = await requestCode(ctxOf(server), {
      email,
      mode: 'signup',
      nickname: 'Stale',
    });
    assert.equal(first.status, 200, first.text);
    assert.equal((await server.readDb()).challenges.length, 1);
    const oldCode = (await server.latestMail(email)).code;
    await server.close();

    server = await launchAuthServer({
      dataDir,
      clock,
      env: { AUTH_DEV_OUTBOX: '0' },
    });
    const second = await requestCode(ctxOf(server), {
      email,
      mode: 'signup',
      nickname: 'Stale',
    });
    assertError(second, 503, 'email_unavailable');

    const db = await server.readDb();
    assert.equal(db.challenges.length, 0, 'no usable challenge may remain when delivery is unavailable');
    assert.equal(db.accounts.length, 0);

    const verify = await verifyCode(ctxOf(server), {
      email,
      code: oldCode,
      mode: 'signup',
    });
    assertError(verify, 404, 'challenge_not_found');
  } finally {
    if (server) await server.close().catch(() => {});
    await rm(dataDir, { recursive: true, force: true });
  }
});

test('state, challenges, sessions and the generated HMAC secret survive a server restart', async () => {
  const dataDir = await mkdtemp(path.join(tmpdir(), 'finflow-auth-restart-'));
  const clock = { now: START_MS };
  let server;
  try {
    server = await launchAuthServer({
      dataDir,
      clock,
      env: { AUTH_SECRET: undefined },
    });

    const email = 'restart@example.com';
    const request = await requestCode(ctxOf(server), {
      email,
      mode: 'signup',
      nickname: 'Restart',
    });
    assert.equal(request.status, 200, request.text);
    const mail = await server.latestMail(email);
    assert.ok(mail);
    const secretFile = await readFile(path.join(dataDir, '.secret'), 'utf8');
    assert.match(secretFile.trim(), /^[0-9a-f]{64}$/);
    const firstDb = await server.readDb();
    assert.equal(firstDb.challenges.length, 1);
    assert.equal(firstDb.accounts.length, 0);
    await server.close();

    server = await launchAuthServer({
      dataDir,
      clock,
      env: { AUTH_SECRET: undefined },
    });
    const secondSecret = await readFile(path.join(dataDir, '.secret'), 'utf8');
    assert.equal(secondSecret, secretFile, 'the same generated secret must be reused');

    const verify = await verifyCode(ctxOf(server), {
      email,
      code: mail.code,
      mode: 'signup',
    });
    assert.equal(
      verify.status,
      200,
      'a challenge issued before restart must verify with the persisted secret',
    );
    assert.equal(verify.json.account.email, email);
    const token = verify.json.token;
    await server.close();

    server = await launchAuthServer({
      dataDir,
      clock,
      env: { AUTH_SECRET: undefined },
    });
    const restored = await ctxOf(server).request('GET', '/v1/auth/session', { token });
    assert.equal(restored.status, 200, 'sessions must survive a server restart');
    assert.equal(restored.json.account.email, email);
  } finally {
    if (server) await server.close().catch(() => {});
    await rm(dataDir, { recursive: true, force: true });
  }
});

/** Minimal request context for a server returned by launchAuthServer. */
function ctxOf(server) {
  return {
    clock: server.clock,
    request: server.request,
    readDb: server.readDb,
    readOutbox: server.readOutbox,
    latestMail: server.latestMail,
  };
}
