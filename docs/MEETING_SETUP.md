# In-app video meetings: setup

ProTrack's "In ProTrack" meetings are video and audio calls inside the app,
built on [LiveKit](https://livekit.io) (`livekit_client`). This page covers:

- the LiveKit account;
- the three values the app needs;
- how to run the app with them;
- what the free plan allows;
- moving from the development token provider to a token server.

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
  "LIVEKIT_TOKEN_URL": "",
  "RECORDER_URL": ""
}
```

`RECORDER_URL` is optional. It's the meeting recorder on the host's laptop,
e.g. `http://192.168.0.23:8082` (see "Audio recording" below). Leave it
empty if you don't record.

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
   Firebase Functions on Blaze).
2. Set `"LIVEKIT_TOKEN_URL": "https://<host>/token"` in
   `livekit.local.json`.
3. **Remove `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET`** from
   `livekit.local.json` (the app only needs `LIVEKIT_URL` and the token
   URL), then rebuild.

The app sends `Authorization: Bearer <Firebase ID token>` and
`{"meetingId": "<id>"}`, and expects `{"token": "…"}` back.

## How it fits together

- **Data:** `meetings/{mid}.inApp` (bool, set only at create) and
  `startedAt` (set once by the organizer on their first join). The LiveKit
  room name is the meeting id. Older meetings without `inApp` are external
  (optional link, Copy link) and keep working.
- **Join window:** 10 minutes before `startAt` until 30 minutes after
  `endAt`, not cancelled.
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

## Audio recording (free, on the host's laptop)

The host (organizer) can record the **audio** of an in-app call. Everything
is free:

- no paid API, no cloud storage, no card;
- no Cloud Functions / Blaze plan.

A small Node service, `server/recorder/`, runs on the host's laptop during
the meeting. It joins the LiveKit room as a hidden bot (`recorder-bot`) and
mixes everyone's audio into one mono track. It saves the track as Opus in
an `.ogg` file (about 32 kbps) **on that laptop's disk**, using the bundled
free `ffmpeg-static` binary.

### Run the recorder

```sh
cd server/recorder
npm install
cp .env.example .env   # fill in LiveKit + the service-account path
npm start
```

- **Service account:** the Firebase service-account JSON comes from Project
  settings → Service accounts → Generate new private key (free). Keep it out
  of git.
- **Phone access:** find the laptop's LAN IP (`ipconfig` on Windows) and
  allow port 8082 on private networks. The phone must be on the **same
  Wi-Fi**.
- **Check it:** `http://<ip>:8082/health` should answer.

Details: `server/recorder/README.md`.

### Point the app at it

Set `RECORDER_URL` in `livekit.local.json` (git-ignored), e.g.
`"RECORDER_URL": "http://192.168.0.23:8082"`. Then run as usual:

```sh
flutter run --dart-define-from-file=livekit.local.json
```

For a one-off you can also pass
`--dart-define=RECORDER_URL=http://192.168.0.23:8082` on top.

- **Android, plain http:** debug and profile builds allow cleartext (their
  `AndroidManifest.xml` sets `android:usesCleartextTraffic="true"`).
  Release builds keep it off. To record from a release build, add the same
  attribute to the release manifest, or put the recorder behind https.
- **Flutter web:** add its origin to the recorder's `ALLOWED_ORIGINS`
  (e.g. `http://localhost:5000` with
  `flutter run -d chrome --web-port 5000 …`).

Without `RECORDER_URL`, the Record button explains **"Recording service is
not set up"**, with a "Setup steps" button. Nothing fails.

### In the call

1. **Start:** the host taps **Record**, then confirms "Start recording this
   meeting? Everyone in the call will be notified."
2. **The app calls the recorder:** `POST /recording/start` with the host's
   Firebase ID token.
3. **The recorder checks the request:**
   - the caller is the organizer and an Admin;
   - the meeting is in-app;
   - it's inside the join window.
