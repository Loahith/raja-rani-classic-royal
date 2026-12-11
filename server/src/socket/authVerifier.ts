import {
  createLocalJWKSet,
  decodeProtectedHeader,
  JSONWebKeySet,
  JWTPayload,
  jwtVerify,
} from 'jose';
import { ServerConfig } from '../config/env.js';
import { AuthenticatedUser } from '../models/types.js';

export type JwtVerifierFn = (token: string) => Promise<AuthenticatedUser>;

interface SupabaseJwtClaims extends JWTPayload {
  email?: string;
  role?: string;
  user_metadata?: {
    username?: string;
    display_name?: string;
    full_name?: string;
    name?: string;
    avatar_id?: string;
  };
}

function sanitizeUsername(raw: string | undefined, userId: string): string {
  const cleaned = (raw ?? '').trim().replace(/[^a-zA-Z0-9_]/g, '_');
  if (cleaned.length >= 3) {
    return cleaned.slice(0, 24);
  }
  const suffix = userId.replace(/-/g, '').slice(0, 8) || 'guest001';
  return `player_${suffix}`;
}

function sanitizeDisplayName(
  meta: SupabaseJwtClaims['user_metadata'],
  email: string | undefined,
): string {
  const candidate =
    meta?.display_name?.trim() ||
    meta?.full_name?.trim() ||
    meta?.name?.trim() ||
    (email ? email.split('@')[0] : '') ||
    'Royal Player';
  return candidate.slice(0, 32);
}

