/** Exact decimal helpers. Balances are stored and transferred as strings. */

const DECIMAL_RE = /^-?\d+(?:\.\d+)?$/;

export function normalizeDecimal(value, fallback = '0') {
  let source = value;
  if (typeof source === 'number') {
    source = Number.isFinite(source) ? String(source) : fallback;
  }
  if (typeof source !== 'string') return fallback;
  const trimmed = source.trim();
  if (!DECIMAL_RE.test(trimmed) || trimmed.length > 40) return fallback;

  const negative = trimmed.startsWith('-');
  const unsigned = negative ? trimmed.slice(1) : trimmed;
  let [integer, fraction = ''] = unsigned.split('.');
  integer = integer.replace(/^0+(?=\d)/, '');
  fraction = fraction.replace(/0+$/, '');
  const isZero = integer === '0' && fraction === '';
  return `${negative && !isZero ? '-' : ''}${integer}${fraction ? `.${fraction}` : ''}`;
}

function splitDecimal(value) {
  const normalized = normalizeDecimal(value);
  const negative = normalized.startsWith('-');
  const [integer, fraction = ''] = (negative ? normalized.slice(1) : normalized).split('.');
  return { negative, integer, fraction };
}

/** Converts a decimal string to integer minor units, rounding half away from zero. */
export function toMinorUnits(value, scale = 2) {
  const { negative, integer, fraction } = splitDecimal(value);
  const digits = fraction.padEnd(scale + 1, '0');
  let minor = BigInt(`${integer}${digits.slice(0, scale)}`);
  if (Number(digits[scale]) >= 5) minor += 1n;
  return negative ? -minor : minor;
}

export function fromMinorUnits(value, scale = 2, fixed = false) {
  const negative = value < 0n;
  const digits = (negative ? -value : value).toString().padStart(scale + 1, '0');
  const integer = digits.slice(0, -scale);
  const fraction = digits.slice(-scale);
  if (negative && value !== 0n) return `-${integer}.${fraction}`;
  return fixed ? `${integer}.${fraction}` : `${integer}${fraction ? `.${fraction}` : ''}`;
}

export function sumDecimals(values, scale = 2) {
  let total = 0n;
  for (const value of values) total += toMinorUnits(value, scale);
  return fromMinorUnits(total, scale, true);
}

export function formatSignedDecimal(value, scale = 2) {
  const minor = toMinorUnits(value, scale);
  return fromMinorUnits(minor, scale, true);
}