4. **What everyone sees:**
   - a red-dot **"Recording 0:00"** chip with a running timer;
   - a banner when it starts.
5. **Telling the others:** the host's app sends a LiveKit data message
   (`recording-started`, topic `recording`, with the host's name and the
   seconds recorded so far) to everyone. It re-sends it to anyone who joins
   later, so late joiners see the chip and the notice too.
6. **Participants' notice:** each participant gets "<Host> started recording
   this meeting's audio." with **OK** or **Leave meeting**. Nobody can be
   left out of the mix individually.
7. **Stop:** tapping Record again (red, "Stop recording") stops it
   (`POST /recording/stop`) and sends `recording-stopped`. The host sees
   "Recording saved to Meeting records" with **Open**.
8. **Leaving while recording:**
   - "End meeting for everyone" stops the recording automatically;
   - just leaving asks "Stop recording and leave?".
9. **Error messages, each with Retry:**
   - "Recorder service is not reachable"
   - "Not allowed"
   - "Too many recordings running"

The recorder also stops by itself:

- after `MAX_MINUTES` (default 180);
- at the meeting's end + 30 min;
- 2 minutes after the last person left;
- when the room closes;
- on Ctrl+C (the file is finalized cleanly).

### Listening later

Go to Profile → **Meeting records**:

- **The list:** each meeting row shows "N recordings".
- **The record screen:** a meeting's record has a **Recordings** section.
  It's a live list of `meetingRecords/{mid}/recordings`, newest first,
  with:
  - date / time, duration and size;
  - Recording… / Ready / Failed badges.
- **Actions:**
  - **Play:** downloads the file through the authenticated `GET`, then
    opens a player with play / pause, a seek bar and 1x / 1.5x / 2x
    (`audioplayers`).
  - **Download:** on Android, saves into the app's Downloads folder and
    says where; on web, a browser download.
  - **Delete:** asks first; the recorder deletes the file and its doc.
- **Recorder unreachable:** the metadata is still listed, with "Connect to
  the laptop that runs the recorder on the same network."

### Privacy and limits

- **Participants are always told:** the notice, the chip and the banner.
- **The audio stays on the host's laptop.** It's never uploaded. Firestore
  holds only small metadata, which only the server writes; the rules let
  the host Admin read it and refuse every client write.
- **Downloading and deleting:** only the host Admin (the recording's own
  `organizerId`) may download or delete a file.
- **Disk:** about **14 MB per hour**, in
  `server/recorder/recordings/<meetingId>/<recordingId>.ogg`
  (git-ignored, like `.env` and service-account files).
- **Limits:** at most `MAX_JOBS` recordings at once (default 2). The laptop
  must stay on and awake: free hosting can't run the recorder, because the
  files live on the machine's disk.
- **Interruptions:** if the laptop sleeps or crashes mid-recording, the next
  start marks that recording **Failed** ("interrupted"). The audio written
  until then stays on disk.

### Code map

| What | Where |
|------|-------|
| Interface (state idle / starting / recording / stopping / error) | `MeetingRecordingController` |
| The real controller | `RecorderMeetingRecordingController` |
| HTTP calls (`http.Client`; `MockClient` / `PreviewRecorderServer` in tests) | `RecorderClient` |
| Providers | `meetingRecordingControllerFactoryProvider`, `recorderClientProvider`, `recorderHttpClientProvider`, `recorderIdTokenProvider` |
| Metadata | `MeetingRecording` + `MeetingRecordingRepository` |
| Player | `RecordingPlayer` (`AudioplayersRecordingPlayer`) |
| Saving a file | `RecordingFileSaver` |
| Call UI | `call_recording.dart` |
| Record screen section | `recordings_section.dart` |
| Player sheet | `recording_player_sheet.dart` |

The host's private **Meeting records** also keep the typed / pasted
transcript and notes. Live transcription (speech-to-text) was removed.
