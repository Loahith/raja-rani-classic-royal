# RAJA RANI : CLASSIC ROYAL — Stage 6 Multiplayer Backend

Server-authoritative Node.js + TypeScript + Socket.IO backend for Private Online Multiplayer rooms.

## 1. Environment Configuration

Copy `.env.example` to `.env` and fill in your environment variables:

```bash
cp .env.example .env
```

Required variables:
- `PORT`: Server listening port (default `4000`).
- `SUPABASE_URL`: Your Supabase project base URL (`https://<project-id>.supabase.co`). Used for ES256/RS256 JWKS verification.
- `SUPABASE_ANON_KEY`: Your Supabase public anon/publishable key (optional, enables reading `public.profiles` for latest username/display name/avatar).
- `SUPABASE_JWT_SECRET`: Optional HS256 JWT secret fallback.
- `CLIENT_ORIGIN`: Allowed CORS origins (`*` for open dev, or comma-separated web origins).

Never place the Supabase `service_role` secret key in the Flutter client or `.env.example`.

## 2. Development & Testing

```bash
npm install
npm test
npm run dev
```

Build production JS output:

```bash
npm run build
npm start
```

## 3. Socket Event Contract

### Client -> Server
- `room:create` `{ settings? }`
- `room:join` `{ roomCode }`
- `room:leave`
- `room:ready`
- `room:unready`
- `room:updateSettings` `{ settings }`
- `room:startGame`
- `game:beginHunt`
- `game:submitGuess` `{ guessedPlayerId, stateVersion? }`
- `game:continue`
- `game:nextRound`
- `game:finishMatch`
- `room:returnToLobby`
- `game:requestState`
- `player:reconnect` `{ roomCode? }`

### Server -> Client
- `room:created` `{ roomCode, publicState }`
- `room:joined` `{ roomCode, publicState, privateState }`
- `room:updated` `PublicGameState`
- `room:playerJoined` `{ player }`
- `room:playerLeft` `{ playerId }`
- `room:hostChanged` `{ hostPlayerId, hostName }`
- `room:error` `{ code, message }`
- `game:started` `{ roomCode, roundNumber }`
- `game:state` `PublicGameState` (strictly omits hidden roles during active rounds)
- `game:privateState` `PrivatePlayerState` (emitted privately per authenticated socket with only `myRole`)
- `game:turnStarted` `{ searcherPlayerId, searcherRole, targetRole, timer }`
- `game:guessResult` `PublicGuessOutcome`
- `game:cardSwap` `{ searcherPlayerId, guessedPlayerId, nextSearcherPlayerId }`
- `game:roundResult` `RoundSummary`
- `game:matchResult` `MatchResult`
- `game:timerUpdate` `TimerSnapshot`
- `game:error` `{ code, message }`

## 4. Connecting Flutter Client

- Android Emulator -> `http://10.0.2.2:4000`
- Local Web / Desktop -> `http://localhost:4000`
- Real Phone / Production -> `--dart-define=MULTIPLAYER_SERVER_URL=https://your-deployed-server.example.com`
