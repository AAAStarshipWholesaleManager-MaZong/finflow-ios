#!/usr/bin/env node
import { createApp } from './app.js';

function urlHost(host) {
  if (host.includes(':') && !host.startsWith('[')) return `[${host}]`;
  return host;
}

function emailMode(config, emailSender) {
  if (emailSender.channel === 'resend') return 'Resend HTTP API';
  if (emailSender.channel === 'dev_outbox') return 'development outbox (AUTH_DEV_OUTBOX=1)';
  return 'not configured';
}

async function main() {
  const app = await createApp();

  for (const warning of app.config.warnings) {
    console.warn(`[finflow-auth] WARNING: ${warning}`);
  }

  await new Promise((resolve, reject) => {
    const onError = (error) => {
      app.server.removeListener('listening', onListening);
      reject(error);
    };
    const onListening = () => {
      app.server.removeListener('error', onError);
      resolve();
    };
    app.server.once('error', onError);
    app.server.once('listening', onListening);
    app.server.listen(app.config.port, app.config.host);
  });

  // A post-listen server error is not recoverable; log it and stop cleanly.
  app.server.on('error', (error) => {
    console.error(`[finflow-auth] server error: ${error.message}`);
    process.exit(1);
  });

  const address = app.server.address();
  const port = address && typeof address === 'object' ? address.port : app.config.port;
  console.log(
    `[finflow-auth] listening on http://${urlHost(app.config.host)}:${port} (data: ${app.config.dataDir})`,
  );
  console.log(`[finflow-auth] email delivery: ${emailMode(app.config, app.emailSender)}`);
  if (app.config.devOutbox && app.emailSender.channel === 'resend') {
    console.log('[finflow-auth] AUTH_DEV_OUTBOX=1 is set but ignored because Resend is configured.');
  }

  let shuttingDown = false;
  const shutdown = (signal) => {
    if (shuttingDown) return;
    shuttingDown = true;
    console.log(`[finflow-auth] ${signal} received; shutting down.`);
    const forceTimer = setTimeout(() => {
      app.server.closeAllConnections?.();
      process.exit(1);
    }, 10_000);
    forceTimer.unref();
    app
      .close()
      .then(() => {
        clearTimeout(forceTimer);
        process.exit(0);
      })
      .catch((error) => {
        console.error(`[finflow-auth] shutdown failed: ${error.message}`);
        process.exit(1);
      });
  };
  process.once('SIGINT', () => shutdown('SIGINT'));
  process.once('SIGTERM', () => shutdown('SIGTERM'));
}

main().catch((error) => {
  console.error(`[finflow-auth] failed to start: ${error.message}`);
  process.exitCode = 1;
});
