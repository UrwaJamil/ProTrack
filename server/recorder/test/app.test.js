// The HTTP API over fake deps (mocked firebase-admin, fake recorder), on a
// real port: auth on every endpoint, start/stop, Range playback, delete.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createApp } = require('../src/app');
const { createAuth } = require('../src/auth');
const { createMetadata } = require('../src/metadata');
const { JobManager } = require('../src/jobs');
const { fakeDb, fakeRecorderFactory } = require('./fakes');

const NOW = Date.now();
const min = 60 * 1000;

async function harness(t, { allowedOrigins = [] } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rec-app-'));
  const db = fakeDb();
  const metadata = createMetadata(db, { timestamp: () => 'TS' });
  const meetings = {
    m1: {
      organizerId: 'host',
      inApp: true,
      startAt: { toMillis: () => NOW - 5 * min },
      endAt: { toMillis: () => NOW + 55 * min },
    },
    m2: {
      organizerId: 'host',
      inApp: true,
      startAt: { toMillis: () => NOW - 5 * min },
      endAt: { toMillis: () => NOW + 55 * min },
    },
    ext: {
      organizerId: 'host',
      startAt: { toMillis: () => NOW - 5 * min },
      endAt: { toMillis: () => NOW + 55 * min },
    },
  };
  const users = { host: { defaultRole: 'leader' }, admin2: { defaultRole: 'leader' }, mem: { defaultRole: 'member' } };
  const auth = createAuth({
    verifyIdToken: async (tok) => {
      if (!tok.startsWith('ok:')) throw new Error('bad');
      return { uid: tok.slice(3) };
    },
    getUser: async (uid) => users[uid] || null,
    getMeeting: async (id) => meetings[id] || null,
  });
  let n = 0;
  const recorder = fakeRecorderFactory();
  const jobs = new JobManager({
    maxJobs: 1,
    maxMinutes: 180,
    recordingsDir: dir,
    createRecorder: (args) => {
      const rec = recorder(args);
      const stop = rec.stop;
      rec.stop = async () => {
        fs.mkdirSync(path.dirname(args.filePath), { recursive: true });
        fs.writeFileSync(args.filePath, Buffer.from('OggS0123456789'));
        return stop();
      };
      return rec;
    },
    metadata,
    newId: () => `r${++n}`,
  });
  const app = createApp({ auth, jobs, metadata, recordingsDir: dir, allowedOrigins });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  t.after(() => {
    server.close();
    fs.rmSync(dir, { recursive: true, force: true });
  });
  const base = `http://127.0.0.1:${server.address().port}`;
  const call = (method, p, { uid, body, headers = {} } = {}) =>
    fetch(base + p, {
      method,
      headers: {
        ...(uid ? { Authorization: `Bearer ok:${uid}` } : {}),
        ...(body ? { 'Content-Type': 'application/json' } : {}),
        ...headers,
      },
      body: body ? JSON.stringify(body) : undefined,
    });
  return { call, db, dir, jobs };
}

const json = async (res) => ({ status: res.status, body: await res.json() });

test('health needs no token', async (t) => {
  const { call } = await harness(t);
  assert.deepEqual(await json(await call('GET', '/health')), { status: 200, body: { ok: true, jobs: 0 } });
});

test('every other endpoint needs a valid Firebase ID token', async (t) => {
  const { call } = await harness(t);
  for (const [m, p] of [
    ['POST', '/recording/start'],
    ['POST', '/recording/stop'],
    ['GET', '/recordings/m1/r1/file'],
    ['DELETE', '/recordings/m1/r1'],
  ]) {
    const body = m === 'POST' ? { meetingId: 'm1' } : undefined;
    const res = await call(m, p, { body });
    assert.equal(res.status, 401, `${m} ${p}`);
    const bad = await call(m, p, { body, headers: { Authorization: 'Bearer nope' } });
    assert.equal(bad.status, 401, `${m} ${p} (bad token)`);
  }
});

