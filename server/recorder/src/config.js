// Reads the service's settings from the environment (.env). Never logs the
// LiveKit key / secret.
const path = require('path');

function positiveInt(value, fallback) {
  const n = Number.parseInt(value, 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

function loadConfig(env = process.env) {
  const missing = ['LIVEKIT_URL', 'LIVEKIT_API_KEY', 'LIVEKIT_API_SECRET'].filter(
    (k) => !env[k],
  );
  return {
    missing,
    livekit: {
      url: env.LIVEKIT_URL || '',
      apiKey: env.LIVEKIT_API_KEY || '',
      apiSecret: env.LIVEKIT_API_SECRET || '',
    },
    port: positiveInt(env.PORT, 8082),
    maxJobs: positiveInt(env.MAX_JOBS, 2),
    maxMinutes: positiveInt(env.MAX_MINUTES, 180),
    recordingsDir: path.resolve(env.RECORDINGS_DIR || './recordings'),
    allowedOrigins: (env.ALLOWED_ORIGINS || '')
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean),
  };
}

module.exports = { loadConfig };
