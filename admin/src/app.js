import fs from 'node:fs';
import path from 'node:path';
import {
  SESSION_COOKIE,
  buildSessionCookie,
  clearSessionCookie,
  createSession,
  hashPassword,
  hashToken,
  isValidEmail,
  LoginRateLimiter,
  normalizeEmail,
  parseCookies,
  validatePassword,
  verifyPassword
} from './auth.js';

const MAX_BODY_BYTES = 64 * 1024;
const JSON_TYPE = /^application\/(?:[\w.+-]+\+)?json(?:\s*;|$)/i;
const ADMIN_HEADER = 'x-finflow-admin';

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml; charset=utf-8',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8'
};

const CSP = [
  "default-src 'self'",
  "img-src 'self' data:",
  "style-src 'self' 'unsafe-inline'",
  "script-src 'self'",
  "connect-src 'self'",
  "font-src 'self'",
  "object-src 'none'",
  "base-uri 'none'",
  "frame-ancestors 'none'",
  "form-action 'self'"
].join('; ');

function setSecurityHeaders(res, html = false) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=(), payment=()');
  res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
  res.setHeader('Content-Security-Policy', CSP);
  if (html) res.setHeader('Cache-Control', 'no-cache');
}

function sendJson(res, status, payload, headers = {}) {
  const body = Buffer.from(JSON.stringify(payload), 'utf8');
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Content-Length', body.length);
  res.setHeader('Cache-Control', 'no-store');
  for (const [name, value] of Object.entries(headers)) res.setHeader(name, value);
  res.end(body);
}

function sendError(res, status, code, message, extra = {}) {
  sendJson(res, status, { error: { code, message, ...extra } });
}

function requestIp(req) {
  return req.socket?.remoteAddress ?? 'unknown';
}

function sameOrigin(req) {
  const origin = req.headers.origin;
  if (!origin) return true;
  try {
    const parsed = new URL(origin);
    return parsed.host === req.headers.host;
  } catch {
    return false;
  }
}

function requireBrowserGuard(req, res) {
  if (!sameOrigin(req)) {
    sendError(res, 403, 'origin_not_allowed', 'Origin not allowed');
    return false;
  }
  if (req.headers[ADMIN_HEADER] !== '1') {
    sendError(res, 403, 'missing_guard_header', 'Missing console request header');
    return false;
  }
  return true;
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    let tooLarge = false;
    req.on('data', (chunk) => {
      if (tooLarge) return;
      size += chunk.length;
      if (size > MAX_BODY_BYTES) {
        tooLarge = true;
        const error = new Error('Payload too large');
        error.code = 'payload_too_large';
        reject(error);
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      if (tooLarge) return;
      resolve(Buffer.concat(chunks).toString('utf8'));
    });
    req.on('error', (error) => reject(error));
  });
}

async function readJson(req) {
  const type = req.headers['content-type'] ?? '';
  if (type && !JSON_TYPE.test(type)) {
    const error = new Error('Unsupported media type');
    error.code = 'unsupported_media_type';
    throw error;
  }
  const raw = await readBody(req);
  if (!raw.trim()) return {};
  try {
    const parsed = JSON.parse(raw);
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      const error = new Error('JSON body must be an object');
      error.code = 'invalid_request';
      throw error;
    }
    return parsed;
  } catch (error) {
    if (error.code) throw error;
    const invalid = new Error('Invalid JSON');
    invalid.code = 'invalid_json';
    throw invalid;
  }
}

function parsePositiveInt(value, fallback, max) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 0) return fallback;
  return Math.min(Math.trunc(parsed), max);
}

function resolveProject(db, config, query) {
  const slug = query.get('project') || config.defaultProjectSlug;
  return db.getProjectBySlug(slug);
}

function syncErrorResponse(res, error) {
  const messages = {
    supabase_not_configured: 'Supabase 未配置',
    supabase_unauthorized: 'Supabase 管理密钥无效',
    supabase_unreachable: '无法连接 Supabase',
    supabase_invalid_response: 'Supabase 返回异常',
    supabase_error: 'Supabase 同步失败'
  };
  const status = error.code === 'supabase_not_configured' ? 503 : 502;
  sendError(res, status, error.code ?? 'sync_failed', messages[error.code] ?? '同步失败');
}

