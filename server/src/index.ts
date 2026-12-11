import dns from 'node:dns';
import net from 'node:net';
import { createServer } from 'node:http';
import { createApp } from './app.js';
import { loadConfig } from './config/env.js';
import { createSupabaseJwtVerifier } from './socket/authVerifier.js';
import { MultiplayerSocketServer } from './socket/socketServer.js';

// Prefer IPv4 strictly on Windows Node 24+ to avoid dual-stack TLS socket resets to Supabase.
dns.setDefaultResultOrder('ipv4first');
net.setDefaultAutoSelectFamily(false);

const config = loadConfig();
const app = createApp(config);
const httpServer = createServer(app);
const verifyJwt = createSupabaseJwtVerifier(config);
const socketServer = new MultiplayerSocketServer(httpServer, config, verifyJwt);

httpServer.listen(config.port, () => {
  console.log(
    `[RajaRani Server] Listening on port ${config.port} (${config.nodeEnv})`,
  );
  if (!config.supabaseUrl && !config.supabaseJwtSecret) {
    console.warn(
      '[RajaRani Server] Warning: SUPABASE_URL and SUPABASE_JWT_SECRET are unset. JWT verification will reject connections until configured.',
    );
  }
  if (
    config.nodeEnv === 'production' &&
    (config.clientOrigins === '*' || config.clientOrigins.length === 0)
  ) {
    console.warn(
      '[RajaRani Server] Notice: Configure explicit comma-separated CLIENT_ORIGIN origins for browser clients in production.',
    );
  }
});

async function shutdown(signal: string): Promise<void> {
  console.log(`[RajaRani Server] Received ${signal}. Shutting down cleanly...`);
  await socketServer.close();
  httpServer.close(() => {
    process.exit(0);
  });
}

process.on('SIGINT', () => {
  void shutdown('SIGINT');
});
process.on('SIGTERM', () => {
  void shutdown('SIGTERM');
});
