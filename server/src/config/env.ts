import dotenv from 'dotenv';

dotenv.config();

export interface ServerConfig {
  port: number;
  nodeEnv: string;
  clientOrigins: string[] | '*';
  supabaseUrl: string;
  supabaseAnonKey: string;
  supabaseJwtSecret: string;
  roomIdleTtlMs: number;
  reconnectGraceMs: number;
  cleanupIntervalMs: number;
}

function normalizeUrl(raw: string): string {
  let url = raw.trim();
  while (url.endsWith('/')) {
    url = url.slice(0, -1);
  }
  if (url.endsWith('/rest/v1')) {
    url = url.slice(0, -'/rest/v1'.length);
  }
  return url;
}

function parseOrigins(
  raw: string | undefined,
  nodeEnv: string,
): string[] | '*' {
  const trimmed = raw?.trim() ?? '';
  if (!trimmed) {
    // Disallow silent wildcard browser CORS in production when CLIENT_ORIGIN is unset.
    return nodeEnv === 'production' ? [] : '*';
  }
  if (trimmed === '*') {
    return '*';
  }
  return trimmed
    .split(',')
    .map((entry) => entry.trim())
    .filter(Boolean);
}

export function loadConfig(): ServerConfig {
  const nodeEnv = (process.env.NODE_ENV ?? 'development').trim() || 'development';
  return {
    port: Number(process.env.PORT ?? '4000'),
    nodeEnv,
    clientOrigins: parseOrigins(process.env.CLIENT_ORIGIN, nodeEnv),
    supabaseUrl: normalizeUrl(process.env.SUPABASE_URL ?? ''),
    supabaseAnonKey: (process.env.SUPABASE_ANON_KEY ?? '').trim(),
    supabaseJwtSecret: (process.env.SUPABASE_JWT_SECRET ?? '').trim(),
    roomIdleTtlMs: Number(process.env.ROOM_IDLE_TTL_MS ?? String(30 * 60 * 1000)),
    reconnectGraceMs: Number(process.env.RECONNECT_GRACE_MS ?? String(5 * 60 * 1000)),
    cleanupIntervalMs: Number(process.env.CLEANUP_INTERVAL_MS ?? String(60 * 1000)),
  };
}