test('start / stop by the organizer Admin; others refused', async (t) => {
  const { call, db } = await harness(t);
  assert.equal((await call('POST', '/recording/start', { uid: 'admin2', body: { meetingId: 'm1' } })).status, 403);
  assert.equal((await call('POST', '/recording/start', { uid: 'mem', body: { meetingId: 'm1' } })).status, 403);
  const ext = await json(await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'ext' } }));
  assert.deepEqual(ext, { status: 403, body: { error: 'not-in-app' } });
  assert.equal((await call('POST', '/recording/start', { uid: 'host', body: { meetingId: '' } })).status, 400);

  const started = await json(await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm1' } }));
  assert.equal(started.status, 200);
  assert.equal(started.body.recordingId, 'r1');
  assert.equal(started.body.alreadyRunning, false);
  const again = await json(await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm1' } }));
  assert.equal(again.body.alreadyRunning, true);

  assert.equal((await call('POST', '/recording/stop', { uid: 'admin2', body: { meetingId: 'm1' } })).status, 403);
  const stopped = await json(await call('POST', '/recording/stop', { uid: 'host', body: { meetingId: 'm1' } }));
  assert.equal(stopped.status, 200);
  assert.equal(stopped.body.stopped, true);
  assert.equal(db.docs.get('meetingRecords/m1/recordings/r1').status, 'ready');
  const none = await json(await call('POST', '/recording/stop', { uid: 'host', body: { meetingId: 'm1' } }));
  assert.deepEqual(none.body, { stopped: false });
});

test('MAX_JOBS reached -> 429 too-many-jobs', async (t) => {
  const { call } = await harness(t); // maxJobs: 1
  assert.equal((await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm1' } })).status, 200);
  const res = await json(await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm2' } }));
  assert.deepEqual(res, { status: 429, body: { error: 'too-many-jobs' } });
});

test('file: host-only, 409 while recording, Range support', async (t) => {
  const { call } = await harness(t);
  await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm1' } });
  assert.equal((await call('GET', '/recordings/m1/r1/file', { uid: 'host' })).status, 409);
  await call('POST', '/recording/stop', { uid: 'host', body: { meetingId: 'm1' } });

  assert.equal((await call('GET', '/recordings/m1/r1/file', { uid: 'admin2' })).status, 403);
  assert.equal((await call('GET', '/recordings/m1/r1/file', { uid: 'mem' })).status, 403);
  assert.equal((await call('GET', '/recordings/m1/nope/file', { uid: 'host' })).status, 404);

  const full = await call('GET', '/recordings/m1/r1/file', { uid: 'host' });
  assert.equal(full.status, 200);
  assert.equal(full.headers.get('content-type'), 'audio/ogg');
  assert.equal(full.headers.get('accept-ranges'), 'bytes');
  assert.equal(await full.text(), 'OggS0123456789');

  const part = await call('GET', '/recordings/m1/r1/file', { uid: 'host', headers: { Range: 'bytes=4-7' } });
  assert.equal(part.status, 206);
  assert.equal(part.headers.get('content-range'), 'bytes 4-7/14');
  assert.equal(await part.text(), '0123');

  const dl = await call('GET', '/recordings/m1/r1/file?download=1', { uid: 'host' });
  assert.match(dl.headers.get('content-disposition'), /attachment; filename="r1\.ogg"/);
});

test('delete: host-only, removes the file and the doc', async (t) => {
  const { call, db, dir } = await harness(t);
  await call('POST', '/recording/start', { uid: 'host', body: { meetingId: 'm1' } });
  assert.equal((await call('DELETE', '/recordings/m1/r1', { uid: 'host' })).status, 409);
  await call('POST', '/recording/stop', { uid: 'host', body: { meetingId: 'm1' } });
  const file = path.join(dir, 'm1', 'r1.ogg');
  assert.ok(fs.existsSync(file));
  assert.equal((await call('DELETE', '/recordings/m1/r1', { uid: 'admin2' })).status, 403);
  const res = await json(await call('DELETE', '/recordings/m1/r1', { uid: 'host' }));
  assert.deepEqual(res, { status: 200, body: { deleted: true } });
  assert.equal(fs.existsSync(file), false);
  assert.equal(db.docs.has('meetingRecords/m1/recordings/r1'), false);
  assert.equal((await call('GET', '/recordings/m1/r1/file', { uid: 'host' })).status, 404);
});

test('CORS only for ALLOWED_ORIGINS', async (t) => {
  const { call } = await harness(t, { allowedOrigins: ['http://localhost:5000'] });
  const ok = await call('OPTIONS', '/recording/start', {
    headers: { Origin: 'http://localhost:5000', 'Access-Control-Request-Method': 'POST' },
  });
  assert.equal(ok.headers.get('access-control-allow-origin'), 'http://localhost:5000');
  const other = await call('OPTIONS', '/recording/start', {
    headers: { Origin: 'http://evil.example', 'Access-Control-Request-Method': 'POST' },
  });
  assert.equal(other.headers.get('access-control-allow-origin'), null);
});