export function createRequestHandler({ config, db, syncManager, logger = console }) {
  const publicDir = path.resolve(config.publicDir);
  const loginLimiter = new LoginRateLimiter();
  const dummyHash = hashPassword('not-a-real-admin-password');
  const noop = () => {};
  logger.info ??= noop;
  logger.warn ??= noop;
  logger.error ??= noop;
  logger.debug ??= noop;

  function getSession(req) {
    const cookies = parseCookies(req.headers.cookie);
    const token = cookies[SESSION_COOKIE];
    if (!token || token.length < 20 || token.length > 200) return null;
    const tokenHash = hashToken(token);
    const session = db.findAdminSession(tokenHash);
    if (!session) return null;
    if (Date.parse(session.expiresAt) <= Date.now()) {
      db.deleteAdminSession(tokenHash);
      return null;
    }
    db.touchAdminSession(tokenHash);
    return { ...session, token };
  }

  function authRequired(req, res) {
    const session = getSession(req);
    if (!session) {
      sendError(res, 401, 'unauthorized', 'Please sign in');
      return null;
    }
    return session;
  }

  function serveStatic(req, res, pathname) {
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.statusCode = 405;
      res.setHeader('Allow', 'GET, HEAD');
      setSecurityHeaders(res);
      res.end();
      return;
    }
    let relative;
    try {
      relative = decodeURIComponent(pathname);
    } catch {
      res.statusCode = 400;
      setSecurityHeaders(res);
      res.end();
      return;
    }
    if (relative === '/' || relative === '') relative = '/index.html';
    const target = path.resolve(publicDir, `.${relative}`);
    if (target !== publicDir && !target.startsWith(`${publicDir}${path.sep}`)) {
      res.statusCode = 404;
      setSecurityHeaders(res);
      res.end();
      return;
    }
    let stat;
    try {
      stat = fs.statSync(target);
    } catch {
      stat = null;
    }
    if (!stat || !stat.isFile()) {
      res.statusCode = 404;
      res.setHeader('Content-Type', 'text/plain; charset=utf-8');
      setSecurityHeaders(res);
      res.end('Not found');
      return;
    }
    const ext = path.extname(target).toLowerCase();
    const isHtml = ext === '.html';
    setSecurityHeaders(res, isHtml);
    res.statusCode = 200;
    res.setHeader('Content-Type', MIME_TYPES[ext] ?? 'application/octet-stream');
    res.setHeader('Content-Length', stat.size);
    res.setHeader('Cache-Control', ext === '.html' ? 'no-cache' : 'public, max-age=300');
    if (req.method === 'HEAD') {
      res.end();
      return;
    }
    fs.createReadStream(target).on('error', () => {
      if (!res.headersSent) {
        res.statusCode = 500;
        res.end();
      } else {
        res.destroy();
      }
    }).pipe(res);
  }

  async function handleApi(req, res, url) {
    const { pathname, searchParams } = url;
    setSecurityHeaders(res);

    if (pathname === '/api/admin/status' && req.method === 'GET') {
      const sync = syncManager.status();
      sendJson(res, 200, {
        needsSetup: !db.hasAdmin(),
        supabase: {
          configured: sync.configured,
          lastSyncedAt: sync.lastSyncedAt,
          lastAttemptAt: sync.lastAttemptAt,
          lastError: sync.lastError,
          userCount: sync.userCount,
          accountCount: sync.accountCount,
          syncing: sync.syncing,
          intervalMs: sync.intervalMs
        }
      });
      return;
    }

    if (pathname === '/api/admin/setup' && req.method === 'POST') {
      if (!requireBrowserGuard(req, res)) return;
      if (db.hasAdmin()) {
        sendError(res, 409, 'already_configured', 'Admin is already configured');
        return;
      }
      const body = await readJson(req);
      const email = normalizeEmail(body.email);
      if (!isValidEmail(email)) {
        sendError(res, 400, 'invalid_email', 'Invalid email');
        return;
      }
      const passwordProblem = validatePassword(body.password);
      if (passwordProblem) {
        sendError(res, 400, passwordProblem, 'Password must be 10-200 characters');
        return;
      }
      let admin;
      try {
        admin = db.createAdmin(email, hashPassword(body.password));
      } catch (error) {
        if (String(error.message).includes('UNIQUE')) {
          sendError(res, 409, 'already_configured', 'Admin is already configured');
          return;
        }
        throw error;
      }
      const session = createSession(db, {
        adminId: admin.id,
        userAgent: req.headers['user-agent'],
        config
      });
      const cookie = buildSessionCookie(config, session.token, Math.floor(config.sessionTtlMs / 1000));
      sendJson(res, 201, { admin: { email: admin.email, createdAt: admin.createdAt } }, {
        'Set-Cookie': cookie
      });
      return;
    }

    if (pathname === '/api/admin/login' && req.method === 'POST') {
      if (!requireBrowserGuard(req, res)) return;
      const body = await readJson(req);
      const email = normalizeEmail(body.email);
      const password = typeof body.password === 'string' ? body.password : '';
      const key = `${requestIp(req)}|${email}`;
      const limit = loginLimiter.check(key);
      if (!limit.allowed) {
        res.setHeader('Retry-After', String(limit.retryAfter));
        sendError(res, 429, 'rate_limited', 'Too many attempts', { retryAfter: limit.retryAfter });
        return;
      }
      if (!isValidEmail(email) || !password) {
        loginLimiter.fail(key);
        sendError(res, 401, 'invalid_credentials', 'Invalid email or password');
        return;
      }
      const admin = db.findAdminByEmail(email);
      const ok = admin
        ? verifyPassword(password, admin.password_hash)
        : verifyPassword(password, dummyHash) && false;
      if (!ok) {
        loginLimiter.fail(key);
        sendError(res, 401, 'invalid_credentials', 'Invalid email or password');
        return;
      }
      loginLimiter.succeed(key);
      db.deleteExpiredAdminSessions();
      const session = createSession(db, {
        adminId: admin.id,
        userAgent: req.headers['user-agent'],
        config
      });
      const cookie = buildSessionCookie(config, session.token, Math.floor(config.sessionTtlMs / 1000));
      sendJson(res, 200, { admin: { email: admin.email, createdAt: admin.created_at ?? admin.createdAt } }, {
        'Set-Cookie': cookie
      });
      return;
    }

    // Every other admin route is authenticated and state-changing routes need
    // both the guard header and a same-origin request.
    const session = authRequired(req, res);
    if (!session) return;
    const stateChange = !['GET', 'HEAD', 'OPTIONS'].includes(req.method);
    if (stateChange && !requireBrowserGuard(req, res)) return;

    if (pathname === '/api/admin/session' && req.method === 'GET') {
      sendJson(res, 200, {
        admin: { email: session.email, expiresAt: session.expiresAt }
      });
      return;
    }

    if (pathname === '/api/admin/logout' && req.method === 'POST') {
      db.deleteAdminSession(session.tokenHash);
      sendJson(res, 200, { ok: true }, { 'Set-Cookie': clearSessionCookie(config) });
      return;
    }

    if (pathname === '/api/admin/sync' && req.method === 'POST') {
      try {
        await syncManager.syncNow();
      } catch (error) {
        logger.warn(`Manual sync failed: ${error.message}`);
        syncErrorResponse(res, error);
        return;
      }
      sendJson(res, 200, { ok: true, supabase: syncManager.status() });
      return;
    }

    if (pathname === '/api/admin/sync' && req.method === 'GET') {
      sendJson(res, 200, { supabase: syncManager.status() });
      return;
    }

    if (pathname === '/api/admin/projects' && req.method === 'GET') {
      sendJson(res, 200, { projects: db.listProjects() });
      return;
    }

    if (pathname === '/api/admin/projects' && req.method === 'POST') {
      const body = await readJson(req);
      const name = typeof body.name === 'string' ? body.name.trim() : '';
      const description = typeof body.description === 'string' ? body.description.trim() : '';
      const accent = typeof body.accent === 'string' && /^#[0-9a-fA-F]{6}$/.test(body.accent)
        ? body.accent.toUpperCase()
        : '#5AD9F5';
      if (!name || name.length > 40) {
        sendError(res, 400, 'invalid_name', 'Project name must be 1-40 characters');
        return;
      }
      if (description.length > 200) {
        sendError(res, 400, 'invalid_description', 'Description must be at most 200 characters');
        return;
      }
      const project = db.createProject({ name, description, accent, status: 'active', sourceType: 'pending' });
      sendJson(res, 201, { project });
      return;
    }

    if (pathname === '/api/admin/overview' && req.method === 'GET') {
      const project = resolveProject(db, config, searchParams);
      if (!project) {
        sendError(res, 404, 'project_not_found', 'Project not found');
        return;
      }
      syncManager.ensureFresh();
      sendJson(res, 200, {
        project,
        ...db.overview(project.id),
        supabase: syncManager.status()
      });
      return;
    }

    if (pathname === '/api/admin/users' && req.method === 'GET') {
      const project = resolveProject(db, config, searchParams);
      if (!project) {
        sendError(res, 404, 'project_not_found', 'Project not found');
        return;
      }
      const filter = ['all', 'verified', 'unverified', 'synced', 'carded'].includes(searchParams.get('filter'))
        ? searchParams.get('filter')
        : 'all';
      const sort = ['recent', 'created', 'email', 'cards'].includes(searchParams.get('sort'))
        ? searchParams.get('sort')
        : 'recent';
      syncManager.ensureFresh();
      const result = db.listUsers({
        projectId: project.id,
        query: searchParams.get('q') ?? '',
        filter,
        sort,
        limit: parsePositiveInt(searchParams.get('limit'), 100, 100),
        offset: parsePositiveInt(searchParams.get('offset'), 0, 1_000_000)
      });
      sendJson(res, 200, {
        project,
        ...result,
        supabase: syncManager.status()
      });
      return;
    }

    const userMatch = pathname.match(/^\/api\/admin\/users\/([^/]+)$/);
    if (userMatch && req.method === 'GET') {
      const project = resolveProject(db, config, searchParams);
      if (!project) {
        sendError(res, 404, 'project_not_found', 'Project not found');
        return;
      }
      syncManager.ensureFresh();
      let id;
      try {
        id = decodeURIComponent(userMatch[1]);
      } catch {
        sendError(res, 400, 'invalid_user_id', 'Invalid user id');
        return;
      }
      const user = db.getUser(project.id, id);
      if (!user) {
        sendError(res, 404, 'user_not_found', 'User not found');
        return;
      }
      sendJson(res, 200, { project, user, supabase: syncManager.status() });
      return;
    }

    if (pathname === '/api/admin/cards' && req.method === 'GET') {
      const project = resolveProject(db, config, searchParams);
      if (!project) {
        sendError(res, 404, 'project_not_found', 'Project not found');
        return;
      }
      syncManager.ensureFresh();
      const cards = db.listAccounts({
        projectId: project.id,
        query: searchParams.get('q') ?? '',
        userId: searchParams.get('user') ?? ''
      });
      sendJson(res, 200, { project, cards, supabase: syncManager.status() });
      return;
    }

    sendError(res, 404, 'not_found', 'Not found');
  }

  return async function handle(req, res) {
    try {
      const host = req.headers.host;
      if (!host) {
        sendError(res, 400, 'bad_request', 'Missing Host header');
        return;
      }
      const url = new URL(req.url ?? '/', `http://${host}`);
      if (url.pathname.startsWith('/api/')) {
        await handleApi(req, res, url);
        return;
      }
      if (url.pathname === '/admin' || url.pathname.startsWith('/admin/')) {
        // The console is the site root. Keep the old path harmless.
        res.statusCode = 302;
        res.setHeader('Location', '/');
        res.end();
        return;
      }
      serveStatic(req, res, url.pathname);
    } catch (error) {
      if (error.code === 'payload_too_large') {
        sendError(res, 413, 'payload_too_large', 'Request body is too large');
        return;
      }
      if (error.code === 'unsupported_media_type') {
        sendError(res, 415, 'unsupported_media_type', 'Expected application/json');
        return;
      }
      if (error.code === 'invalid_json' || error.code === 'invalid_request') {
        sendError(res, 400, error.code, 'Invalid JSON body');
        return;
      }
      logger.error(error);
      if (!res.headersSent) {
        sendError(res, 500, 'internal_error', 'Internal error');
      } else {
        res.destroy();
      }
    }
  };
}
