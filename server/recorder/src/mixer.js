// Mixes several mono 16-bit PCM tracks into one stream, sample by sample.
//
// Each subscribed audio track pushes its frames into its own queue; the job
// pulls a fixed number of samples on a wall-clock schedule (see
// samplesDue), so the output timeline stays correct: a track with nothing
// queued (muted, silent, gone) contributes silence. The mix is a simple
// sum, clamped to the int16 range (clipping protection).

const SAMPLE_RATE = 48000;
const INT16_MAX = 32767;
const INT16_MIN = -32768;

class TrackQueue {
  constructor() {
    this.chunks = [];
    this.offset = 0; // read position inside chunks[0]
    this.length = 0; // samples queued
  }

  push(samples) {
    if (samples.length === 0) return;
    this.chunks.push(samples);
    this.length += samples.length;
  }

  /** Drops the oldest samples until at most [max] are queued. */
  trim(max) {
    while (this.length > max && this.chunks.length) {
      const head = this.chunks[0];
      const available = head.length - this.offset;
      const excess = this.length - max;
      if (available <= excess) {
        this.chunks.shift();
        this.offset = 0;
        this.length -= available;
      } else {
        this.offset += excess;
        this.length -= excess;
      }
    }
  }

  /** Adds up to [n] queued samples into [acc]; missing ones are silence. */
  addInto(acc, n) {
    let i = 0;
    while (i < n && this.chunks.length) {
      const head = this.chunks[0];
      const take = Math.min(n - i, head.length - this.offset);
      for (let k = 0; k < take; k++) acc[i + k] += head[this.offset + k];
      i += take;
      this.offset += take;
      this.length -= take;
      if (this.offset >= head.length) {
        this.chunks.shift();
        this.offset = 0;
      }
    }
  }
}

class Mixer {
  /**
   * @param {object} [opts]
   * @param {number} [opts.maxBufferedSamples] per track; older audio is
   *   dropped past this (a track that runs ahead can't add latency forever).
   */
  constructor({ maxBufferedSamples = SAMPLE_RATE } = {}) {
    this.maxBufferedSamples = maxBufferedSamples;
    this.tracks = new Map();
  }

  get trackCount() {
    return this.tracks.size;
  }

  addTrack(id) {
    if (!this.tracks.has(id)) this.tracks.set(id, new TrackQueue());
  }

  removeTrack(id) {
    this.tracks.delete(id);
  }

  /** Queues mono int16 [samples] for track [id] (added if new). */
  push(id, samples) {
    this.addTrack(id);
    const q = this.tracks.get(id);
    q.push(samples);
    q.trim(this.maxBufferedSamples);
  }

  /** The next [n] mixed samples (silence where nothing is queued). */
  read(n) {
    const acc = new Int32Array(n);
    for (const q of this.tracks.values()) q.addInto(acc, n);
    return clampToInt16(acc);
  }
}

function clampToInt16(acc) {
  const out = new Int16Array(acc.length);
  for (let i = 0; i < acc.length; i++) {
    const v = acc[i];
    out[i] = v > INT16_MAX ? INT16_MAX : v < INT16_MIN ? INT16_MIN : v;
  }
  return out;
}

/**
 * How many samples the output should have gained by [nowMs] since
 * [startMs], minus the [written] ones (never negative).
 */
function samplesDue(startMs, nowMs, written, sampleRate = SAMPLE_RATE) {
  const expected = Math.floor(((nowMs - startMs) * sampleRate) / 1000);
  return Math.max(0, expected - written);
}

module.exports = { Mixer, samplesDue, clampToInt16, SAMPLE_RATE };
