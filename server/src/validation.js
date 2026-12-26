import { EMAIL_MODES } from './security.js';
import { HttpError } from './errors.js';

const MODE_SET = new Set(EMAIL_MODES);
const PATCH_FIELDS = new Set([
  'nickname',
  'bio',
  'birthday',
  'country',
  'city',
  'timezone',
]);

const LOCAL_PART_RE = /^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+$/;
const DOMAIN_LABEL_RE = /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/;
const BIRTHDAY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

export function isPlainObject(value) {
  return value !== null && typeof value === 'object' && !Array.isArray(value);
}

export function isValidMode(value) {
  return typeof value === 'string' && MODE_SET.has(value);
}

/**
 * Trim, lowercase and validate an ASCII email address.
 * Returns the normalized address, or null when it is not acceptable.
 */
export function normalizeEmail(raw) {
  if (typeof raw !== 'string') return null;
  const email = raw.trim().toLowerCase();
  if (email.length < 3 || email.length > 254) return null;

  const at = email.indexOf('@');
  if (at <= 0 || at !== email.lastIndexOf('@')) return null;
  const local = email.slice(0, at);
  const domain = email.slice(at + 1);
  if (local.length > 64 || domain.length > 253) return null;
  if (local.startsWith('.') || local.endsWith('.') || local.includes('..')) return null;
  if (!LOCAL_PART_RE.test(local)) return null;

  const labels = domain.split('.');
  if (labels.length < 2) return null;
  for (const label of labels) {
    if (!DOMAIN_LABEL_RE.test(label)) return null;
  }
  return email;
}

/** Count user-visible characters rather than UTF-16 code units. */
export function characterLength(value) {
  return [...value].length;
}

/**
 * Nicknames are stored trimmed. Missing/empty and too-long values get
 * different error codes because the iOS client localizes both messages.
 */
export function normalizeNickname(raw) {
  if (typeof raw !== 'string') {
    // Missing/empty means "required"; a present non-string is invalid input.
    return { ok: false, reason: raw === undefined ? 'required' : 'invalid' };
  }
  const value = raw.trim();
  if (value.length === 0) return { ok: false, reason: 'required' };
  if (characterLength(value) > 40) return { ok: false, reason: 'too_long' };
  return { ok: true, value };
}

export function nicknameError(reason) {
  if (reason === 'required') {
    return new HttpError(400, 'nickname_required', 'A nickname is required.');
  }
  return new HttpError(400, 'invalid_nickname', 'Nickname must be between 1 and 40 characters.');
}

/** Optional session label supplied with a sign-in/sign-up verification. */
export function normalizeDeviceName(raw) {
  if (raw === undefined || raw === null) return { ok: true, value: null };
  if (typeof raw !== 'string') return { ok: false };
  const value = raw.trim();
  if (value.length === 0) return { ok: true, value: null };
  if (characterLength(value) > 80) return { ok: false };
  return { ok: true, value };
}

function isLeapYear(year) {
  return year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
}

export function isValidBirthday(value) {
  if (typeof value !== 'string') return false;
  const match = BIRTHDAY_RE.exec(value);
  if (!match) return false;
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  if (month < 1 || month > 12 || day < 1) return false;
  const daysInMonth = [
    31,
    isLeapYear(year) ? 29 : 28,
    31,
    30,
    31,
    30,
    31,
    31,
    30,
    31,
    30,
    31,
  ][month - 1];
  return day <= daysInMonth;
}

/** Node ships ICU, so Intl is an authoritative IANA time-zone check. */
export function isValidIanaTimeZone(value) {
  if (typeof value !== 'string' || value.length === 0 || value.length > 100) {
    return false;
  }
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: value }).format(new Date(0));
    return true;
  } catch {
    return false;
  }
}

function profileFieldError(code, message) {
  return new HttpError(400, code, message);
}

/**
 * Validate PATCH /v1/me against the allow-list. Email and role are deliberately
 * rejected here; changing an email requires the OTP flow.
 */
export function validateProfilePatch(body) {
  if (Object.hasOwn(body, 'email') || Object.hasOwn(body, 'role')) {
    throw new HttpError(
      400,
      'immutable_field',
      'Email and role cannot be changed through this endpoint.',
    );
  }
  for (const key of Object.keys(body)) {
    if (!PATCH_FIELDS.has(key)) {
      throw new HttpError(400, 'unknown_field', 'The request contains an unsupported profile field.');
    }
  }

  const updates = {};

  if (Object.hasOwn(body, 'nickname')) {
    const result = normalizeNickname(body.nickname);
    if (!result.ok) throw nicknameError(result.reason);
    updates.nickname = result.value;
  }

  if (Object.hasOwn(body, 'bio')) {
    if (typeof body.bio !== 'string' || characterLength(body.bio) > 300) {
      throw profileFieldError('invalid_bio', 'Bio must be a string of at most 300 characters.');
    }
    updates.bio = body.bio;
  }

  if (Object.hasOwn(body, 'birthday')) {
    if (body.birthday !== null && !isValidBirthday(body.birthday)) {
      throw profileFieldError('invalid_birthday', 'Birthday must be a valid YYYY-MM-DD date or null.');
    }
    updates.birthday = body.birthday;
  }

  if (Object.hasOwn(body, 'country')) {
    if (typeof body.country !== 'string' || characterLength(body.country) > 60) {
      throw profileFieldError('invalid_country', 'Country must be a string of at most 60 characters.');
    }
    updates.country = body.country;
  }

  if (Object.hasOwn(body, 'city')) {
    if (typeof body.city !== 'string' || characterLength(body.city) > 80) {
      throw profileFieldError('invalid_city', 'City must be a string of at most 80 characters.');
    }
    updates.city = body.city;
  }

  if (Object.hasOwn(body, 'timezone')) {
    if (body.timezone !== null && !isValidIanaTimeZone(body.timezone)) {
      throw profileFieldError('invalid_timezone', 'Timezone must be a valid IANA time zone or null.');
    }
    updates.timezone = body.timezone;
  }

  return updates;
}
