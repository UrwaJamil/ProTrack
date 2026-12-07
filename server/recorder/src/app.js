// HTTP API. Every endpoint but /health needs Authorization: Bearer
// <Firebase ID token>.
//
//   POST   /recording/start {meetingId}       -> {recordingId, startedAt, elapsedSec, alreadyRunning}
//   POST   /recording/stop  {meetingId}       -> {stopped, recordingId?, durationSec?, sizeBytes?}
//   GET    /recordings/:meetingId/:recordingId/file   (audio/ogg, Range support)
//   DELETE /recordings/:meetingId/:recordingId        -> {deleted: true}
//   GET    /health                            -> {ok: true, jobs}
//
// Errors are {error: "<code>"} with 400 / 401 / 403 / 404 / 409 / 410 /
// 429 / 5xx. Logs carry ids and error codes only.
const fs = require('fs');
const path = require('path');
const express = require('express');
const cors = require('cors');
const { HttpError } = require('./errors');
const { isValidId, toMillis } = require('./auth');

const FILE_NAME = /^[A-Za-z0-9_-]{1,140}\.ogg$/;

/**
 * @param {object} o
 * @param {object} o.auth auth.js
 * @param {object} o.jobs jobs.js JobManager
 * @param {object} o.metadata metadata.js
 * @param {string} o.recordingsDir
 * @param {string[]} [o.allowedOrigins] CORS (the Flutter web app)
 */
function createApp({ auth, jobs, metadata, recordingsDir, allowedOrigins = [], log = () => {} }) {
  const app = express();
  app.disable('x-powered-by');
  app.use(
    cors({
      origin: allowedOrigins.length ? allowedOrigins : false,
      exposedHeaders: ['Content-Length', 'Content-Range', 'Accept-Ranges', 'Content-Disposition'],
      maxAge: 600,
    }),
  );
  app.use(express.json({ limit: '4kb' }));

  app.get('/health', (_req, res) => res.json({ ok: true, jobs: jobs.size }));

  const uidOf = (req) => auth.authenticate(req.get('Authorization'));

  function meetingIdOf(req) {
    const id = req.body && req.body.meetingId;
    if (!isValidId(id)) throw new HttpError(400, 'bad-meeting-id');
    return id;
  }

  app.post('/recording/start', async (req, res) => {
    const uid = await uidOf(req);
    const meetingId = meetingIdOf(req);
    const meeting = await auth.authorizeStart(uid, meetingId);
    const result = await jobs.start({
      meetingId,
      organizerId: uid,
      meetingEndMs: toMillis(meeting.endAt),
    });
    res.json(result);
  });

  app.post('/recording/stop', async (req, res) => {
    const uid = await uidOf(req);
    const meetingId = meetingIdOf(req);
    await auth.requireAdmin(uid);
    const job = jobs.active(meetingId);
    if (!job) {
      // Nothing running: still only the organizer learns that.
      await auth.requireOrganizer(uid, meetingId);
      return res.json({ stopped: false });
    }
    if (job.organizerId !== uid) throw new HttpError(403, 'not-organizer');
    const result = await jobs.stop(meetingId, 'stopped');
    res.json(result ? { stopped: true, ...result } : { stopped: false });
  });

  async function ownedRecording(req) {
    const uid = await uidOf(req);
    const { meetingId, recordingId } = req.params;
    if (!isValidId(meetingId)) throw new HttpError(400, 'bad-meeting-id');
    if (!isValidId(recordingId)) throw new HttpError(400, 'bad-recording-id');
    const rec = await auth.authorizeRecordingOwner(uid, await metadata.get(meetingId, recordingId));
    const job = jobs.active(meetingId);
    const running = job && job.recordingId === recordingId;
    return { meetingId, recordingId, rec, running };
  }

  function filePathOf(meetingId, rec) {
    if (typeof rec.fileName !== 'string' || !FILE_NAME.test(rec.fileName)) {
      throw new HttpError(410, 'file-missing');
    }
    return path.join(recordingsDir, meetingId, rec.fileName);
  }

  app.get('/recordings/:meetingId/:recordingId/file', async (req, res) => {
    const { meetingId, rec, running } = await ownedRecording(req);
    if (running || rec.status === 'recording') throw new HttpError(409, 'still-recording');
    const file = filePathOf(meetingId, rec);
    if (!fs.existsSync(file)) throw new HttpError(410, 'file-missing');
    const headers = { 'Content-Type': 'audio/ogg', 'Cache-Control': 'no-store' };
    if (req.query.download === '1') {
      headers['Content-Disposition'] = `attachment; filename="${rec.fileName}"`;
    }
    // express' sendFile answers Range requests (206 + Content-Range).
    await new Promise((resolve, reject) => {
      res.sendFile(file, { headers, acceptRanges: true, dotfiles: 'deny' }, (err) =>
        err && !res.headersSent ? reject(err) : resolve(),
      );
    });
  });

  app.delete('/recordings/:meetingId/:recordingId', async (req, res) => {
    const { meetingId, recordingId, rec, running } = await ownedRecording(req);
    if (running) throw new HttpError(409, 'still-recording');
    if (typeof rec.fileName === 'string' && FILE_NAME.test(rec.fileName)) {
      try {
        fs.unlinkSync(path.join(recordingsDir, meetingId, rec.fileName));
      } catch (e) {
        if (e.code !== 'ENOENT') throw new HttpError(500, 'file-delete-failed');
      }
    }
    await metadata.remove(meetingId, recordingId);
    log(`recording deleted: meeting=${meetingId} recording=${recordingId}`);
    res.json({ deleted: true });
  });

  app.use((_req, res) => res.status(404).json({ error: 'not-found' }));

  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    if (err instanceof HttpError) {
      return res.status(err.status).json({ error: err.code });
    }
    if (err && err.type === 'entity.parse.failed') {
      return res.status(400).json({ error: 'bad-json' });
    }
    log(`internal error: ${(err && err.code) || (err && err.name) || 'unknown'}`);
    res.status(500).json({ error: 'internal' });
  });

  return app;
}

module.exports = { createApp };
