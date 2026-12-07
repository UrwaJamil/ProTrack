// Authorization with a mocked firebase-admin (verifyIdToken + Firestore
// reads are plain functions here).
const test = require('node:test');
const assert = require('node:assert/strict');
const { createAuth, inWindow } = require('../src/auth');

const NOW = Date.UTC(2026, 11, 6, 14, 0);
const min = 60 * 1000;

const users = {
  host: { defaultRole: 'leader' },
  admin2: { defaultRole: 'leader' },
  member: { defaultRole: 'member' },
};
const baseMeeting = {
  organizerId: 'host',
  inApp: true,
  status: 'scheduled',
  startAt: { toMillis: () => NOW - 5 * min },
  endAt: { toMillis: () => NOW + 55 * min },
};

function makeAuth({ meetings = { m1: baseMeeting }, now = NOW } = {}) {
  return createAuth({
    verifyIdToken: async (t) => {
      if (!t.startsWith('ok:')) throw new Error('bad token');
      return { uid: t.slice(3) };
    },
    getUser: async (uid) => users[uid] || null,
    getMeeting: async (id) => meetings[id] || null,
    now: () => now,
  });
}

const rejects = (p, code) => assert.rejects(p, (e) => e.code === code);

test('authenticate needs a verified Bearer token', async () => {
  const auth = makeAuth();
  await rejects(auth.authenticate(undefined), 'missing-token');
  await rejects(auth.authenticate('Basic x'), 'missing-token');
  await rejects(auth.authenticate('Bearer nope'), 'invalid-token');
  assert.equal(await auth.authenticate('Bearer ok:host'), 'host');
});

test('start: the organizer Admin of an in-app meeting inside its window', async () => {
  const auth = makeAuth();
  const m = await auth.authorizeStart('host', 'm1');
  assert.equal(m.organizerId, 'host');
});

test('start: organizer only (another Admin is refused)', async () => {
  await rejects(makeAuth().authorizeStart('admin2', 'm1'), 'not-organizer');
});

test('start: Admin only (a Member listed as organizer is refused)', async () => {
  const auth = makeAuth({ meetings: { m1: { ...baseMeeting, organizerId: 'member' } } });
  await rejects(auth.authorizeStart('member', 'm1'), 'not-admin');
  await rejects(makeAuth().authorizeStart('ghost', 'm1'), 'not-admin'); // no users doc
});

test('start: in-app meetings only, existing, not cancelled, valid id', async () => {
  const ext = makeAuth({ meetings: { m1: { ...baseMeeting, inApp: undefined } } });
  await rejects(ext.authorizeStart('host', 'm1'), 'not-in-app');
  const cancelled = makeAuth({ meetings: { m1: { ...baseMeeting, status: 'cancelled' } } });
  await rejects(cancelled.authorizeStart('host', 'm1'), 'cancelled');
  await rejects(makeAuth().authorizeStart('host', 'missing'), 'meeting-not-found');
  await rejects(makeAuth().authorizeStart('host', '../etc'), 'bad-meeting-id');
});

test('start: only inside the window (10 min before start .. end + 30 min)', async () => {
  const at = (now) => makeAuth({ now }).authorizeStart('host', 'm1');
  const start = NOW - 5 * min;
  const end = NOW + 55 * min;
  await rejects(at(start - 11 * min), 'outside-window');
  await at(start - 10 * min);
  await at(end + 30 * min);
  await rejects(at(end + 31 * min), 'outside-window');
  assert.equal(inWindow({ startAt: null, endAt: null }, NOW), false);
});

test('recording owner: Admin + the doc\'s own organizerId', async () => {
  const auth = makeAuth();
  await auth.authorizeRecordingOwner('host', { organizerId: 'host' });
  await rejects(auth.authorizeRecordingOwner('admin2', { organizerId: 'host' }), 'not-organizer');
  await rejects(auth.authorizeRecordingOwner('member', { organizerId: 'member' }), 'not-admin');
  await rejects(auth.authorizeRecordingOwner('host', null), 'recording-not-found');
});
