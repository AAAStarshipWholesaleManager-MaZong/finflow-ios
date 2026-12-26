import http from 'node:http';
import { loadConfig, loadEnvFile } from './config.js';
import { createDatabase } from './db.js';
import { createSyncManager } from './sync.js';
import { createRequestHandler } from './app.js';

loadEnvFile();
const config = loadConfig();
const db = createDatabase(config.dataDir, { logger: config.logger });
const syncManager = createSyncManager({ config, db, logger: config.logger });
const handler = createRequestHandler({ config, db, syncManager, logger: config.logger });
const server = http.createServer(handler);

server.on('error', (error) => {
  console.error(`FinFlow Console could not start: ${error.message}`);
  process.exitCode = 1;
});

server.listen(config.port, config.host, () => {
  const address = server.address();
  const port = typeof address === 'object' && address ? address.port : config.port;
  const local = config.host === '0.0.0.0' || config.host === '::'
    ? `http://127.0.0.1:${port}`
    : `http://${config.host}:${port}`;
  console.log('FinFlow Console');
  console.log(`  Local:    ${local}`);
  if (syncManager.configured) {
    console.log(`  Supabase: connected (sync every ${Math.round(config.supabaseSyncIntervalMs / 1000)}s)`);
  } else {
    console.log('  Supabase: not configured (add SUPABASE_SECRET_KEY to admin/.env)');
  }
  console.log(`  Data:     ${db.file}`);
  console.log('  Stop:     Ctrl+C');
  syncManager.start();
});

let closing = false;
function shutdown() {
  if (closing) return;
  closing = true;
  syncManager.stop();
  server.close(() => {
    try {
      db.close();
    } catch {
      // Database may already be closed by a previous signal.
    }
    process.exit(0);
  });
  setTimeout(() => process.exit(0), 3000).unref();
}

process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
