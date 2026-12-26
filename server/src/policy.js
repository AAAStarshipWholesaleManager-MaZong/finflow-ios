/**
 * Public authentication policy that the API contract promises to clients.
 *
 * Enforcement values (code lifetime, session lifetime, cooldown window and
 * request rate limits) can be shortened with environment variables for tests;
 * the values in this file are what normal clients are told to expect.
 */
export const AUTH_POLICY = Object.freeze({
  resendAfterSeconds: 60,
  codeExpiresInSeconds: 600,
  codeTtlMs: 10 * 60 * 1000,
  codeMaxAttempts: 5,
  sessionExpiresInDays: 7,
  sessionTtlMs: 7 * 24 * 60 * 60 * 1000,
  activityTouchIntervalMs: 60 * 1000,
  resendCooldownMs: 60 * 1000,
  rateLimitMax: 30,
  rateLimitWindowMs: 60 * 60 * 1000,
  // Expired/revoked records stay around briefly so verification can still
  // answer `code_expired` / `session_expired` instead of "not found".
  cleanupRetentionMs: 24 * 60 * 60 * 1000,
});
