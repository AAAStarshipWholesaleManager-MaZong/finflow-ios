import http from 'node:http';
import { loadConfig } from './config.js';
import { StateStore } from './store.js';
import { createEmailSender } from './email.js';
import { SlidingWindowRateLimiter } from './rate-limit.js';
import { AuthService } from './auth-service.js';
import { HttpError } from './errors.js';
import {
  applySecurityHeaders,
  drainBody,
  errorPayload,
  extractBearerToken,
  headerValue,
  methodNotAllowed,
  readJsonBody,
  routeNotFound,
  sendJson,
} from './http.js';

const SESSION_REVOKE_RE = /^\/v1\/auth\/sessions\/([^/]+)$/;

function respondWithError(req, res, error, logger) {
  let httpError = error instanceof HttpError ? error : null;
  if (!httpError) {
    logger?.error?.('[finflow-auth] Unhandled request error.', error);
    httpError = new HttpError(500, 'internal_error', 'An unexpected error occurred.');
  }

  if (res.writableEnded || res.destroyed) return;

  const headers = { ...(httpError.headers ?? {}) };
  if (Number.isInteger(httpError.retryAfter)) {
    headers['Retry-After'] = String(httpError.retryAfter);
  }
  if (httpError.status === 401) {
    headers['WWW-Authenticate'] = 'Bearer realm="finflow-auth"';
  }
  if (httpError.closeConnection || httpError.status === 413) {
    headers.Connection = 'close';
    // Drain whatever remains so the client can read the JSON error response.
    req.resume();
  }

  sendJson(res, httpError.status, errorPayload(httpError), headers);
}

function createRequestHandler({ service, emailSender, logger }) {
  return async function handleRequest(req, res) {
    applySecurityHeaders(res);

    try {
      // Eligible expired/revoked records are purged before handling any route.
      await service.cleanup();

      const method = req.method ?? 'GET';
      const pathname = new URL(req.url ?? '/', 'http://localhost').pathname;
      const token = extractBearerToken(req);

      if (pathname === '/health') {
        if (method !== 'GET') throw methodNotAllowed(['GET']);
        return sendJson(res, 200, {
          ok: true,
          service: 'finflow-auth',
          emailConfigured: emailSender.emailConfigured,
        });
      }

      if (pathname === '/v1/auth/email/request') {
        if (method !== 'POST') throw methodNotAllowed(['POST']);
        const body = await readJsonBody(req);
        const result = await service.requestEmailCode(body, {
          ip: req.socket.remoteAddress || 'unknown',
          token,
        });
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/auth/email/verify') {
        if (method !== 'POST') throw methodNotAllowed(['POST']);
        const body = await readJsonBody(req);
        const result = await service.verifyEmailCode(body, {
          token,
          userAgent: headerValue(req, 'user-agent'),
        });
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/auth/session') {
        if (method !== 'GET') throw methodNotAllowed(['GET']);
        const result = await service.getSession(token);
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/auth/signout') {
        if (method !== 'POST') throw methodNotAllowed(['POST']);
        await drainBody(req);
        const result = await service.signOut(token);
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/auth/sessions/touch') {
        if (method !== 'POST') throw methodNotAllowed(['POST']);
        await drainBody(req);
        const result = await service.touchSession(token);
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/auth/sessions') {
        if (method !== 'GET') throw methodNotAllowed(['GET']);
        const result = await service.listSessions(token);
        return sendJson(res, 200, result);
      }

      if (pathname === '/v1/me') {
        if (method === 'GET') {
          const result = await service.getMe(token);
          return sendJson(res, 200, result);
        }
        if (method === 'PATCH') {
          const body = await readJsonBody(req);
          const result = await service.updateMe(token, body);
          return sendJson(res, 200, result);
        }
        // Account deletion intentionally lives behind the email OTP flow.
        throw methodNotAllowed(['GET', 'PATCH']);
      }

      const revokeMatch = SESSION_REVOKE_RE.exec(pathname);
      if (revokeMatch) {
        if (method !== 'DELETE') throw methodNotAllowed(['DELETE']);
        await drainBody(req);
        let id;
        try {
          id = decodeURIComponent(revokeMatch[1]);
        } catch {
          throw new HttpError(404, 'session_not_found', 'Session not found.');
        }
        const result = await service.revokeSession(token, id);
        return sendJson(res, 200, result);
      }

      throw routeNotFound();
    } catch (error) {
      respondWithError(req, res, error, logger);
    }
  };
}

/**
 * Build an HTTP server without connecting it. Callers (src/server.js or tests)
 * choose the port and own the server lifecycle.
 */
export async function createApp({
  env = process.env,
  now = () => Date.now(),
  logger = console,
  fetchImpl = globalThis.fetch,
} = {}) {
  const config = await loadConfig(env);

  const store = new StateStore({ dataDir: config.dataDir });
  await store.init();

  const emailSender = createEmailSender(config, { fetchImpl, logger });
  const rateLimiter = new SlidingWindowRateLimiter({
    limit: config.rateLimitMax,
    windowMs: config.rateLimitWindowMs,
  });
  const service = new AuthService({
    store,
    config,
    emailSender,
    rateLimiter,
    now,
    logger,
  });

  const server = http.createServer(createRequestHandler({ service, emailSender, logger }));
  server.requestTimeout = 15_000;
  server.headersTimeout = 10_000;
  server.keepAliveTimeout = 5_000;

  let closePromise = null;
  function close() {
    if (!closePromise) {
      closePromise = new Promise((resolve, reject) => {
        if (!server.listening) {
          resolve();
          return;
        }
        server.close((error) => {
          if (error && error.code !== 'ERR_SERVER_NOT_RUNNING') reject(error);
          else resolve();
        });
        // Close keep-alive sockets so shutdown and tests do not hang.
        server.closeIdleConnections?.();
      });
    }
    return closePromise;
  }

  return { server, config, store, emailSender, service, close };
}
