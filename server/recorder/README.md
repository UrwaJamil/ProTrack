# ProTrack meeting recorder (free, runs on your laptop)

Records the **audio** of ProTrack in-app meetings. It runs on the host's
laptop while meetings happen. It joins the LiveKit room as a hidden bot
(`recorder-bot`), mixes everyone's audio into one mono track and saves it
as a compressed `.ogg` (Opus, about 32 kbps) **on this laptop's disk**. The
audio is never uploaded anywhere.

Everything it uses is free:

- Node.js
- your LiveKit project (free tier or self-hosted)
- Firebase Admin (free; it only verifies sign-ins and writes small metadata
  docs)
- the bundled `ffmpeg-static` binary, so you don't need to install ffmpeg

There's no paid API, no cloud storage and no card.

## Run it

```bash
cd server/recorder
npm install
cp .env.example .env          # Windows: copy .env.example .env
# edit .env (see below)
npm start
```

If npm says install scripts were blocked, allow the ffmpeg download and
rebuild it:

```bash
npm install-scripts approve ffmpeg-static
npm rebuild ffmpeg-static
```

The service listens on `http://0.0.0.0:8082` (`PORT`). Stop it with Ctrl+C:
any recording in progress is finalized cleanly (SIGINT / SIGTERM).

Tests: `npm test` (node:test; no network, no Firebase).

## .env

| Name | Meaning |
|------|---------|
| `LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` | Your LiveKit project. The bot's token is minted here, valid for 10 minutes, subscribe-only and hidden. |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to the Firebase service-account JSON (below). |
| `PORT` | Default `8082`. |
| `MAX_JOBS` | Recordings at once, default `2`. |
| `MAX_MINUTES` | Longest recording, default `180`; it stops automatically after that. |
| `RECORDINGS_DIR` | Default `./recordings` (git-ignored). |
| `ALLOWED_ORIGINS` | Comma-separated web-app origins for CORS, e.g. `http://localhost:5000`. Phones don't need it. |

### Firebase service-account JSON (free)

1. Open Firebase console > Project settings > **Service accounts**.
2. Click **Generate new private key** and download the JSON.
3. Keep it **out of git**: store it outside the repo (e.g.
   `C:/keys/protrack-service-account.json`), or inside `server/` with a name
   containing `service-account` (the repo's `.gitignore` covers
   `server/**/*service-account*.json`).
4. Put its path in `GOOGLE_APPLICATION_CREDENTIALS`.

This key can read and write your whole Firestore. Never share it or commit
it.

## Let the phone reach the laptop

The phone and the laptop must be on the **same Wi-Fi / LAN**.

1. Find the laptop's LAN IP:
   - Windows: `ipconfig` > "IPv4 Address" (e.g. `192.168.0.23`);
   - macOS: `ipconfig getifaddr en0`;
   - Linux: `hostname -I`.
2. Allow inbound TCP 8082 in the firewall. Windows asks the first time Node
   listens: choose **Private networks**.
3. Run the app with `--dart-define=RECORDER_URL=http://192.168.0.23:8082`
   (or put `RECORDER_URL` in `livekit.local.json`, see
   `livekit.local.example.json`).
4. Check it from the phone's browser: `http://192.168.0.23:8082/health`
   should show `{"ok":true,...}`.

Android blocks plain `http://` to LAN addresses unless cleartext is allowed.
The app's debug build allows it. For a release build, see
`docs/MEETING_SETUP.md`.

## Who may do what

Every endpoint except `/health` needs `Authorization: Bearer <Firebase ID
token>`:

- **Start / stop** (`POST /recording/start|stop {meetingId}`): only the
  meeting's organizer, and only if they're an Admin
  (`users/{uid}.defaultRole == 'leader'`). Start also needs an in-app
  meeting inside its window: from 10 minutes before `startAt` until `endAt`
  + 30 minutes. Start is idempotent: one recording per meeting, at most
  `MAX_JOBS` at once (`429 too-many-jobs`).
- **Play / download** (`GET /recordings/:meetingId/:recordingId/file`,
  Range supported, `?download=1` for a file name): only the Admin whose uid
  is the recording's `organizerId`.
- **Delete** (`DELETE /recordings/:meetingId/:recordingId`): same check.
  Deletes the file and its Firestore doc.

### Automatic stop

A recording stops by itself:

- after `MAX_MINUTES`;
- at the meeting's end + 30 minutes;
- 2 minutes after the last human participant left;
- when the room closes;
- on Ctrl+C.

If the laptop crashes or sleeps mid-recording, the next `npm start` marks
that recording **Failed** ("interrupted"). The audio written so far stays
in `recordings/`.

## Metadata

The service writes `meetingRecords/{meetingId}/recordings/{recordingId}`:

```
{ organizerId, meetingId, status: 'recording'|'ready'|'failed',
  startedAt, endedAt, durationSec, sizeBytes, fileName, format: 'ogg-opus',
  errorCode? }
```

The Firestore rules let only the host Admin read it, and refuse **every**
client write. Logs contain only ids and error codes.

## Disk space

About **14 MB per hour** of meeting (32 kbps Opus, mono). Files live in
`RECORDINGS_DIR/<meetingId>/<recordingId>.ogg`. Delete them from the app
(Profile > Meeting records), or remove them from the folder by hand.

## Why not free hosting?

The audio files live on this machine's disk, and free hosting plans have
no persistent disk (and often sleep). Run the recorder on a laptop or
desktop you control during the meeting.
