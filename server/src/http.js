import { HttpError } from './errors.js';

export const BODY_LIMIT_BYTES = 32 * 1024;

const JSON_MIME_RE = /^application\/(?:json|[a-z0-9!#$&^_.+-]+\+json)$/i;

export function headerValue(req, name) {
  const value = req.headers[name];
  if (Array.isArray(value)) return value.join(', ');
  return typeof value === 'string' ? value : undefined;
}

export function extractBearerToken(req) {
  const header = headerValue(req, 'authorization');
  if (!header) return null;
  const match = /^Bearer[ \t]+(\S+)$/i.exec(header.trim());
  return match ? match[1] : null;
}

/** Security headers are applied to every response, including errors. */
export function applySecurityHeaders(res) {
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('Pragma', 'no-cache');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader(
    'Content-Security-Policy',
    "default-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  );
  res.setHeader('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  res.setHeader('Cross-Origin-Opener-Policy', 'same-origin');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
  res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
  // Deliberately no Access-Control-Allow-* headers: FinFlow is a native client
  // and this service is not intended to be called from arbitrary web origins.
}

export function sendJson(res, status, payload, extraHeaders = {}) {
  if (res.writableEnded || res.destroyed) return;
  const body = Buffer.from(JSON.stringify(payload), 'utf8');
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Content-Length', String(body.length));
  for (const [name, value] of Object.entries(extraHeaders)) {
    if (value !== undefined && value !== null) res.setHeader(name, value);
  }
  res.end(body);
}

export function methodNotAllowed(methods) {
  return new HttpError(405, 'method_not_allowed', 'Method not allowed for this endpoint.', {
    closeConnection: true,
    headers: { Allow: methods.join(', ') },
  });
}

export function routeNotFound() {
  return new HttpError(404, 'not_found', 'The requested resource was not found.', {
    closeConnection: true,
  });
}

export function errorPayload(error) {
  const detail = { code: error.code, message: error.message };
  if (Number.isInteger(error.retryAfter)) detail.retryAfter = error.retryAfter;
  return { error: detail };
}

function payloadTooLarge() {
  return new HttpError(
    413,
    'payload_too_large',
    'Request body exceeds the 32 KB limit.',
    { closeConnection: true },
  );
}

function assertJsonContentType(req) {
  const header = headerValue(req, 'content-type');
  if (header === undefined || header.trim() === '') {
    // Be liberal for simple local curl requests; native clients send JSON.
    return;
  }
  const mime = header.split(';', 1)[0].trim();
  if (!JSON_MIME_RE.test(mime)) {
    throw new HttpError(415, 'unsupported_media_type', 'Content-Type must be application/json.', {
      closeConnection: true,
    });
  }
}

/**
 * Read a request body with a hard byte limit. The caller is responsible for
 * draining or closing the connection when this rejects before the body ends.
 */
export function readRawBody(req, limit = BODY_LIMIT_BYTES) {
  return new Promise((resolve, reject) => {
    const declaredLength = headerValue(req, 'content-length');
    if (declaredLength !== undefined) {
      const length = Number(declaredLength);
      if (Number.isFinite(length) && length > limit) {
        // Keep an error listener attached while the caller drains/closes.
        req.on('error', () => {});
        reject(payloadTooLarge());
        return;
      }
    }

    let settled = false;
    let total = 0;
    const chunks = [];

    const onData = (chunk) => {
      if (settled) return;
      total += chunk.length;
      if (total > limit) {
        settled = true;
        req.pause();
        reject(payloadTooLarge());
        return;
      }
      chunks.push(chunk);
    };
    const onEnd = () => {
      if (settled) return;
      settled = true;
      resolve(Buffer.concat(chunks));
    };
    const onError = (error) => {
      if (settled) return;
      settled = true;
      reject(error);
    };
    const onAborted = () => {
      if (settled) return;
      settled = true;
      reject(new HttpError(400, 'request_aborted', 'The request was aborted.'));
    };

    req.on('data', onData);
    req.on('end', onEnd);
    req.on('error', onError);
    req.on('aborted', onAborted);
  });
}

/** Consume and discard a body (for POST/DELETE routes that do not need it). */
export async function drainBody(req, limit = BODY_LIMIT_BYTES) {
  await readRawBody(req, limit);
}

export function parseJsonObject(buffer) {
  if (buffer.length === 0) {
    throw new HttpError(400, 'invalid_json', 'Request body must contain a JSON object.');
  }

  let text;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(buffer);
  } catch {
    throw new HttpError(400, 'invalid_json', 'Request body must be valid UTF-8 JSON.');
  }
  if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);

  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch {
    throw new HttpError(400, 'invalid_json', 'Request body is not valid JSON.');
  }
  if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
    throw new HttpError(400, 'invalid_request', 'Request body must be a JSON object.');
  }
  return parsed;
}

export async function readJsonBody(req, limit = BODY_LIMIT_BYTES) {
  assertJsonContentType(req);
  const raw = await readRawBody(req, limit);
  return parseJsonObject(raw);
}
