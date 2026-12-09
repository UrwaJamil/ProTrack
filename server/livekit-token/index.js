// ProTrack LiveKit token server (optional; see README.md).
//
// POST /token
//   Authorization: Bearer <Firebase ID token>
//   body: { "meetingId": "<id>" }
// -> 200 { "token": "<LiveKit JWT>" }
//
// The caller must be the meeting's organizer or one of its participantIds,
// and the meeting must be in-app, not cancelled, not ended (410) and inside
// the join window (meeting_access.js). The LiveKit identity is the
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
// Rules shared with the Vercel function (api/token.js).
const {
  TOKEN_TTL,
  isValidMeetingId,
  checkMeetingAccess,
  meetingGrant,
} = require('./meeting_access');

const { LIVEKIT_URL, LIVEKIT_API_KEY, LIVEKIT_API_SECRET } = process.env;
if (!LIVEKIT_URL || !LIVEKIT_API_KEY || !LIVEKIT_API_SECRET) {
  console.error(
    'Missing LIVEKIT_URL, LIVEKIT_API_KEY or LIVEKIT_API_SECRET. See README.md.',
  );
  process.exit(1);
}

admin.initializeApp();
const db = admin.firestore();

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
  if (!isValidMeetingId(meetingId)) {
    return res.status(400).json({ error: 'bad meetingId' });
  }

  const snap = await db.doc(`meetings/${meetingId}`).get();
  const access = checkMeetingAccess(
    snap.exists ? snap.data() : null,
    user.uid,
    Date.now(),
  );
  if (!access.ok) return res.status(access.status).json({ error: access.error });

  // The display name comes from the users doc, not from the request.
  const profile = await db.doc(`users/${user.uid}`).get();
  const name = (profile.exists && profile.data().name) || user.name || 'Guest';

  const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
    identity: user.uid,
    name: String(name).slice(0, 60),
    ttl: TOKEN_TTL,
  });
  at.addGrant(meetingGrant(meetingId));
  // Logs only who joined which meeting, never tokens or secrets.
  console.log(`token issued: meeting=${meetingId} uid=${user.uid}`);
  return res.json({ token: await at.toJwt() });
});

const port = Number(process.env.PORT) || 8080;
app.listen(port, () => {
  console.log(`LiveKit token server on http://localhost:${port}`);
});
