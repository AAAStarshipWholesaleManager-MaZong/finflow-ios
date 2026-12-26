import { syncSupabase } from './supabase.js';

export function createSyncManager({ config, db, fetchImpl = fetch, logger = console }) {
  const project = db.getProjectBySlug(config.defaultProjectSlug);
  const configured = Boolean(config.supabaseUrl && config.supabaseSecretKey);
  let inFlight = null;
  let timer = null;

  const syncNow = () => {
    if (!configured) {
      const error = new Error('Supabase is not configured');
      error.code = 'supabase_not_configured';
      return Promise.reject(error);
    }
    if (inFlight) return inFlight;
    inFlight = syncSupabase({ config, db, fetchImpl, logger })
      .finally(() => {
        inFlight = null;
      });
    return inFlight;
  };

  const ensureFresh = (maxAgeMs = config.supabaseSyncMinAgeMs) => {
    if (!configured || inFlight || !project) return;
    const state = db.getSyncState(project.id);
    const lastAttempt = state.lastAttemptAt ? Date.parse(state.lastAttemptAt) : 0;
    if (!Number.isFinite(lastAttempt) || Date.now() - lastAttempt >= maxAgeMs) {
      syncNow().catch(() => {});
    }
  };

  const status = () => {
    const state = project
      ? db.getSyncState(project.id)
      : { lastSyncedAt: null, lastAttemptAt: null, lastError: null, userCount: 0, accountCount: 0 };
    return {
      ...state,
      configured,
      syncing: Boolean(inFlight),
      intervalMs: configured ? config.supabaseSyncIntervalMs : 0
    };
  };

  const start = () => {
    if (!configured) return;
    ensureFresh(0);
    if (config.supabaseSyncIntervalMs > 0) {
      timer = setInterval(() => {
        syncNow().catch(() => {});
      }, config.supabaseSyncIntervalMs);
      timer.unref?.();
    }
  };

  const stop = () => {
    if (timer) clearInterval(timer);
    timer = null;
  };

  return { syncNow, ensureFresh, status, start, stop, configured, project };
}
