# ProTrack LiveKit token server (optional)

A tiny Express app that gives the ProTrack app a LiveKit token **only** for
people invited to a meeting. Use it instead of the in-app development token
provider, which compiles the LiveKit API secret into the app.

It is not deployed for you. Nothing here holds a real key or secret.

**On Vercel you don't need this server:** `api/token.js` (repo root) is
the same endpoint as a free Vercel function, at `/api/token`. Both use the
same rules in `meeting_access.js`. See docs/MEETING_SETUP.md, section 6.

## What it does

`POST /token` with `Authorization: Bearer <Firebase ID token>` and the body
`{"meetingId": "<id>"}`:

1. Verifies the Firebase ID token (`firebase-admin`).
2. Reads `meetings/{meetingId}`. It refuses with 403 unless all of these hold:
   - the caller is `organizerId` or in `participantIds`;
   - the meeting isn't `cancelled`;
   - `inApp` is `true`;
   - now is not before the join window (10 minutes before `startAt`).

   It refuses with **410** once the meeting is over: `endedAt` is set (the
   host ended it for everyone), or now is past 30 minutes after `endAt`
   (instant meetings, `instant: true`: 3 hours after `startedAt`, or after
   `startAt` before the host joins). A missing meeting is 404, and a missing
   or invalid ID token is 401.
3. Returns `{"token": "<LiveKit JWT>"}` (via `livekit-server-sdk`):
   - identity = the caller's uid, name = their `users/{uid}.name`;
   - room = the meeting id;
   - join / publish / subscribe / data grants;
   - valid for 2 hours.

`GET /healthz` returns `ok`.

The rules live in `meeting_access.js` (no Firebase, no network). Run
`npm test` here or at the repo root: `node:test` checks the join window,
`endedAt` and the Vercel function's status codes and CORS, with fakes.

## Environment

| Variable | What |
|---|---|
| `LIVEKIT_URL` | `wss://<project>.livekit.cloud` (same as the app's) |
| `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET` | From the LiveKit Cloud project's API keys |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to a Firebase **service-account** JSON. Not needed on Cloud Run or Firebase Functions, which use default credentials. |
| `PORT` | Optional, default `8080` |
| `CORS_ORIGINS` | Optional, comma-separated web origins (default: any; every call still needs a valid ID token) |

Never commit `.env` or the service-account JSON. Both are in the repo's
`.gitignore`. `.env.example` shows the shape with placeholders.

## Run locally

1. Firebase console → Project settings → Service accounts → **Generate new
   private key**. Save it as `server/livekit-token/service-account.json`
   (git-ignored).
2. Install and configure:

   ```sh
   cd server/livekit-token
   npm install
   cp .env.example .env     # then fill in the real values
   npm run dev              # node --env-file=.env index.js (Node 20.6+)
   ```

3. Point the app at it. Add `"LIVEKIT_TOKEN_URL": "http://localhost:8080/token"`
   to `livekit.local.json`, then run:

   ```sh
   flutter run -d chrome --dart-define-from-file=livekit.local.json
   ```

   - An Android emulator reaches your computer at `http://10.0.2.2:8080/token`.
   - A real phone needs your computer's LAN IP, or an HTTPS deployment.
     Android blocks plain `http` to other hosts unless you allow cleartext,
     so prefer HTTPS.

With `LIVEKIT_TOKEN_URL` set, the app uses `HttpTokenProvider` and no longer
needs `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET`. Remove both from
`livekit.local.json` so the secret is no longer in the app build.

## Deploy (free tiers)

Any Node 20 host works. Set the environment variables in its dashboard.

- **Render** (free web service): New → Web Service → this repo, root
  directory `server/livekit-token`, build `npm install`, start `npm start`.
  For credentials, add the service-account JSON as a *Secret File* and set
  `GOOGLE_APPLICATION_CREDENTIALS` to its path (e.g.
  `/etc/secrets/service-account.json`). Free instances sleep when idle, so
  the first token after a pause can take ~30 s.
- **Railway**: New project → Deploy from repo → root `server/livekit-token`.
  Set the variables. For credentials, paste the JSON into a variable and
  write it to a file at start, or use Cloud Run instead.
- **Google Cloud Run** (same Google project as Firebase): from
  `server/livekit-token`, run
  `gcloud run deploy protrack-livekit-token --source . --region <region> --allow-unauthenticated --set-env-vars LIVEKIT_URL=...,LIVEKIT_API_KEY=...`.
  Put the secret in Secret Manager (`--set-secrets LIVEKIT_API_SECRET=...`).
  Default credentials reach Firestore, so `GOOGLE_APPLICATION_CREDENTIALS`
  isn't needed. Cloud Run's free tier is generous, but it needs a billing
  account.
- **Firebase Functions**: wrap the Express `app` in `onRequest(app)`
  (firebase-functions v2). Functions need the **Blaze** plan (CLAUDE.md
  decision 7: ask before enabling anything paid).

Then set `LIVEKIT_TOKEN_URL` to `https://<your-host>/token` in
`livekit.local.json` (or your CI's dart-defines) and rebuild the app.
