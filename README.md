# ProTrack

**One app for projects, tasks, leave, chat and video meetings.**

ProTrack is a team project management app built with Flutter and Firebase. Instead of juggling a task board, a chat group, a meeting link and a leave spreadsheet, a team uses one app with two views: **Admin** (plans and approves) and **Member** (delivers and requests).

Runs on **Android** and **Web**.

## Screenshots

| Login | Home | Calendar | Chat |
|---|---|---|---|
| <img src="docs/screenshots/login.png" width="200"> | <img src="docs/screenshots/home.png" width="200"> | <img src="docs/screenshots/calendar.png" width="200"> | <img src="docs/screenshots/chat.png" width="200"> |

| Meet | Instant meeting | Report | Profile |
|---|---|---|---|
| <img src="docs/screenshots/meet.png" width="200"> | <img src="docs/screenshots/instant-meeting.png" width="200"> | <img src="docs/screenshots/report.png" width="200"> | <img src="docs/screenshots/profile.png" width="200"> |

## Why ProTrack

Most teams run a single project across four tools: tasks in one app, decisions in WhatsApp, meetings on a separate link, and leave requests in conversation. Context gets lost and nobody sees work, people and availability together. ProTrack puts them in one flow.

## Features

**For Admins**
- Create, edit, archive, complete and delete projects; add members and assign tasks with priority and deadline
- Approve or reject leave requests, see who is on leave in the team list
- Schedule meetings or start an instant video meeting, and end it for everyone
- Create chat groups
- Analytics: task status, project progress, monthly leave

**For Members**
- Home with their projects, deadlines and a live meeting card
- My Tasks across all projects: update status, subtasks, comments, "Need help" requests
- Apply for leave and track the balance (used, remaining, pending)
- Join meetings in one tap from a notification

**For everyone**
- Email and password login (and Google sign-in), role-based access
- 1:1 chat, "Message yourself" and group chat with unread counts, delete chat, delete message (for me / for everyone)
- In-app video meetings (LiveKit): lobby, participant grid, mic, camera, screen share on web
- Calendar of task deadlines and meetings
- Global search over projects, tasks, people, meetings and chats
- Profile photos, light and dark themes, responsive layouts from phone to desktop
- In-app notification center

## Tech stack

| Area | Choice |
|---|---|
| App | Flutter (Android + Web) |
| State management | Riverpod |
| Navigation | go_router with role-aware redirects |
| Backend | Firebase Authentication and Cloud Firestore |
| Video meetings | LiveKit (`livekit_client`) |
| Optional server | Node.js token server in `server/livekit-token/` |
| Tests | `flutter test` and Firestore rules tests (Node, Firebase emulator) |

Everything runs on free tiers. No paid service or card is required.

## Architecture

Feature-first structure. Each feature has three layers:

```
lib/
  app/          theme and app setup
  core/         shared widgets, utils, responsive helpers
  features/
    auth/ projects/ tasks/ chat/ leave/ meetings/
    notifications/ calendar/ reports/ search/ profile/ team/ home/
  navigation/   bottom bars and app bar for Admin and Member
  routing/      go_router routes and redirects
  dev_preview/  run the UI with fake data and no Firebase
```

Inside a feature: `data/` (models and Firestore repositories), `application/` (providers and logic), `presentation/` (screens and widgets). UI code never talks to Firestore directly, only through repositories.

Permissions are enforced by **Firestore Security Rules** (`firestore.rules`), not only hidden in the UI, and the rules are covered by emulator tests in `firestore-tests/`.

## Getting started

### Prerequisites
- Flutter SDK (stable) and Android Studio or VS Code
- A free Firebase project with **Authentication** (Email/Password, optional Google) and **Cloud Firestore** enabled
- Node.js and Java 21+ (only for the Firestore rules tests)

### 1. Clone and install
```sh
git clone https://github.com/UrwaJamil/ProTrack.git
cd ProTrack
flutter pub get
```

### 2. Connect your own Firebase project
```sh
dart pub global activate flutterfire_cli
flutterfire configure
```
This regenerates `lib/firebase_options.dart` for your project. Then deploy the rules and indexes:
```sh
firebase deploy --only firestore:rules,firestore:indexes --project <your-project-id>
```

### 3. Run
```sh
flutter run
```
Pick a device (Android emulator, phone or Chrome). Register an account and choose **Admin** or **Member** on the register screen.

### 4. Enable video meetings (optional)
Video meetings need a free LiveKit Cloud project. Copy `livekit.local.example.json` to `livekit.local.json` (it is git-ignored), fill in your values, and run:
```sh
flutter run --dart-define-from-file=livekit.local.json
```
Without it, everything else works and meeting buttons say "Video meetings are not configured". Full steps and the security note are in [docs/MEETING_SETUP.md](docs/MEETING_SETUP.md).

For a real deployment, use the **token endpoint** instead of putting the LiveKit secret in the app: the Vercel project also deploys `api/token.js` (`/api/token`, free on the Hobby plan). It checks the Firebase user is invited and returns a LiveKit token. The web build and the APK then need only `LIVEKIT_URL` and `LIVEKIT_TOKEN_URL`, with no key or secret. Setup: [docs/MEETING_SETUP.md](docs/MEETING_SETUP.md), section 6.

### 5. Preview the UI without Firebase
```sh
flutter run -t lib/dev_preview/main_preview.dart
```

## Tests

```sh
flutter analyze
flutter test
cd firestore-tests && npm install && npm test
npm test   # repo root: token endpoint rules (node:test, no network)
```

## Documentation

| File | What it covers |
|---|---|
| [docs/CLAUDE.md](docs/CLAUDE.md) | Developer guide: architecture, decisions, Firestore data model, security rules, UI design system, navigation |
| [docs/PLAN.md](docs/PLAN.md) | Build phases, decisions and known limitations per feature |
| [docs/MEETING_SETUP.md](docs/MEETING_SETUP.md) | LiveKit setup, free plan limits, token server |

## Security notes

- Never commit `livekit.local.json`, `.env` files or service-account JSON. They are git-ignored.
- With the default development setup the LiveKit API secret is inside the app build. That is fine for a demo or trusted testers; for public release use the token server in `server/livekit-token/`.

## Known limitations

- Notifications are in-app only. There are no push notifications when the app is closed (that needs a server).
- Meetings are not recorded or transcribed.
- iOS is not set up.

## Author

Built by **Urwa Jamil**.