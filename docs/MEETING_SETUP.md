# In-app video meetings: setup

ProTrack's "In ProTrack" meetings are video and audio calls inside the app,
built on [LiveKit](https://livekit.io) (`livekit_client`). This page covers:

- the LiveKit account;
- the three values the app needs;
- how to run the app with them;
- what the free plan allows;
- moving from the development token provider to a token server;
- the free token endpoint on Vercel (`/api/token`), used by the web
  deployment and the APK.

**Never commit a key or secret.** `livekit.local.json` is in `.gitignore`.
Only `livekit.local.example.json` (placeholders) is committed. Don't paste
real values into docs, tests, issues or logs.

## 1. Create the LiveKit project

1. Sign up at <https://cloud.livekit.io> (the free plan needs no card).
2. Create a project, e.g. "ProTrack".
3. Open **Settings → API keys** and create a key.

Copy three values:

| Value | Where it goes |
|---|---|
| **WebSocket URL**, `wss://<project>.livekit.cloud` | `LIVEKIT_URL` |
| **API key** | `LIVEKIT_API_KEY` |
| **API secret** (shown once) | `LIVEKIT_API_SECRET` |

## 2. Put them in `livekit.local.json`

Copy the example and fill it in. It lives in the project root and is
git-ignored:

```sh
cp livekit.local.example.json livekit.local.json
```

```json
{
  "LIVEKIT_URL": "wss://<project>.livekit.cloud",
  "LIVEKIT_API_KEY": "<api key>",
  "LIVEKIT_API_SECRET": "<api secret>",
  "LIVEKIT_TOKEN_URL": ""
}
```

The app reads these as compile-time defines (`LiveKitConfig`, via
`String.fromEnvironment`). They are not read from a file at runtime.

## 3. Run

Chrome:

```sh
flutter run -d chrome --dart-define-from-file=livekit.local.json
```

Android (device or emulator):

```sh
flutter run -d <device-id> --dart-define-from-file=livekit.local.json
```

Builds work the same way, e.g.
`flutter build apk --dart-define-from-file=livekit.local.json`.

Without the file (a plain `flutter run`), everything else works. The Join /
Start buttons and "Start instant meeting" then say **"Video meetings are
not configured"**.

### Permissions

- **Chrome** asks for the camera (lobby preview) and the microphone. If the
  user blocks either, the lobby says "Camera or microphone access was
  denied…". It can be re-allowed from the address bar's site settings. You
  can still join with the camera off.
- **Android:**
  - `CAMERA`, `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, network state and
    `BLUETOOTH_CONNECT` are declared in `AndroidManifest.xml`.
  - The camera and microphone prompts appear the first time a call needs
    them; the SDK requests them.
  - A refusal shows the same friendly message. Fix it in
    Settings → Apps → ProTrack → Permissions.
- While in a call, the screen stays on. Android uses `FLAG_KEEP_SCREEN_ON`
  through a small method channel in `MainActivity`; web uses the Wake Lock
  API. No extra package is needed.

## 4. Free plan limits

At the time of writing, LiveKit Cloud's free plan includes **5,000
participant-minutes per month**. Each person counts separately: a
30-minute call with 4 people uses 120 participant-minutes. Check
<https://livekit.io/pricing> for the current limits. There's no automatic
upgrade, so nothing is charged without a card.

## 5. Security: development token provider vs token server

To join a room, each person needs a LiveKit token (a signed JWT).

**Development (default): `DevLocalTokenProvider`.**

- When `LIVEKIT_TOKEN_URL` is empty, the app signs tokens itself with the
  API key and secret. The token is for room = meeting id, identity = uid,
  with join / publish / subscribe / data grants, valid for 2 hours.
- The API secret is then **inside the app build**. Anyone with the app
  (or the web bundle) could extract it and mint tokens for any room.
- The app prints a debug warning once: *"API secret is inside the app:
  development only"*.
- The app also checks who may join: the organizer and participants only,
  inside the join window. That check is **UI only**, because a modified
  client could skip it.

**Real use: the token server (`HttpTokenProvider`).**
`server/livekit-token/` is a small Express app; see its README. It:

- verifies the caller's Firebase ID token;
- reads `meetings/{id}` and allows only the organizer or a participant, of
  a non-cancelled in-app meeting, inside the join window;
- returns a token whose identity is the verified uid.

That's the real enforcement. To switch:

1. Run or deploy the server (README: local, Render, Railway, Cloud Run,
   Firebase Functions on Blaze), or use the Vercel function `/api/token`
   (section 6), which is the same endpoint and is free.
2. Set `"LIVEKIT_TOKEN_URL": "https://<host>/token"` in
   `livekit.local.json`.
3. **Remove `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET`** from
   `livekit.local.json` (the app only needs `LIVEKIT_URL` and the token
   URL), then rebuild.

The app sends `Authorization: Bearer <Firebase ID token>` and
`{"meetingId": "<id>"}`, and expects `{"token": "…"}` back.

## 6. Token endpoint on Vercel (free, used by the web deployment)

The Vercel project that serves the web app (<https://protrack-io.vercel.app>)
also runs the token endpoint as a serverless function: `api/token.js`, at
`/api/token`. It's free on the Hobby plan (no card). It does exactly what
`server/livekit-token/` does, with the same rules
(`server/livekit-token/meeting_access.js`):

- verifies the Firebase ID token (`Authorization: Bearer …`, firebase-admin);
- reads `meetings/{meetingId}` and allows only the organizer or a
  participant, of an in-app meeting that isn't cancelled, isn't ended
  (`endedAt`) and is inside the join window (10 minutes before `startAt`
  until 30 minutes after `endAt`; instant meetings: 3 hours after
  `startedAt`);
- returns `{"token": "…"}`: room = meeting id, identity = the verified
  uid, name from `users/{uid}`, join / publish / subscribe / data grants,
  valid 2 hours.

Replies: **401** missing or invalid ID token, **403** not allowed (not
invited, cancelled, not in-app, too early), **404** meeting not found,
**410** meeting ended, **500** anything else (short JSON, no details).
CORS allows the Vercel domain (and this project's preview URLs) and
`localhost` / `127.0.0.1`. Android sends no `Origin` and needs no CORS.
More origins: `CORS_ORIGINS` (comma-separated).

### Vercel environment variables

Vercel dashboard → the project → **Settings → Environment Variables**. Add
these for **Production** (and Preview if you use preview deployments):

| Name | Value | Used by |
|---|---|---|
| `FIREBASE_SERVICE_ACCOUNT_JSON` | The whole service-account JSON file, pasted as one value. Get it from Firebase console → Project settings → Service accounts → **Generate new private key**. | function only (secret) |
| `LIVEKIT_API_KEY` | LiveKit Cloud → Settings → API keys | function only (secret) |
| `LIVEKIT_API_SECRET` | LiveKit Cloud → Settings → API keys | function only (secret) |
| `LIVEKIT_URL` | `wss://<project>.livekit.cloud` | web build (not secret) |
| `LIVEKIT_TOKEN_URL` | `/api/token` (optional: it's the default) or `https://protrack-io.vercel.app/api/token` | web build (not secret) |

Then **redeploy** (Deployments → ⋯ → Redeploy). Environment variables only
reach a new deployment.

How the build uses them (`vercel.json`):

- `installCommand` installs Flutter, then `npm ci` installs the
  function's packages (root `package.json`: `firebase-admin`,
  `livekit-server-sdk`).
- `buildCommand` passes **only** `LIVEKIT_URL` and `LIVEKIT_TOKEN_URL` as
  `--dart-define`s (`LIVEKIT_TOKEN_URL` defaults to `/api/token`). It
  never mentions the key or secret, so they can't end up in the web bundle.
  `String.fromEnvironment` reads dart-defines only, not process
  environment variables.
- The SPA rewrite skips `/api/`, so `/api/token` reaches the function.

With `LIVEKIT_TOKEN_URL` set, the app uses `HttpTokenProvider`. A relative
`/api/token` is resolved against the page's own origin (`Uri.base`).

To check it's live: `curl -i -X POST https://protrack-io.vercel.app/api/token`
should answer `401 {"error":"missing token"}`. A 500 means a variable is
missing or `FIREBASE_SERVICE_ACCOUNT_JSON` isn't valid JSON (see the
function's logs in Vercel; they name the problem, never the value).

### APK against the same endpoint

Build with only the URL and the **absolute** token URL. No key, no secret:

```sh
flutter build apk --release \
  --dart-define=LIVEKIT_URL=wss://<project>.livekit.cloud \
  --dart-define=LIVEKIT_TOKEN_URL=https://protrack-io.vercel.app/api/token
```

Or put just those two in a separate defines file (e.g.
`livekit.release.json`, also kept out of git) and use
`--dart-define-from-file`. Don't reuse a `livekit.local.json` that still
holds `LIVEKIT_API_KEY` / `LIVEKIT_API_SECRET`: whatever is in the file is
compiled in. A relative `/api/token` doesn't work in the APK; the app then
says "LIVEKIT_TOKEN_URL must be an absolute https:// URL".

### Security note

- The LiveKit secret and the service-account key live **only** in Vercel's
  environment variables, used by the function at runtime. They are never
  in the repo, the web bundle or the APK. The function never logs tokens,
  keys or the secret.
- Every token needs a valid Firebase ID token and passes the same checks
  as the token server, so a modified client can't join a meeting it isn't
  invited to, or join after it ended.
- If a secret was ever compiled into a build (the development provider),
  rotate it: create a new API key in LiveKit Cloud, update the Vercel
  variables, redeploy, and delete the old key.
- The service-account key has admin access to the Firebase project. Keep it
  only in Vercel, and revoke it in the Google Cloud console if it leaks.

Tests: `npm test` at the repo root (`node:test`, no network) covers the join
window, `endedAt`, status codes and CORS.

## How it fits together

- **Data:** `meetings/{mid}.inApp` (bool, set only at create) and
  `startedAt` (set once by the organizer on their first join). The LiveKit
  room name is the meeting id. Older meetings without `inApp` are external
  (optional link, Copy link) and keep working.
- **Join window:** 10 minutes before `startAt` until 30 minutes after
  `endAt`, not cancelled.
- **Participants (Members, or Admins invited by someone else):** Join
  opens the lobby inside the window even before the host arrives; the
  lobby says "The host hasn't started yet. You can join and wait." and the
  call shows "Waiting for the host to start" until the host is in. They
  get no End meeting for everyone or Ask to mute. When the host
  ends the meeting they see "The host ended the meeting" and the call
  closes.
- **"Meeting started" notice and the Live meeting card:** the host's
  first join sets `startedAt` and, in the same transaction, writes one
  `meeting_started_<mid>_<uid>` notice per participant ("<host> started
  <title>", "Tap to join now"; tapping it opens the lobby while the call
  is open, else the detail). Home shows a **Live meeting** card (and the
  Meet tab a dot) while a meeting of yours is live or starts within 10
  minutes. Rules: `meetingStartedNotice` in `firestore.rules` (deploy with
  `firebase deploy --only firestore:rules`).
- **Notifications are in-app only.** The bell, the notification center,
  the tab dots and the Live meeting card update live while the app is
  open. There are no push notifications: a phone with the app closed is
  not alerted, because that needs a server (Cloud Functions + FCM), which
  this free setup doesn't include.
- **Host controls:** "End meeting for everyone" and "Ask to mute" are data
  messages (topic `protrack`) that the other apps obey. They only accept
  them from the meeting's organizer. A modified client could ignore them.
  Real moderation (forcing a mute or removing someone) needs LiveKit's
  server API, i.e. the token server.
- **Code:**
  - `lib/features/meetings/data/` has `livekit_config.dart`,
    `meeting_token_provider.dart`, `meeting_room_controller.dart` (the
    interface) and `livekit_room_controller.dart`.
  - `application/meeting_call_providers.dart` and
    `application/meeting_join.dart` hold the providers and the join rules.
  - `presentation/meeting_call_screen.dart` (route `/meeting/:mid/call`)
    and `instant_meeting_screen.dart` are the screens.
  - Widget tests and the dev preview use `FakeMeetingRoomController`, so
    they need no network or camera.

## Recording (removed)

Meeting recording was removed on 2026-12-08: the host's Record button, the
"Recording" chip and notices, Profile → Meeting records (list, record
screen, player, download / delete), the `server/recorder/` service and the
`meetingRecords` rules are gone. It needed a recorder running on the
host's own laptop, which doesn't suit a shared APK. Calls are not recorded.
Transcription had already been removed earlier. Old `meetingRecords`
documents left in Firestore are unreadable by any client (the catch-all
rule denies them) and can be deleted from the Firebase console.
