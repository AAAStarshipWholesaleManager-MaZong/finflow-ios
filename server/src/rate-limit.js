/**
 * Small in-memory sliding-window limiter keyed by client IP. OTP request
 * attempts are rare, so keeping this in memory is sufficient and avoids
 * turning every failed probe into a disk write. A restart resets the buckets.
 */
export class SlidingWindowRateLimiter {
  constructor({ limit, windowMs }) {
    if (!Number.isInteger(limit) || limit < 1) throw new Error('Rate limit must be >= 1.');
    if (!Number.isInteger(windowMs) || windowMs < 1) {
      throw new Error('Rate limit window must be >= 1ms.');
    }
    this.limit = limit;
    this.windowMs = windowMs;
    this._buckets = new Map();
    this._operations = 0;
  }

  /**
   * Attempt to spend one unit for `key`.
   * @returns {{allowed: boolean, retryAfter?: number, remaining?: number}}
   */
  consume(key, now) {
    const cutoff = now - this.windowMs;
    const previous = this._buckets.get(key) ?? [];
    const recent = previous.filter((timestamp) => timestamp > cutoff);

    if (recent.length >= this.limit) {
      this._buckets.set(key, recent);
      const oldest = Math.min(...recent);
      const retryAfter = Math.max(1, Math.ceil((oldest + this.windowMs - now) / 1000));
      return { allowed: false, retryAfter };
    }

    recent.push(now);
    this._buckets.set(key, recent);
    this._pruneOccasionally(now);
    return { allowed: true, remaining: this.limit - recent.length };
  }

  _pruneOccasionally(now) {
    this._operations += 1;
    if (this._operations % 256 !== 0) return;
    const cutoff = now - this.windowMs;
    for (const [key, timestamps] of this._buckets) {
      const recent = timestamps.filter((timestamp) => timestamp > cutoff);
      if (recent.length === 0) this._buckets.delete(key);
      else this._buckets.set(key, recent);
    }
  }
}
