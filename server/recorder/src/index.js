// ProTrack meeting recorder: runs on the host's laptop during meetings
// (see README.md). Free and local: LiveKit (your project), Firebase Admin
// (free), and the bundled ffmpeg binary. Recordings stay on this disk.
const fs = require('fs');
const admin = require('firebase-admin');
const ffmpegPath = require('ffmpeg-static');

const { loadConfig } = require('./config');
const { createAuth } = require('./auth');
const { createMetadata } = require('./metadata');
const { JobManager } = require('./jobs');
const { createJournal, recoverInterrupted } = require('./journal');
const { startEncoder } = require('./encoder');
const { createRoomRecorder } = require('./room_recorder');
const { createApp } = require('./app');

const log = (msg) => console.log(`[recorder] ${msg}`);

async function main() {
  const config = loadConfig();
  if (config.missing.length) {
    console.error(`Missing ${config.missing.join(', ')} in .env. See README.md.`);
    process.exit(1);
  }
  if (!ffmpegPath || !fs.existsSync(ffmpegPath)) {
    console.error('The bundled ffmpeg binary is missing. Run: npm rebuild ffmpeg-static');
    process.exit(1);
  }
  fs.mkdirSync(config.recordingsDir, { recursive: true });

  // GOOGLE_APPLICATION_CREDENTIALS points at the service-account JSON.
  admin.initializeApp();
  const db = admin.firestore();

  const metadata = createMetadata(db, {
    timestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  });
  const auth = createAuth({
    verifyIdToken: (t) => admin.auth().verifyIdToken(t),
    getUser: async (uid) => {
      const s = await db.doc(`users/${uid}`).get();
      return s.exists ? s.data() : null;
    },
    getMeeting: async (id) => {
      const s = await db.doc(`meetings/${id}`).get();
      return s.exists ? s.data() : null;
    },
  });
  const journal = createJournal(config.recordingsDir);
  await recoverInterrupted({ journal, metadata, recordingsDir: config.recordingsDir, log });

  const jobs = new JobManager({
    maxJobs: config.maxJobs,
    maxMinutes: config.maxMinutes,
    recordingsDir: config.recordingsDir,
    metadata,
    journal,
    log,
    createRecorder: ({ meetingId, filePath, onEnded }) =>
      createRoomRecorder({
        livekit: config.livekit,
        meetingId,
        filePath,
        startEncoder,
        ffmpegPath,
        onEnded,
      }),
  });
  const ticker = setInterval(() => jobs.tick().catch(() => {}), 5000);

  const app = createApp({
    auth,
    jobs,
    metadata,
    recordingsDir: config.recordingsDir,
    allowedOrigins: config.allowedOrigins,
    log,
  });
  const server = app.listen(config.port, '0.0.0.0', () => {
    log(`listening on http://0.0.0.0:${config.port} (max ${config.maxJobs} jobs, ${config.maxMinutes} min)`);
  });

  let closing = false;
  async function shutdown(signal) {
    if (closing) return;
    closing = true;
    log(`${signal}: finalizing ${jobs.size} recording(s)`);
    clearInterval(ticker);
    server.close();
    await jobs.stopAll('shutdown');
    process.exit(0);
  }
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}

main().catch((e) => {
  console.error(`recorder failed to start: ${(e && e.code) || (e && e.name) || 'error'}`);
  process.exit(1);
});
