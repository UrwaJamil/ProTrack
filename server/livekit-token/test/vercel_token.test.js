// The Vercel function (api/token.js) with fake dependencies: no Firebase,
// no LiveKit, no network. Run: npm test (repo root or here).

const test = require('node:test');
const assert = require('node:assert/strict');
const { createHandler, isAllowedOrigin } = require('../../../api/token');

const NOW = Date.UTC(2026, 11, 10, 15, 0);
const ts = (ms) => ({ toMillis: () => ms });
const MEETING = {
  organizerId: 'host',
  participantIds: ['p1'],
  status: 'scheduled',
  inApp: true,
  startAt: ts(NOW),
  endAt: ts(NOW + 60 * 60 * 1000),
};

function fakeDeps(over = {}) {
  const minted = [];
  return {
    minted,
    verifyIdToken: async (t) => {
      if (t === 'good-host') return { uid: 'host' };
      if (t === 'good-p1') return { uid: 'p1', name: 'From token' };
      if (t === 'good-x') return { uid: 'stranger' };
      throw new Error('bad');
    },
    getMeeting: async (id) => (id === 'm1' ? MEETING : null),
    getUserName: async (uid) => (uid === 'host' ? 'Host Name' : undefined),
    mintToken: async (args) => {
      minted.push(args);
      return 'jwt-for-' + args.identity;
    },
    now: () => NOW,
    ...over,
  };
}

function fakeRes() {
  return {
    statusCode: 200,
    headers: {},
    body: '',
    setHeader(k, v) {
      this.headers[k.toLowerCase()] = v;
    },
    end(b) {
      this.body = b || '';
    },
    json() {
      return this.body ? JSON.parse(this.body) : undefined;
    },
  };
}

async function call(deps, { method = 'POST', headers = {}, body } = {}) {
  const res = fakeRes();
  await createHandler(() => deps)({ method, headers, body }, res);
  return res;
}

const auth = (t) => ({ authorization: `Bearer ${t}` });

test('200 with a token for the organizer; identity and name from the server', async () => {
  const deps = fakeDeps();
  const res = await call(deps, {
    headers: auth('good-host'),
    body: { meetingId: 'm1', name: 'Spoofed' },
  });
  assert.equal(res.statusCode, 200);
  assert.deepEqual(res.json(), { token: 'jwt-for-host' });
  assert.deepEqual(deps.minted, [
    { identity: 'host', name: 'Host Name', meetingId: 'm1' },
  ]);
});

test('a JSON string body works too (participant, name from the ID token)', async () => {
  const deps = fakeDeps();
  const res = await call(deps, {
    headers: auth('good-p1'),
    body: JSON.stringify({ meetingId: 'm1' }),
  });
  assert.equal(res.statusCode, 200);
  assert.equal(deps.minted[0].name, 'From token');
});

test('status codes: 401, 400, 403, 404, 410, 405', async () => {
  const d = fakeDeps();
  assert.equal((await call(d, { body: { meetingId: 'm1' } })).statusCode, 401);
  assert.equal(
    (await call(d, { headers: auth('nope'), body: { meetingId: 'm1' } }))
      .statusCode,
    401,
  );
  assert.equal(
    (await call(d, { headers: auth('good-host'), body: { meetingId: 'a/b' } }))
      .statusCode,
    400,
  );
  assert.equal(
    (await call(d, { headers: auth('good-x'), body: { meetingId: 'm1' } }))
      .statusCode,
    403,
  );
  assert.equal(
    (await call(d, { headers: auth('good-host'), body: { meetingId: 'm2' } }))
      .statusCode,
    404,
  );
  const ended = fakeDeps({
    getMeeting: async () => ({ ...MEETING, endedAt: ts(NOW) }),
  });
  assert.equal(
    (await call(ended, { headers: auth('good-host'), body: { meetingId: 'm1' } }))
      .statusCode,
    410,
  );
  assert.equal((await call(d, { method: 'GET' })).statusCode, 405);
  assert.equal(d.minted.length, 0);
});

test('500 with a generic message on config or backend errors', async () => {
  const res = fakeRes();
  await createHandler(() => {
    throw new Error('token endpoint not configured');
  })({ method: 'POST', headers: auth('good-host'), body: { meetingId: 'm1' } }, res);
  assert.equal(res.statusCode, 500);
  assert.deepEqual(res.json(), { error: 'server error' });

  const broken = fakeDeps({
    getMeeting: async () => {
      throw new Error('firestore down');
    },
  });
  const r2 = await call(broken, {
    headers: auth('good-host'),
    body: { meetingId: 'm1' },
  });
  assert.equal(r2.statusCode, 500);
  assert.deepEqual(r2.json(), { error: 'server error' });
});

test('CORS: preflight from allowed origins, none for unknown ones', async () => {
  const d = fakeDeps();
  const pre = await call(d, {
    method: 'OPTIONS',
    headers: { origin: 'https://protrack-io.vercel.app' },
  });
  assert.equal(pre.statusCode, 204);
  assert.equal(
    pre.headers['access-control-allow-origin'],
    'https://protrack-io.vercel.app',
  );
  assert.match(pre.headers['access-control-allow-headers'], /Authorization/);
  assert.match(pre.headers['access-control-allow-headers'], /Content-Type/);

  const bad = await call(d, {
    method: 'OPTIONS',
    headers: { origin: 'https://evil.example' },
  });
  assert.equal(bad.statusCode, 403);
  assert.equal(bad.headers['access-control-allow-origin'], undefined);

  // Android sends no Origin: no CORS headers, request handled normally.
  const android = await call(d, {
    headers: auth('good-host'),
    body: { meetingId: 'm1' },
  });
  assert.equal(android.statusCode, 200);
  assert.equal(android.headers['access-control-allow-origin'], undefined);

  assert.equal(isAllowedOrigin('http://localhost:5000'), true);
  assert.equal(isAllowedOrigin('http://127.0.0.1:8080'), true);
  assert.equal(isAllowedOrigin('https://protrack-io-git-main-x.vercel.app'), true);
  assert.equal(isAllowedOrigin('https://protrack-io.vercel.app.evil.com'), false);
  assert.equal(isAllowedOrigin('http://protrack-io.vercel.app'), false);
});
