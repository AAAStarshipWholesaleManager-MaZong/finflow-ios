import {
  createHash,
  createHmac,
  randomBytes,
  randomInt,
  randomUUID,
  timingSafeEqual,
} from 'node:crypto';

export const EMAIL_MODES = Object.freeze([
  'signin',
  'signup',
  'change_email',
  'delete_account',
]);

const OTP_DOMAIN = 'finflow-otp-v1';

/** Uniformly random six digit code, including codes with leading zeroes. */
export function generateOtp() {
  return randomInt(0, 1_000_000).toString().padStart(6, '0');
}

/** 32 random bytes, transported as an opaque base64url bearer token. */
export function generateSessionToken() {
  return randomBytes(32).toString('base64url');
}

export function generateSessionId() {
  return randomBytes(12).toString('base64url');
}

export function generateAccountId() {
  return randomUUID();
}

export function hashToken(token) {
  return createHash('sha256').update(token, 'utf8').digest('hex');
}

/**
 * HMAC-SHA256 digest of a verification code, bound to the challenge key and
 * mode so a digest cannot be replayed in another context.
 */
export function hashOtp(secret, { email, mode, code }) {
  return createHmac('sha256', secret)
    .update(`${OTP_DOMAIN}\0${mode}\0${email}\0${code}`, 'utf8')
    .digest('hex');
}

/** Constant-time comparison of a candidate code with a stored digest. */
export function verifyOtpHash(secret, { email, mode, code, expectedHash }) {
  if (typeof expectedHash !== 'string' || !/^[0-9a-f]{64}$/.test(expectedHash)) {
    return false;
  }
  const actual = Buffer.from(hashOtp(secret, { email, mode, code }), 'hex');
  const expected = Buffer.from(expectedHash, 'hex');
  return actual.length === expected.length && timingSafeEqual(actual, expected);
}
