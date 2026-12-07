const test = require('node:test');
const assert = require('node:assert/strict');
const { JobManager, autoStopReason } = require('../src/jobs');
const { createMetadata } = require('../src/metadata');
const { fakeDb, fakeRecorderFactory } = require('./fakes');

const min = 60 * 1000;

function setup({ maxJobs = 2, maxMinutes = 180, recorder = fakeRecorderFactory() } = {}) {
  let now = 1_000_000;
  let n = 0;
  const db = fakeDb();
  const metadata = createMetadata(db, { timestamp: () => 'TS' });
  const jobs = new JobManager({
    maxJobs,
    maxMinutes,
    recordingsDir: '/rec',
    createRecorder: recorder,
    metadata,
    now: () => now,
    newId: () => `r${++n}`,
  });
  return {
    jobs,
    db,
    recorder,
    advance: (ms) => {
      now += ms;
    },
    nowMs: () => now,
  };
}

const startArgs = (meetingId, extra = {}) => ({
  meetingId,
  organizerId: 'host',
  meetingEndMs: 1_000_000 + 60 * min,
  ...extra,
});

test('start writes "recording" metadata and is idempotent per meeting', async () => {
  const { jobs, db, recorder } = setup();
  const a = await jobs.start(startArgs('m1'));
  assert.equal(a.recordingId, 'r1');
  assert.equal(a.alreadyRunning, false);
  const b = await jobs.start(startArgs('m1'));
  assert.equal(b.recordingId, 'r1');
  assert.equal(b.alreadyRunning, true);
  assert.equal(recorder.made.length, 1);
  assert.equal(jobs.size, 1);
  const doc = db.docs.get('meetingRecords/m1/recordings/r1');
  assert.equal(doc.status, 'recording');
  assert.equal(doc.organizerId, 'host');
  assert.equal(doc.meetingId, 'm1');
  assert.equal(doc.fileName, 'r1.ogg');
  assert.equal(doc.format, 'ogg-opus');
  assert.equal(recorder.made[0].args.filePath.replaceAll('\\', '/'), '/rec/m1/r1.ogg');
});

test('another organizer cannot hijack a running job', async () => {
  const { jobs } = setup();
  await jobs.start(startArgs('m1'));
  await assert.rejects(jobs.start(startArgs('m1', { organizerId: 'x' })), (e) => e.status === 403);
});

test('global limit MAX_JOBS -> 429 too-many-jobs', async () => {
  const { jobs } = setup({ maxJobs: 2 });
  await jobs.start(startArgs('m1'));
  await jobs.start(startArgs('m2'));
  await assert.rejects(jobs.start(startArgs('m3')), (e) => e.status === 429 && e.code === 'too-many-jobs');
  await jobs.stop('m1');
  await jobs.start(startArgs('m3')); // a slot freed up
});

test('stop finalizes: status ready + duration + size, and frees the slot', async () => {
  const { jobs, db, recorder } = setup();
  await jobs.start(startArgs('m1'));
  const r = await jobs.stop('m1');
  assert.deepEqual(r, { recordingId: 'r1', durationSec: 61, sizeBytes: 2048, reason: 'stopped' });
  const doc = db.docs.get('meetingRecords/m1/recordings/r1');
  assert.equal(doc.status, 'ready');
  assert.equal(doc.durationSec, 61);
  assert.equal(doc.sizeBytes, 2048);
  assert.equal(doc.endedAt, 'TS');
  assert.equal(jobs.size, 0);
  assert.equal(await jobs.stop('m1'), null); // nothing running
  assert.equal(recorder.made[0].stopped, 1);
});

test('concurrent stops share one finalize', async () => {
  const { jobs, recorder } = setup();
  await jobs.start(startArgs('m1'));
  const [a, b] = await Promise.all([jobs.stop('m1'), jobs.stop('m1')]);
  assert.deepEqual(a, b);
  assert.equal(recorder.made[0].stopped, 1);
});

