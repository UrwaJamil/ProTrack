// Join-window and endedAt rules (meeting_access.js), shared by the Express
// server and the Vercel function. Run: npm test (repo root or here).

const test = require('node:test');
const assert = require('node:assert/strict');
const {
  checkMeetingAccess,
  meetingClosesAtMs,
  isValidMeetingId,
  meetingGrant,
} = require('../meeting_access');

const MIN = 60 * 1000;
const HOUR = 60 * MIN;
// A Firestore-Timestamp-like value.
const ts = (ms) => ({ toMillis: () => ms });

const START = Date.UTC(2026, 11, 10, 15, 0);
const scheduled = (over = {}) => ({
  organizerId: 'host',
  participantIds: ['host', 'p1'],
  status: 'scheduled',
  inApp: true,
  startAt: ts(START),
  endAt: ts(START + HOUR),
  ...over,
});
const instant = (over = {}) =>
  scheduled({ instant: true, endAt: ts(START + 30 * MIN), ...over });

test('scheduled meeting: opens 10 minutes before startAt', () => {
  const m = scheduled();
  assert.deepEqual(checkMeetingAccess(m, 'p1', START - 11 * MIN), {
    ok: false,
    status: 403,
    error: 'too early',
  });
  assert.equal(checkMeetingAccess(m, 'p1', START - 10 * MIN).ok, true);
  assert.equal(checkMeetingAccess(m, 'host', START).ok, true);
});

test('scheduled meeting: closes 30 minutes after endAt with 410', () => {
  const m = scheduled();
  assert.equal(meetingClosesAtMs(m), START + HOUR + 30 * MIN);
  assert.equal(checkMeetingAccess(m, 'p1', START + HOUR + 30 * MIN).ok, true);
  const late = checkMeetingAccess(m, 'p1', START + HOUR + 30 * MIN + 1);
  assert.equal(late.ok, false);
  assert.equal(late.status, 410);
});

test('instant meeting: open 3 h from startedAt, or from startAt before', () => {
  const before = instant();
  assert.equal(meetingClosesAtMs(before), START + 3 * HOUR);
  assert.equal(checkMeetingAccess(before, 'p1', START + 2 * HOUR).ok, true);
  assert.equal(checkMeetingAccess(before, 'p1', START + 3 * HOUR + 1).status, 410);

  const started = instant({ startedAt: ts(START + HOUR) });
  assert.equal(meetingClosesAtMs(started), START + 4 * HOUR);
  // Past endAt + 30 min, but instant meetings ignore endAt.
  assert.equal(checkMeetingAccess(started, 'p1', START + 3.5 * HOUR).ok, true);
  assert.equal(checkMeetingAccess(started, 'p1', START + 4 * HOUR + 1).status, 410);
});

test('endedAt set: 410 for everyone, even inside the window', () => {
  const m = scheduled({ startedAt: ts(START), endedAt: ts(START + 5 * MIN) });
  for (const uid of ['host', 'p1']) {
    assert.deepEqual(checkMeetingAccess(m, uid, START + 10 * MIN), {
      ok: false,
      status: 410,
      error: 'ended',
    });
  }
});

test('only the organizer or a participant', () => {
  const m = scheduled({ participantIds: ['p1'] });
  assert.equal(checkMeetingAccess(m, 'host', START).ok, true);
  assert.equal(checkMeetingAccess(m, 'p1', START).ok, true);
  assert.equal(checkMeetingAccess(m, 'stranger', START).status, 403);
  assert.equal(checkMeetingAccess(m, '', START).status, 403);
});

test('missing, cancelled and external meetings', () => {
  assert.equal(checkMeetingAccess(null, 'p1', START).status, 404);
  assert.equal(
    checkMeetingAccess(scheduled({ status: 'cancelled' }), 'p1', START).status,
    403,
  );
  assert.equal(
    checkMeetingAccess(scheduled({ inApp: undefined }), 'p1', START).status,
    403,
  );
});

test('meeting id validation and grant', () => {
  assert.equal(isValidMeetingId('abc_DEF-123'), true);
  for (const bad of ['', 'a/b', '../x', 'a b', 42, null, 'x'.repeat(129)]) {
    assert.equal(isValidMeetingId(bad), false);
  }
  assert.deepEqual(meetingGrant('m1'), {
    roomJoin: true,
    room: 'm1',
    canPublish: true,
    canSubscribe: true,
    canPublishData: true,
  });
});
