import { promises as fs } from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';

const STATE_VERSION = 1;

function emptyState() {
  return { version: STATE_VERSION, accounts: [], sessions: [], challenges: [] };
}

function normalizeState(value, filePath) {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error(`Auth state file ${filePath} must contain a JSON object.`);
  }
  if (value.version !== STATE_VERSION) {
    throw new Error(`Auth state file ${filePath} has an unsupported version.`);
  }
  if (
    !Array.isArray(value.accounts) ||
    !Array.isArray(value.sessions) ||
    !Array.isArray(value.challenges)
  ) {
    throw new Error(
      `Auth state file ${filePath} must contain accounts, sessions and challenges arrays.`,
    );
  }
  return {
    version: STATE_VERSION,
    accounts: value.accounts,
    sessions: value.sessions,
    challenges: value.challenges,
  };
}

async function renameWithRetry(from, to) {
  const retryable = new Set(['EPERM', 'EACCES', 'EBUSY']);
  for (let attempt = 0; attempt < 5; attempt += 1) {
    try {
      await fs.rename(from, to);
      return;
    } catch (error) {
      if (!retryable.has(error.code) || attempt === 4) throw error;
      // Windows can briefly lock the destination (antivirus, indexer, ...).
      await new Promise((resolve) => setTimeout(resolve, 10 * (attempt + 1)));
    }
  }
}

async function syncDirectoryBestEffort(directory) {
  let handle;
  try {
    handle = await fs.open(directory, 'r');
    await handle.sync();
  } catch {
    // Directory fsync is not available on every platform (notably Windows).
  } finally {
    if (handle) await handle.close().catch(() => {});
  }
}

/**
 * In-memory snapshot of the JSON state plus atomic persistence.
 *
 * - Reads are lock-free because a new snapshot object is only exposed after a
 *   successful atomic rename.
 * - Writes run through one promise chain, so concurrent handlers cannot lose
 *   each other's changes.
 * - A mutator that throws an error with `persistState === true` is committed
 *   before the error is re-thrown (used for failed verification attempts).
 */
export class StateStore {
  constructor({ dataDir }) {
    this.dataDir = dataDir;
    this.filePath = path.join(dataDir, 'db.json');
    this.state = emptyState();
    this._tail = Promise.resolve();
    this._initialized = false;
  }

  async init() {
    await fs.mkdir(this.dataDir, { recursive: true, mode: 0o700 });
    try {
      const raw = await fs.readFile(this.filePath, 'utf8');
      let parsed;
      try {
        parsed = JSON.parse(raw);
      } catch {
        throw new Error(`Auth state file ${this.filePath} is not valid JSON.`);
      }
      this.state = normalizeState(parsed, this.filePath);
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
      const initial = emptyState();
      await this._writeAtomic(initial);
      this.state = initial;
    }
    this._initialized = true;
  }

  read() {
    if (!this._initialized) throw new Error('State store has not been initialized.');
    return this.state;
  }

  async transaction(mutator) {
    if (!this._initialized) throw new Error('State store has not been initialized.');
    const run = this._tail.then(async () => {
      const draft = structuredClone(this.state);
      let result;
      try {
        result = await mutator(draft);
      } catch (error) {
        if (error && error.persistState === true) {
          await this._writeAtomic(draft);
          this.state = draft;
        }
        throw error;
      }
      await this._writeAtomic(draft);
      this.state = draft;
      return result;
    });
    // A failed transaction must not poison the queue for later writes.
    this._tail = run.then(
      () => undefined,
      () => undefined,
    );
    return run;
  }

  /**
   * Remove records that are expired/revoked beyond the grace window. The
   * grace window lets verification still return 410 for a recently expired
   * record instead of a confusing "not found". Called on every request.
   */
  async cleanup(nowMs, { sessionTtlMs, retentionMs }) {
    const shouldPurgeChallenge = (challenge) => {
      const expiresAt = Date.parse(challenge.expiresAt);
      return !Number.isFinite(expiresAt) || expiresAt + retentionMs <= nowMs;
    };
    const shouldPurgeSession = (session) => {
      const activity = Date.parse(session.lastAuthenticatedActivityAt);
      if (!Number.isFinite(activity)) return true;
      if (activity + sessionTtlMs + retentionMs <= nowMs) return true;
      if (session.revokedAt) {
        const revokedAt = Date.parse(session.revokedAt);
        return !Number.isFinite(revokedAt) || revokedAt + retentionMs <= nowMs;
      }
      return false;
    };

    const snapshot = this.read();
    const needsCleanup =
      snapshot.challenges.some(shouldPurgeChallenge) ||
      snapshot.sessions.some(shouldPurgeSession);
    if (!needsCleanup) {
      return { removedChallenges: 0, removedSessions: 0 };
    }

    return this.transaction((draft) => {
      const challenges = draft.challenges.filter((challenge) => !shouldPurgeChallenge(challenge));
      const sessions = draft.sessions.filter((session) => !shouldPurgeSession(session));
      const removedChallenges = draft.challenges.length - challenges.length;
      const removedSessions = draft.sessions.length - sessions.length;
      draft.challenges = challenges;
      draft.sessions = sessions;
      return { removedChallenges, removedSessions };
    });
  }

  async _writeAtomic(state) {
    const tmpPath = path.join(
      this.dataDir,
      `.db.json.${process.pid}.${randomBytes(6).toString('hex')}.tmp`,
    );
    let handle;
    try {
      handle = await fs.open(tmpPath, 'wx', 0o600);
      await handle.writeFile(`${JSON.stringify(state, null, 2)}\n`, 'utf8');
      await handle.sync();
      await handle.close();
      handle = null;
      await renameWithRetry(tmpPath, this.filePath);
      try {
        await fs.chmod(this.filePath, 0o600);
      } catch {
        // Windows and some filesystems do not implement POSIX modes.
      }
      await syncDirectoryBestEffort(this.dataDir);
    } catch (error) {
      if (handle) await handle.close().catch(() => {});
      await fs.unlink(tmpPath).catch(() => {});
      throw error;
    }
  }
}