test('a failed start marks the doc failed with an error code', async () => {
  const { jobs, db } = setup({ recorder: fakeRecorderFactory({ failStart: true }) });
  await assert.rejects(jobs.start(startArgs('m1')), (e) => e.code === 'recorder-start-failed');
  const doc = db.docs.get('meetingRecords/m1/recordings/r1');
  assert.equal(doc.status, 'failed');
  assert.equal(doc.errorCode, 'join-failed');
  assert.equal(jobs.size, 0);
});

test('a failed finalize marks the doc failed', async () => {
  const recorder = fakeRecorderFactory();
  const { jobs, db } = setup({ recorder });
  await jobs.start(startArgs('m1'));
  recorder.made[0].stop = async () => {
    throw Object.assign(new Error('x'), { code: 'encoder-failed' });
  };
  await assert.rejects(jobs.stop('m1'));
  const doc = db.docs.get('meetingRecords/m1/recordings/r1');
  assert.equal(doc.status, 'failed');
  assert.equal(doc.errorCode, 'encoder-failed');
  assert.equal(jobs.size, 0);
});

test('autoStopReason: max duration, meeting end + 30 min, empty room for 2 min', () => {
  const opts = { maxMinutes: 180 };
  const job = { startedAt: 0, meetingEndMs: 60 * min, emptySince: null };
  assert.equal(autoStopReason(job, 10 * min, opts), null);
  assert.equal(autoStopReason(job, 90 * min, opts), 'meeting-ended');
  assert.equal(autoStopReason({ ...job, meetingEndMs: 999 * min }, 180 * min, opts), 'max-duration');
  assert.equal(autoStopReason({ ...job, emptySince: 5 * min }, 6 * min, opts), null);
  assert.equal(autoStopReason({ ...job, emptySince: 5 * min }, 7 * min, opts), 'room-empty');
});

test('tick auto-stops after 2 minutes without humans (not before)', async () => {
  const { jobs, db, recorder, advance } = setup();
  await jobs.start(startArgs('m1'));
  const rec = recorder.made[0];
  rec.humans = 0;
  await jobs.tick(); // empty since now
  advance(60 * 1000);
  await jobs.tick();
  assert.equal(jobs.size, 1);
  rec.humans = 1; // someone came back: the clock resets
  await jobs.tick();
  rec.humans = 0;
  advance(1000);
  await jobs.tick();
  advance(119 * 1000);
  await jobs.tick();
  assert.equal(jobs.size, 1);
  advance(1000);
  await jobs.tick();
  assert.equal(jobs.size, 0);
  assert.equal(db.docs.get('meetingRecords/m1/recordings/r1').status, 'ready');
});

test('tick auto-stops at MAX_MINUTES and at meeting end + 30 min', async () => {
  const a = setup({ maxMinutes: 1 });
  await a.jobs.start(startArgs('m1', { meetingEndMs: Infinity }));
  a.advance(59 * 1000);
  await a.jobs.tick();
  assert.equal(a.jobs.size, 1);
  a.advance(1000);
  await a.jobs.tick();
  assert.equal(a.jobs.size, 0);

  const b = setup();
  await b.jobs.start(startArgs('m1', { meetingEndMs: b.nowMs() + 10 * min }));
  b.advance(39 * min);
  await b.jobs.tick();
  assert.equal(b.jobs.size, 1);
  b.advance(1 * min);
  await b.jobs.tick();
  assert.equal(b.jobs.size, 0);
});

test('the room closing by itself stops the job', async () => {
  const { jobs, recorder, db } = setup();
  await jobs.start(startArgs('m1'));
  recorder.made[0].args.onEnded('room-closed');
  await new Promise((r) => setImmediate(r));
  await new Promise((r) => setImmediate(r));
  assert.equal(jobs.size, 0);
  assert.equal(db.docs.get('meetingRecords/m1/recordings/r1').status, 'ready');
});

test('stopAll finalizes every job (SIGTERM)', async () => {
  const { jobs, db } = setup();
  await jobs.start(startArgs('m1'));
  await jobs.start(startArgs('m2'));
  await jobs.stopAll();
  assert.equal(jobs.size, 0);
  assert.equal(db.docs.get('meetingRecords/m1/recordings/r1').status, 'ready');
  assert.equal(db.docs.get('meetingRecords/m2/recordings/r2').status, 'ready');
});
