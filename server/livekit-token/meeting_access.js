// Who may get a LiveKit token for a meeting. Pure (no Firebase, no
// network), shared by the Express server (index.js) and the Vercel
// function (api/token.js), and unit-tested in test/.
//
// Mirrors the app (lib/features/meetings/application/meeting_join.dart):
// the call opens 10 minutes before startAt and closes at meetingClosesAt
// (endAt + 30 minutes; instant meetings: startedAt, or startAt before the
// host joins, + 3 hours), unless the host ended it for everyone (endedAt).

const OPENS_BEFORE_MS = 10 * 60 * 1000;
const CLOSES_AFTER_MS = 30 * 60 * 1000;
const INSTANT_MAX_MS = 3 * 60 * 60 * 1000;
const TOKEN_TTL = '2h';

const MEETING_ID_RE = /^[A-Za-z0-9_-]{1,128}$/;

function isValidMeetingId(id) {
  return typeof id === 'string' && MEETING_ID_RE.test(id);
}

// Firestore Timestamp (toMillis), Date, or epoch millis -> millis, else NaN.
function toMillis(v) {
  if (v == null) return NaN;
  if (typeof v.toMillis === 'function') return v.toMillis();
  if (v instanceof Date) return v.getTime();
  if (typeof v === 'number') return v;
  return NaN;
}

// When the call closes by itself (the app's meetingClosesAt).
function meetingClosesAtMs(m) {
  if (m.instant === true) {
    const from = m.startedAt ? toMillis(m.startedAt) : toMillis(m.startAt);
    return from + INSTANT_MAX_MS;
  }
  return toMillis(m.endAt) + CLOSES_AFTER_MS;
}

// Returns { ok: true } or { ok: false, status, error } for meeting data `m`
// (null when the doc doesn't exist), the verified `uid` and `nowMs`.
function checkMeetingAccess(m, uid, nowMs) {
  if (!m) return { ok: false, status: 404, error: 'not found' };

  const invited =
    !!uid &&
    (m.organizerId === uid ||
      (Array.isArray(m.participantIds) && m.participantIds.includes(uid)));
  if (!invited) return { ok: false, status: 403, error: 'not invited' };
  if (m.status === 'cancelled') {
    return { ok: false, status: 403, error: 'cancelled' };
  }
  if (m.inApp !== true) return { ok: false, status: 403, error: 'not in-app' };

  // Ended for everyone by the host: nobody gets back in.
  if (m.endedAt) return { ok: false, status: 410, error: 'ended' };

  const start = toMillis(m.startAt);
  const closes = meetingClosesAtMs(m);
  if (Number.isNaN(start) || Number.isNaN(closes)) {
    return { ok: false, status: 403, error: 'bad meeting' };
  }
  if (nowMs > closes) return { ok: false, status: 410, error: 'ended' };
  if (nowMs < start - OPENS_BEFORE_MS) {
    return { ok: false, status: 403, error: 'too early' };
  }
  return { ok: true };
}

// The LiveKit grant for a meeting: its own room only.
function meetingGrant(meetingId) {
  return {
    roomJoin: true,
    room: meetingId,
    canPublish: true,
    canSubscribe: true,
    canPublishData: true,
  };
}

module.exports = {
  OPENS_BEFORE_MS,
  CLOSES_AFTER_MS,
  INSTANT_MAX_MS,
  TOKEN_TTL,
  isValidMeetingId,
  meetingClosesAtMs,
  checkMeetingAccess,
  meetingGrant,
};
