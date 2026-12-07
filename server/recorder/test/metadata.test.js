const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createMetadata } = require('../src/metadata');
const { createJournal, recoverInterrupted } = require('../src/journal');
const { loadConfig } = require('../src/config');
const { ffmpegArgs } = require('../src/encoder');
const { fakeDb } = require('./fakes');

const P = 'meetingRecords/m1/recordings/r1';

test('create / finish / fail / remove write the documented fields', async () => {
  const db = fakeDb();
  const md = createMetadata(db, { timestamp: () => 'TS' });
  await md.create({ meetingId: 'm1', recordingId: 'r1', organizerId: 'host', fileName: 'r1.ogg' });
  assert.deepEqual(db.docs.get(P), {
    organizerId: 'host',
    meetingId: 'm1',
    status: 'recording',
    startedAt: 'TS',
    endedAt: null,
    durationSec: 0,
    sizeBytes: 0,
    fileName: 'r1.ogg',
    format: 'ogg-opus',
  });
  await md.finish({ meetingId: 'm1', recordingId: 'r1', durationSec: 750.4, sizeBytes: 5800000.2 });
  assert.equal(db.docs.get(P).status, 'ready');
  assert.equal(db.docs.get(P).durationSec, 750);
  assert.equal(db.docs.get(P).sizeBytes, 5800000);
  await md.fail({ meetingId: 'm1', recordingId: 'r1', errorCode: 'encoder-failed' });
  assert.equal(db.docs.get(P).status, 'failed');
  assert.equal(db.docs.get(P).errorCode, 'encoder-failed');
  assert.deepEqual(await md.get('m1', 'r1'), db.docs.get(P));
  await md.remove('m1', 'r1');
  assert.equal(await md.get('m1', 'r1'), null);
});

test('interrupted recordings (journal) are marked failed on the next start', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rec-'));
  fs.mkdirSync(path.join(dir, 'm1'));
  fs.writeFileSync(path.join(dir, 'm1', 'r1.ogg'), Buffer.alloc(123));
  const db = fakeDb();
  const md = createMetadata(db, { timestamp: () => 'TS' });
  await md.create({ meetingId: 'm1', recordingId: 'r1', organizerId: 'host', fileName: 'r1.ogg' });
  const journal = createJournal(dir);
  await journal.add({ meetingId: 'm1', recordingId: 'r1', fileName: 'r1.ogg' });
  await recoverInterrupted({ journal, metadata: md, recordingsDir: dir });
  assert.equal(db.docs.get(P).status, 'failed');
  assert.equal(db.docs.get(P).errorCode, 'interrupted');
  assert.equal(db.docs.get(P).sizeBytes, 123);
  assert.deepEqual(journal.list(), []);
  fs.rmSync(dir, { recursive: true, force: true });
});

test('config defaults and parsing', () => {
  const c = loadConfig({});
  assert.deepEqual(c.missing, ['LIVEKIT_URL', 'LIVEKIT_API_KEY', 'LIVEKIT_API_SECRET']);
  assert.equal(c.port, 8082);
  assert.equal(c.maxJobs, 2);
  assert.equal(c.maxMinutes, 180);
  assert.equal(path.basename(c.recordingsDir), 'recordings');
  assert.deepEqual(c.allowedOrigins, []);
  const d = loadConfig({
    LIVEKIT_URL: 'wss://x',
    LIVEKIT_API_KEY: 'k',
    LIVEKIT_API_SECRET: 's',
    PORT: '9000',
    MAX_JOBS: '1',
    MAX_MINUTES: 'nope',
    ALLOWED_ORIGINS: 'http://localhost:5000, http://a.b ',
  });
  assert.deepEqual(d.missing, []);
  assert.equal(d.port, 9000);
  assert.equal(d.maxJobs, 1);
  assert.equal(d.maxMinutes, 180);
  assert.deepEqual(d.allowedOrigins, ['http://localhost:5000', 'http://a.b']);
});

test('ffmpeg encodes mono 48 kHz PCM to Opus/Ogg at 32 kbps', () => {
  const a = ffmpegArgs('out.ogg');
  const after = (flag) => a[a.indexOf(flag) + 1];
  assert.equal(after('-f'), 's16le');
  assert.equal(after('-ar'), '48000');
  assert.equal(after('-ac'), '1');
  assert.equal(after('-c:a'), 'libopus');
  assert.equal(after('-b:a'), '32k');
  assert.equal(a.at(-1), 'out.ogg');
});
