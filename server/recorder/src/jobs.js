// Recording jobs: at most one per meeting, at most MAX_JOBS at once, each
// auto-stopped at MAX_MINUTES, at meeting end + 30 min, or after the room
// has had no human participant for 2 minutes. Metadata follows each job
// (recording -> ready | failed).
const path = require('path');
const crypto = require('crypto');
const { HttpError } = require('./errors');
const { CLOSES_AFTER_MS } = require('./auth');

const EMPTY_GRACE_MS = 2 * 60 * 1000;

/**
 * Why [job] should stop now, or null. Pure, for tests.
 * @param {object} job { startedAt, meetingEndMs, emptySince }
 */
function autoStopReason(job, nowMs, { maxMinutes, emptyGraceMs = EMPTY_GRACE_MS }) {
  if (nowMs - job.startedAt >= maxMinutes * 60 * 1000) return 'max-duration';
  if (Number.isFinite(job.meetingEndMs) && nowMs >= job.meetingEndMs + CLOSES_AFTER_MS) {
    return 'meeting-ended';
  }
  if (job.emptySince != null && nowMs - job.emptySince >= emptyGraceMs) {
    return 'room-empty';
  }
  return null;
}

function newRecordingId() {
  // Sortable by time, unguessable suffix; matches the [A-Za-z0-9_-] id rule.
  return `${Date.now().toString(36)}-${crypto.randomBytes(6).toString('hex')}`;
}

class JobManager {
  /**
   * @param {object} o
   * @param {number} o.maxJobs
   * @param {number} o.maxMinutes
   * @param {string} o.recordingsDir
   * @param {(args: object) => object} o.createRecorder returns
   *   { start(): Promise, stop(): Promise<{durationSec, sizeBytes}>, humanCount(): number }
   *   and calls args.onEnded(reason) if the room closes by itself.
   * @param {object} o.metadata see metadata.js
   * @param {object} [o.journal] { add(entry), remove(recordingId) } (crash recovery)
   * @param {() => number} [o.now]
   * @param {() => string} [o.newId]
   * @param {(msg: string) => void} [o.log]
   */
  constructor({
    maxJobs,
    maxMinutes,
    recordingsDir,
    createRecorder,
    metadata,
    journal = null,
    now = Date.now,
    newId = newRecordingId,
    emptyGraceMs = EMPTY_GRACE_MS,
    log = () => {},
  }) {
    Object.assign(this, {
      maxJobs,
      maxMinutes,
      recordingsDir,
      createRecorder,
      metadata,
      journal,
      now,
      newId,
      emptyGraceMs,
      log,
    });
    this.jobs = new Map(); // meetingId -> job
  }

  get size() {
    return this.jobs.size;
  }

  active(meetingId) {
    return this.jobs.get(meetingId) || null;
  }

  /** Public view of a job (no recorder handle). */
  describe(job) {
    return {
      meetingId: job.meetingId,
      recordingId: job.recordingId,
      startedAt: job.startedAt,
      elapsedSec: Math.max(0, Math.floor((this.now() - job.startedAt) / 1000)),
    };
  }

