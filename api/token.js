// Vercel serverless function: POST /api/token (docs/MEETING_SETUP.md).
//
// The same contract as server/livekit-token (the Express server):
//   Authorization: Bearer <Firebase ID token>
//   body: { "meetingId": "<id>" }
// -> 200 { "token": "<LiveKit JWT>" }
// Errors: 400 bad meetingId, 401 missing/invalid ID token, 403 not allowed,
// 404 meeting not found, 405 wrong method, 410 meeting ended, 500 other.
//
// Who may join is decided by server/livekit-token/meeting_access.js, shared
// with the Express server.
//
// Env (Vercel → Settings → Environment Variables, never in the repo):
//   FIREBASE_SERVICE_ACCOUNT_JSON  the service-account JSON, as one string
//   LIVEKIT_API_KEY, LIVEKIT_API_SECRET
//   CORS_ORIGINS                   optional extra origins, comma-separated
//
// Never logs tokens, keys or the secret.

const {
  TOKEN_TTL,
  isValidMeetingId,
  checkMeetingAccess,
  meetingGrant,
} = require('../server/livekit-token/meeting_access');

// Web origins allowed to call this from a browser. Same-origin calls from
// the deployed app need no CORS; the Android app sends no Origin at all.
const DEFAULT_ORIGINS = [
  /^https:\/\/protrack-io\.vercel\.app$/,
  // This project's preview deployments.
  /^https:\/\/protrack-io-[a-z0-9-]+\.vercel\.app$/,
  /^http:\/\/localhost(:\d+)?$/,
  /^http:\/\/127\.0\.0\.1(:\d+)?$/,
];

function isAllowedOrigin(origin, extra = []) {
  return (
    DEFAULT_ORIGINS.some((re) => re.test(origin)) || extra.includes(origin)
  );
}

function extraOrigins() {
  return (process.env.CORS_ORIGINS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

// Real dependencies: firebase-admin and livekit-server-sdk, loaded on the
// first request so tests (with fakes) need neither package nor network.
let realDeps;
function defaultDeps() {
  if (realDeps) return realDeps;
  const admin = require('firebase-admin');
  const { AccessToken } = require('livekit-server-sdk');

  const { LIVEKIT_API_KEY, LIVEKIT_API_SECRET } = process.env;
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (!LIVEKIT_API_KEY || !LIVEKIT_API_SECRET || !raw) {
    throw new Error('token endpoint not configured');
  }
  let serviceAccount;
  try {
    serviceAccount = JSON.parse(raw);
  } catch {
    // Never echo the value: it holds a private key.
    throw new Error('FIREBASE_SERVICE_ACCOUNT_JSON is not valid JSON');
  }

  const app = admin.apps.length
    ? admin.app()
    : admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
  const db = app.firestore();

  realDeps = {
    verifyIdToken: (idToken) => app.auth().verifyIdToken(idToken),
    getMeeting: async (id) => {
      const snap = await db.doc(`meetings/${id}`).get();
      return snap.exists ? snap.data() : null;
    },
    getUserName: async (uid) => {
      const snap = await db.doc(`users/${uid}`).get();
      return snap.exists ? snap.data().name : undefined;
    },
    mintToken: ({ identity, name, meetingId }) => {
      const at = new AccessToken(LIVEKIT_API_KEY, LIVEKIT_API_SECRET, {
        identity,
        name,
        ttl: TOKEN_TTL,
      });
      at.addGrant(meetingGrant(meetingId));
      return at.toJwt();
    },
    now: () => Date.now(),
  };
  return realDeps;
}

function header(req, name) {
  const v = req.headers && req.headers[name.toLowerCase()];
  return Array.isArray(v) ? v[0] : v;
}

function send(res, status, body) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json');
  res.end(JSON.stringify(body));
}

function readBody(req) {
  const b = req.body;
  if (b && typeof b === 'object') return b;
  if (typeof b === 'string') {
    try {
      return JSON.parse(b);
    } catch {
      return null;
    }
  }
  return null;
}

// `getDeps` returns the dependencies (overridden in tests).
function createHandler(getDeps = defaultDeps) {
  return async function handler(req, res) {
    const origin = header(req, 'origin');
    if (origin) {
      if (!isAllowedOrigin(origin, extraOrigins())) {
        return send(res, 403, { error: 'origin not allowed' });
      }
      res.setHeader('Access-Control-Allow-Origin', origin);
      res.setHeader('Vary', 'Origin');
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
      res.setHeader(
        'Access-Control-Allow-Headers',
        'Authorization, Content-Type',
      );
      res.setHeader('Access-Control-Max-Age', '600');
    }
    if (req.method === 'OPTIONS') {
      res.statusCode = 204;
      return res.end();
    }
    if (req.method !== 'POST') {
      res.setHeader('Allow', 'POST, OPTIONS');
      return send(res, 405, { error: 'method not allowed' });
    }

    const match = /^Bearer (.+)$/.exec(header(req, 'authorization') || '');
    if (!match) return send(res, 401, { error: 'missing token' });

    let deps;
    try {
      deps = getDeps();
    } catch (e) {
      // A config problem: the message names the variable, never its value.
      console.error(`token endpoint: ${e.message}`);
      return send(res, 500, { error: 'server error' });
    }

    let user;
    try {
      user = await deps.verifyIdToken(match[1]);
    } catch {
      return send(res, 401, { error: 'invalid token' });
    }

    const body = readBody(req);
    const meetingId = body && body.meetingId;
    if (!isValidMeetingId(meetingId)) {
      return send(res, 400, { error: 'bad meetingId' });
    }

    try {
      const meeting = await deps.getMeeting(meetingId);
      const access = checkMeetingAccess(meeting, user.uid, deps.now());
      if (!access.ok) return send(res, access.status, { error: access.error });

      // The display name comes from the users doc, not from the request.
      const name =
        (await deps.getUserName(user.uid)) || user.name || 'Guest';
      const token = await deps.mintToken({
        identity: user.uid,
        name: String(name).slice(0, 60),
        meetingId,
      });
      // Logs only who joined which meeting, never tokens or secrets.
      console.log(`token issued: meeting=${meetingId} uid=${user.uid}`);
      return send(res, 200, { token });
    } catch (e) {
      console.error(`token endpoint failed: ${e && e.name ? e.name : 'error'}`);
      return send(res, 500, { error: 'server error' });
    }
  };
}

module.exports = createHandler();
module.exports.createHandler = createHandler;
module.exports.isAllowedOrigin = isAllowedOrigin;
