// Recording metadata in meetingRecords/{meetingId}/recordings/{recordingId}.
// Only this service writes it (firebase-admin); the Firestore rules let the
// host Admin read it and refuse every client write.

const FORMAT = 'ogg-opus';

/**
 * @param {object} db a Firestore-like object with doc(path)
 * @param {object} opts
 * @param {() => unknown} opts.timestamp the value for startedAt / endedAt
 *   (FieldValue.serverTimestamp() in production)
 */
function createMetadata(db, { timestamp }) {
  const doc = (meetingId, recordingId) =>
    db.doc(`meetingRecords/${meetingId}/recordings/${recordingId}`);

  return {
    async create({ meetingId, recordingId, organizerId, fileName }) {
      await doc(meetingId, recordingId).set({
        organizerId,
        meetingId,
        status: 'recording',
        startedAt: timestamp(),
        endedAt: null,
        durationSec: 0,
        sizeBytes: 0,
        fileName,
        format: FORMAT,
      });
    },

    async finish({ meetingId, recordingId, durationSec, sizeBytes }) {
      await doc(meetingId, recordingId).update({
        status: 'ready',
        endedAt: timestamp(),
        durationSec: Math.max(0, Math.round(durationSec)),
        sizeBytes: Math.max(0, Math.round(sizeBytes)),
      });
    },

    async fail({ meetingId, recordingId, errorCode, durationSec = 0, sizeBytes = 0 }) {
      await doc(meetingId, recordingId).update({
        status: 'failed',
        errorCode: String(errorCode).slice(0, 60),
        endedAt: timestamp(),
        durationSec: Math.max(0, Math.round(durationSec)),
        sizeBytes: Math.max(0, Math.round(sizeBytes)),
      });
    },

    /** The doc's data, or null. */
    async get(meetingId, recordingId) {
      const snap = await doc(meetingId, recordingId).get();
      return snap.exists ? snap.data() : null;
    },

    async remove(meetingId, recordingId) {
      await doc(meetingId, recordingId).delete();
    },
  };
}

module.exports = { createMetadata, FORMAT };
