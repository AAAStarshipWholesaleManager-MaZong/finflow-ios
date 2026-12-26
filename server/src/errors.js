/**
 * An error that is safe to expose to an API client.
 *
 * `persistState` is used by store transactions for the one case where a failed
 * request still mutates state: incrementing a verification attempt counter
 * before rejecting the request.
 */
export class HttpError extends Error {
  constructor(status, code, message, options = {}) {
    super(message);
    this.name = 'HttpError';
    this.status = status;
    this.code = code;
    if (Number.isInteger(options.retryAfter)) {
      this.retryAfter = Math.max(1, options.retryAfter);
    }
    if (options.persistState === true) {
      this.persistState = true;
    }
    if (options.closeConnection === true) {
      this.closeConnection = true;
    }
    if (options.headers && typeof options.headers === 'object') {
      this.headers = { ...options.headers };
    }
  }
}

export function invalidRequest(message = 'The request could not be processed.') {
  return new HttpError(400, 'invalid_request', message);
}

export function unauthorized(code = 'unauthorized') {
  return new HttpError(
    401,
    code,
    code === 'session_expired'
      ? 'Your session has expired. Please sign in again.'
      : 'Authentication is required.',
  );
}

export function forbidden(message = 'You do not have permission to perform this action.') {
  return new HttpError(403, 'forbidden', message);
}