  /**
   * Starts recording [meetingId] for [organizerId]. Idempotent: a running
   * job for the meeting is returned as is (alreadyRunning: true).
   */
  async start({ meetingId, organizerId, meetingEndMs }) {
    const existing = this.jobs.get(meetingId);
    if (existing) {
      if (existing.organizerId !== organizerId) {
        throw new HttpError(403, 'not-organizer');
      }
      if (existing.ready) await existing.ready;
      return { ...this.describe(existing), alreadyRunning: true };
    }
    if (this.jobs.size >= this.maxJobs) throw new HttpError(429, 'too-many-jobs');

    const recordingId = this.newId();
    const fileName = `${recordingId}.ogg`;
    const job = {
      meetingId,
      recordingId,
      organizerId,
      fileName,
      filePath: path.join(this.recordingsDir, meetingId, fileName),
      meetingEndMs,
      startedAt: this.now(),
      emptySince: null,
      recorder: null,
      stopping: null,
    };
    // Reserve the slot before any await, so two quick starts can't both run.
    this.jobs.set(meetingId, job);
    job.ready = (async () => {
      await this.metadata.create({ meetingId, recordingId, organizerId, fileName });
      job.recorder = this.createRecorder({
        meetingId,
        recordingId,
        filePath: job.filePath,
        onEnded: (reason) => {
          this.stop(meetingId, reason).catch(() => {});
        },
      });
      await job.recorder.start();
      job.startedAt = this.now();
      if (this.journal) await this.journal.add({ meetingId, recordingId, fileName });
    })();
    try {
      await job.ready;
      job.ready = null;
    } catch (e) {
      this.jobs.delete(meetingId);
      const code = (e && e.code) || 'join-failed';
      this.log(`start failed: meeting=${meetingId} recording=${recordingId} code=${code}`);
      if (job.recorder) await job.recorder.stop().catch(() => {});
      await this.metadata
        .fail({ meetingId, recordingId, errorCode: code })
        .catch(() => {});
      throw new HttpError(502, 'recorder-start-failed');
    }
    this.log(`recording started: meeting=${meetingId} recording=${recordingId}`);
    return { ...this.describe(job), alreadyRunning: false };
  }

  /**
   * Stops [meetingId]'s job and finalizes its file + metadata. Null when
   * nothing is running. Concurrent calls share one stop.
   */
  stop(meetingId, reason = 'stopped') {
    const job = this.jobs.get(meetingId);
    if (!job) return Promise.resolve(null);
    if (job.stopping) return job.stopping;
    job.stopping = (async () => {
      if (job.ready) await job.ready.catch(() => {});
      const { meetingId: mid, recordingId } = job;
      // The start failed meanwhile (it already marked the doc failed).
      if (this.jobs.get(mid) !== job || !job.recorder) return null;
      try {
        const { durationSec, sizeBytes } = await job.recorder.stop();
        await this.metadata.finish({ meetingId: mid, recordingId, durationSec, sizeBytes });
        this.log(`recording ready: meeting=${mid} recording=${recordingId} reason=${reason}`);
        return { recordingId, durationSec, sizeBytes, reason };
      } catch (e) {
        const code = (e && e.code) || 'finalize-failed';
        this.log(`recording failed: meeting=${mid} recording=${recordingId} code=${code}`);
        await this.metadata
          .fail({ meetingId: mid, recordingId, errorCode: code })
          .catch(() => {});
        throw new HttpError(500, 'recorder-stop-failed');
      } finally {
        this.jobs.delete(mid);
        if (this.journal) await this.journal.remove(recordingId).catch(() => {});
      }
    })();
    return job.stopping;
  }

  /** One auto-stop pass (run every few seconds). */
  async tick() {
    const nowMs = this.now();
    const stops = [];
    for (const job of this.jobs.values()) {
      if (!job.recorder || job.stopping || job.ready) continue;
      const humans = job.recorder.humanCount();
      if (humans > 0) job.emptySince = null;
      else if (job.emptySince == null) job.emptySince = nowMs;
      const reason = autoStopReason(job, nowMs, {
        maxMinutes: this.maxMinutes,
        emptyGraceMs: this.emptyGraceMs,
      });
      if (reason) stops.push(this.stop(job.meetingId, reason).catch(() => {}));
    }
    await Promise.all(stops);
  }

  /** Stops every job (SIGTERM / SIGINT), finalizing each file. */
  async stopAll(reason = 'shutdown') {
    await Promise.all(
      [...this.jobs.keys()].map((mid) => this.stop(mid, reason).catch(() => {})),
    );
  }
}

module.exports = { JobManager, autoStopReason, newRecordingId, EMPTY_GRACE_MS };
