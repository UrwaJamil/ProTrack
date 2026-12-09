// ProTrack LiveKit token server (optional; see README.md).
//
// POST /token
//   Authorization: Bearer <Firebase ID token>
//   body: { "meetingId": "<id>" }
// -> 200 { "token": "<LiveKit JWT>" }
//
// The caller must be the meeting's organizer or one of its participantIds,
// and the meeting must not be cancelled. The LiveKit identity is the
// verified Firebase uid and the room is the meeting id, so a client can't
// pick someone else's identity or another room.
//
// Env: LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET,
//      GOOGLE_APPLICATION_CREDENTIALS (service-account JSON path; not
//      needed on Google Cloud, where default credentials work),
//      optional PORT (default 8080), CORS_ORIGINS (comma-separated; default
//      allows any origin, which is fine because every call needs a valid
//      Firebase ID token).

const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');
const { AccessToken } = require('livekit-server-sdk');

const { LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET } = process.env;
if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) {
  console.error(
    'Missing LIVEKIT_URL, LIVEKIT_API_KEY or LIVEKIT_API_SECRET. See README.md.',
  );
  process.exit(1);
}

admin.initializeApp();
const db = admin.firestore();

// Same as the app (meeting_join.dart): open from 10 minutes before the
// start until 30 minutes after the end.
const OPENS_BEFORE_MS = 10 * 60 * 1000;
const CLOSES_AFTER_MS = 30 * 60 * 1000;
// Instant meetings (instant: true) stay open this long after the host
// joined (startedAt), or after startAt before that (the app's
// instantMeetingMaxDuration).
const INSTANT_MAX_MS = 3 * 60 * 60 * 1000;
const TOKEN_TTL = '2h';

const app = express();
const origins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
app.use(cors(origins.length ? { origin: origins } : undefined));
app.use(express.json({ limit: '4kb' }));

app.get('/healthz', (_req, res) => res.send('ok'));

app.post('/token', async (req, res) => {
  const match = /^Bearer (.+)$/.exec(req.get('Authorization') || '');
  if (!match) return res.status(401).json({ error: 'missing token' });

  let user;
  try {
    user = await admin.auth().verifyIdToken(match[1]);
  } catch {
    return res.status(401).json({ error: 'invalid token' });
  }

  const meetingId = req.body && req.body.meetingId;
  if (typeof meetingId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(meetingId)) {
    return res.status(400).json({ error: 'bad meetingId' });
  }

  const snap = await db.doc(`meetings/${meetingId}`).get();
  if (!snap.exists) return res.status(404).json({ error: 'not found' });
  const m = snap.data();

  const invited =
    m.organizerId === user.uid ||
    (Array.isArray(m.participantIds) && m.participantIds.includes(user.uid));
  if (!invited) return res.status(403).json({ error: 'not invited' });
  if (m.status === 'cancelled') {
    return res.status(403).json({ error: 'cancelled' });
  }
  if (m.inApp !== true) return res.status(403).json({ error: 'not in-app' });

  // Ended for everyone by the host: nobody gets back in.
  if (m.endedAt) return res.status(403).json({ error: 'ended' });

  const now = Date.now();
  const start = m.startAt.toMillis();
  const closes =
    m.instant === true
      ? (m.startedAt ? m.startedAt.toMillis() : start) + INSTANT_MAX_MS
      : m.endAt.toMillis() + CLOSES_AFTER_MS;
  if (now < start - OPENS_BEFORE_MS || now > closes) {
    return res.status(403).json({ error: 'outside the join window' });
  }

  // The display name comes from the users doc, not from the request.
  const profile = await db.doc(`users/${user.uid}`).get();
  const name = (profile.exists && profile.data().name) || user.name || 'Guest';

  const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
    identity: user.uid,
    name: String(name).slice(0, 60),
    ttl: TOKEN_TTL,
  });
  at.addGrant({
    roomJoin: true,
    room: meetingId,
    canPublish: true,
    canSubscribe: true,
    canPublishData: true,
  });
  // Logs only who joined which meeting, never tokens or secrets.
  console.log(`token issued: meeting=${meetingId} uid=${user.uid}`);
  return res.json({ token: await at.toJwt() });
});

const port = Number(process.env.PORT) || 8080;
app.listen(port, () => {
  console.log(`LiveKit token server on http://localhost:${port}`);
});
