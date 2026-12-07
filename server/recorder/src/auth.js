// Who may do what. Every endpoint needs a verified Firebase ID token; only
// an Admin (users/{uid}.defaultRole == 'leader') who organizes the meeting
// may start / stop it, and only an Admin who owns a recording (its own
// organizerId, like the Firestore rules) may download or delete it.
const { HttpError } = require('./errors');

// Same as the app (meeting_join.dart) and the token server.
const OPENS_BEFORE_MS = 10 * 60 * 1000;
const CLOSES_AFTER_MS = 30 * 60 * 1000;

const ID_PATTERN = /^[A-Za-z0-9_-]{1,128}$/;

function isValidId(id) {
  return typeof id === 'string' && ID_PATTERN.test(id);
}

/** Firestore Timestamp, Date or epoch ms -> epoch ms (NaN otherwise). */
function toMillis(v) {
  if (v == null) return NaN;
  if (typeof v === 'number') return v;
  if (typeof v.toMillis === 'function') return v.toMillis();
  if (v instanceof Date) return v.getTime();
  return NaN;
}

/** Inside the join window: 10 min before the start to 30 min after the end. */
function inWindow(meeting, nowMs) {
  const start = toMillis(meeting.startAt);
  const end = toMillis(meeting.endAt);
  if (Number.isNaN(start) || Number.isNaN(end)) return false;
  return nowMs >= start - OPENS_BEFORE_MS && nowMs <= end + CLOSES_AFTER_MS;
}

/**
 * @param {object} deps
 * @param {(token: string) => Promise<{uid: string}>} deps.verifyIdToken
 * @param {(uid: string) => Promise<object|null>} deps.getUser
 * @param {(meetingId: string) => Promise<object|null>} deps.getMeeting
 * @param {() => number} [deps.now]
 */
function createAuth({ verifyIdToken, getUser, getMeeting, now = Date.now }) {
  async function authenticate(header) {
    const match = /^Bearer (.+)$/.exec(header || '');
    if (!match) throw new HttpError(401, 'missing-token');
    try {
      const decoded = await verifyIdToken(match[1]);
      if (!decoded || !decoded.uid) throw new Error('no uid');
      return decoded.uid;
    } catch {
      throw new HttpError(401, 'invalid-token');
    }
  }

  async function requireAdmin(uid) {
    const user = await getUser(uid);
    if (!user || user.defaultRole !== 'leader') {
      throw new HttpError(403, 'not-admin');
    }
  }

  /** The meeting, if [uid] organizes it and is an Admin. */
  async function requireOrganizer(uid, meetingId) {
    if (!isValidId(meetingId)) throw new HttpError(400, 'bad-meeting-id');
    await requireAdmin(uid);
    const meeting = await getMeeting(meetingId);
    if (!meeting) throw new HttpError(404, 'meeting-not-found');
    if (meeting.organizerId !== uid) throw new HttpError(403, 'not-organizer');
    return meeting;
  }

  /** Start: the organizer Admin, an in-app meeting, inside its window. */
  async function authorizeStart(uid, meetingId) {
    const meeting = await requireOrganizer(uid, meetingId);
    if (meeting.status === 'cancelled') throw new HttpError(403, 'cancelled');
    if (meeting.inApp !== true) throw new HttpError(403, 'not-in-app');
    if (!inWindow(meeting, now())) throw new HttpError(403, 'outside-window');
    return meeting;
  }

  /** Download / delete: an Admin who owns the recording doc. */
  async function authorizeRecordingOwner(uid, recording) {
    await requireAdmin(uid);
    if (!recording) throw new HttpError(404, 'recording-not-found');
    if (recording.organizerId !== uid) throw new HttpError(403, 'not-organizer');
    return recording;
  }

  return {
    authenticate,
    requireAdmin,
    requireOrganizer,
    authorizeStart,
    authorizeRecordingOwner,
  };
}

module.exports = {
  createAuth,
  inWindow,
  isValidId,
  toMillis,
  OPENS_BEFORE_MS,
  CLOSES_AFTER_MS,
};