export function createSupabaseJwtVerifier(config: ServerConfig): JwtVerifierFn {
  const jwksUrl = config.supabaseUrl
    ? `${config.supabaseUrl}/auth/v1/.well-known/jwks.json`
    : null;
  const secretKey = config.supabaseJwtSecret
    ? new TextEncoder().encode(config.supabaseJwtSecret)
    : null;

  let cachedJwks: ReturnType<typeof createLocalJWKSet> | null = null;
  let cachedAt = 0;
  let jwksRefreshInFlight: Promise<ReturnType<typeof createLocalJWKSet> | null> | null =
    null;

  async function refreshJwks(force = false): Promise<ReturnType<typeof createLocalJWKSet> | null> {
    if (!jwksUrl) return null;
    const isFresh = cachedJwks !== null && Date.now() - cachedAt < 10 * 60 * 1000;
    if (!force && isFresh) return cachedJwks;
    if (jwksRefreshInFlight) return jwksRefreshInFlight;

    jwksRefreshInFlight = (async () => {
      try {
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 3500);
        const resp = await fetch(jwksUrl, { signal: controller.signal });
        clearTimeout(timeout);
        if (!resp.ok) {
          throw new Error(`JWKS HTTP ${resp.status}`);
        }
        const body = (await resp.json()) as JSONWebKeySet;
        cachedJwks = createLocalJWKSet(body);
        cachedAt = Date.now();
        return cachedJwks;
      } catch (err) {
        console.warn(
          '[AuthVerifier] JWKS refresh failed:',
          err instanceof Error ? err.message : String(err),
        );
        return cachedJwks;
      } finally {
        jwksRefreshInFlight = null;
      }
    })();

    return jwksRefreshInFlight;
  }

  // Pre-warm JWKS at server startup so player connects verify locally with zero network delay.
  if (jwksUrl) {
    void refreshJwks();
  }

  return async (rawToken: string): Promise<AuthenticatedUser> => {
    const token = rawToken.replace(/^Bearer\s+/i, '').trim();
    if (!token) {
      throw new Error('Authentication token is required.');
    }

    let alg: string | undefined;
    try {
      alg = decodeProtectedHeader(token).alg;
    } catch {
      throw new Error('Invalid or expired authentication token.');
    }

    let payload: SupabaseJwtClaims | null = null;
    let lastError: unknown = null;

    const isSymmetric = alg?.startsWith('HS');

    if (!isSymmetric && jwksUrl) {
      try {
        let localJwks = await refreshJwks();
        if (localJwks) {
          try {
            const verified = await jwtVerify(token, localJwks, {
              issuer: `${config.supabaseUrl}/auth/v1`,
              clockTolerance: 60,
            });
            payload = verified.payload as SupabaseJwtClaims;
          } catch (err) {
            // If key rotated, force-refresh once unless token is expired/invalid signature.
            const msg = err instanceof Error ? err.message : String(err);
            if (msg.includes('no applicable key')) {
              localJwks = await refreshJwks(true);
              if (localJwks) {
                const verified = await jwtVerify(token, localJwks, {
                  issuer: `${config.supabaseUrl}/auth/v1`,
                  clockTolerance: 60,
                });
                payload = verified.payload as SupabaseJwtClaims;
              }
            } else {
              throw err;
            }
          }
        }
      } catch (err) {
        lastError = err;
        console.warn(
          '[AuthVerifier] JWKS check failed:',
          err instanceof Error ? err.message : String(err),
        );
      }
    }

    if (!payload && secretKey) {
      try {
        const verified = await jwtVerify(token, secretKey, {
          clockTolerance: 60,
        });
        payload = verified.payload as SupabaseJwtClaims;
      } catch (err) {
        lastError = err;
      }
    }

    // Fallback: verify directly with Supabase Auth (/auth/v1/user) for symmetric HS256
    // tokens or if JWKS fetch was unavailable. Bound timeout so total auth stays <8.5s.
    if (!payload && config.supabaseUrl && config.supabaseAnonKey) {
      try {
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 4500);
        const userResp = await fetch(`${config.supabaseUrl}/auth/v1/user`, {
          headers: {
            apikey: config.supabaseAnonKey,
            Authorization: `Bearer ${token}`,
          },
          signal: controller.signal,
        });
        clearTimeout(timeout);
        if (userResp.ok) {
          const userObj = (await userResp.json()) as {
            id?: string;
            email?: string;
            role?: string;
            user_metadata?: SupabaseJwtClaims['user_metadata'];
          };
          if (userObj.id) {
            payload = {
              sub: userObj.id,
              email: userObj.email,
              role: userObj.role ?? 'authenticated',
              user_metadata: userObj.user_metadata,
            };
          }
        } else {
          lastError = new Error(`Supabase Auth rejected token (${userResp.status})`);
        }
      } catch (err) {
        lastError = err;
      }
    }

    if (!payload) {
      if (!jwksUrl && !secretKey) {
        throw new Error('Server Supabase authentication is not configured.');
      }
      if (lastError instanceof Error) {
        console.warn(`[AuthVerifier] Rejected connection: ${lastError.message}`);
      }
      const message =
        lastError instanceof Error && lastError.name === 'AbortError'
          ? 'Authentication verification timed out. Please try again.'
          : lastError instanceof Error && lastError.message.includes('exp')
            ? 'Session expired. Please sign in again.'
            : 'Invalid or expired authentication token.';
      throw new Error(message);
    }

    const userId = payload.sub?.trim();
    if (!userId) {
      throw new Error('Token missing authenticated user subject.');
    }
    if (payload.role && payload.role !== 'authenticated') {
      throw new Error('Online multiplayer requires a signed-in player account.');
    }

    let username = sanitizeUsername(payload.user_metadata?.username, userId);
    let displayName = sanitizeDisplayName(payload.user_metadata, payload.email);
    let avatarId = payload.user_metadata?.avatar_id?.trim() || 'raja';

    // Optionally enrich from public.profiles if Supabase REST is configured
    if (config.supabaseUrl && config.supabaseAnonKey) {
      try {
        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 2000);
        const resp = await fetch(
          `${config.supabaseUrl}/rest/v1/profiles?id=eq.${encodeURIComponent(userId)}&select=username,display_name,avatar_id`,
          {
            headers: {
              apikey: config.supabaseAnonKey,
              Authorization: `Bearer ${token}`,
            },
            signal: controller.signal,
          },
        );
        clearTimeout(timeout);
        if (resp.ok) {
          const rows = (await resp.json()) as Array<{
            username?: string;
            display_name?: string;
            avatar_id?: string;
          }>;
          if (rows.length > 0) {
            if (rows[0].username) username = sanitizeUsername(rows[0].username, userId);
            if (rows[0].display_name) displayName = rows[0].display_name.trim().slice(0, 32);
            if (rows[0].avatar_id) avatarId = rows[0].avatar_id.trim();
          }
        }
      } catch {
        // Non-fatal: fallback cleanly to verified JWT claims
      }
    }

    return {
      userId,
      email: payload.email ?? null,
      username,
      displayName,
      avatarId,
    };
  };
}
