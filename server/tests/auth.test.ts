import assert from 'node:assert/strict';
import test from 'node:test';
import { SignJWT } from 'jose';
import { ServerConfig } from '../src/config/env.js';
import { createSupabaseJwtVerifier } from '../src/socket/authVerifier.js';

const TEST_SECRET = 'super-secret-stage6-jwt-signing-key-32bytes';

function testConfig(): ServerConfig {
  return {
    port: 0,
    nodeEnv: 'test',
    clientOrigins: '*',
    supabaseUrl: '',
    supabaseAnonKey: '',
    supabaseJwtSecret: TEST_SECRET,
    roomIdleTtlMs: 60_000,
    reconnectGraceMs: 60_000,
    cleanupIntervalMs: 60_000,
  };
}

async function mintJwt(claims: Record<string, unknown>, expOffsetSeconds = 3600): Promise<string> {
  const key = new TextEncoder().encode(TEST_SECRET);
  const now = Math.floor(Date.now() / 1000);
  return new SignJWT(claims)
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt(now)
    .setExpirationTime(now + expOffsetSeconds)
    .sign(key);
}

test('AuthVerifier accepts valid Supabase-shaped JWT and derives player identity', async () => {
  const verify = createSupabaseJwtVerifier(testConfig());
  const token = await mintJwt({
    sub: 'user-uuid-1234',
    email: 'king@palace.com',
    role: 'authenticated',
    user_metadata: {
      username: 'royal_king',
      display_name: 'King Vikram',
      avatar_id: 'raja',
    },
  });

  const user = await verify(token);
  assert.equal(user.userId, 'user-uuid-1234');
  assert.equal(user.email, 'king@palace.com');
  assert.equal(user.username, 'royal_king');
  assert.equal(user.displayName, 'King Vikram');
  assert.equal(user.avatarId, 'raja');
});

test('AuthVerifier rejects expired, invalid, and anon JWT tokens', async () => {
  const verify = createSupabaseJwtVerifier(testConfig());

  const expiredToken = await mintJwt(
    { sub: 'user-1', role: 'authenticated' },
    -120,
  );
  await assert.rejects(() => verify(expiredToken), /expired/i);

  await assert.rejects(() => verify('not.a.valid.jwt'), /invalid|expired/i);
  await assert.rejects(() => verify(''), /required/i);

  const anonToken = await mintJwt({ sub: 'anon-1', role: 'anon' });
  await assert.rejects(() => verify(anonToken), /signed-in player account/i);
});
