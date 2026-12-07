// One recording: joins the LiveKit room (name = meeting id) as the hidden
// bot "recorder-bot", subscribes to every remote audio track, mixes them
// (mixer.js) on a wall-clock schedule and pipes the mix into the encoder
// (encoder.js). Audio never leaves this machine except into the local file.
const { AccessToken } = require('livekit-server-sdk');
const { Mixer, samplesDue, SAMPLE_RATE } = require('./mixer');

const BOT_IDENTITY = 'recorder-bot';
const PUMP_MS = 20;
// The mix runs this far behind real time so each track's frames are queued
// before they're read (absorbs network jitter).
const PLAYOUT_DELAY_MS = 200;

/** A short-lived, subscribe-only, hidden token for the bot. */
async function botToken({ apiKey, apiSecret, meetingId }) {
  const at = new AccessToken(apiKey, apiSecret, {
    identity: BOT_IDENTITY,
    name: 'Recorder',
    ttl: '10m',
  });
  at.addGrant({
    roomJoin: true,
    room: meetingId,
    canSubscribe: true,
    canPublish: false,
    canPublishData: false,
    hidden: true,
    recorder: true,
  });
  return at.toJwt();
}

function isHuman(participant) {
  return participant.identity !== BOT_IDENTITY;
}

/**
 * @param {object} o
 * @param {object} o.livekit { url, apiKey, apiSecret }
 * @param {string} o.meetingId
 * @param {string} o.filePath
 * @param {(args: object) => object} o.startEncoder (encoder.js)
 * @param {string} o.ffmpegPath
 * @param {(reason: string) => void} o.onEnded the room closed by itself
 * @param {object} [o.rtc] @livekit/rtc-node (injected for tests)
 */
function createRoomRecorder({
  livekit,
  meetingId,
  filePath,
  startEncoder,
  ffmpegPath,
  onEnded,
  rtc = require('@livekit/rtc-node'),
  now = Date.now,
}) {
  const { Room, RoomEvent, AudioStream, TrackKind } = rtc;
  const mixer = new Mixer();
  const readers = new Map(); // track sid -> reader
  let room = null;
  let encoder = null;
  let pump = null;
  let startMs = 0;
  let written = 0;
  let stopped = false;

  function stopReading(sid) {
    const reader = readers.get(sid);
    if (reader) reader.cancel().catch(() => {});
    readers.delete(sid);
    mixer.removeTrack(sid);
  }

  async function readTrack(track, sid) {
    const stream = new AudioStream(track, SAMPLE_RATE, 1);
    const reader = stream.getReader();
    readers.set(sid, reader);
    mixer.addTrack(sid);
    try {
      for (;;) {
        const { value, done } = await reader.read();
        if (done || stopped) break;
        mixer.push(sid, value.data);
      }
    } catch {
      // track ended / cancelled
    } finally {
      if (readers.get(sid) === reader) {
        readers.delete(sid);
        mixer.removeTrack(sid);
      }
    }
  }

  function writeDue() {
    const due = samplesDue(startMs, now(), written);
    if (due <= 0) return;
    const pcm = mixer.read(due);
    encoder.write(Buffer.from(pcm.buffer, pcm.byteOffset, pcm.byteLength));
    written += due;
  }

  return {
    async start() {
      room = new Room();
      room.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
        if (track.kind !== TrackKind.KIND_AUDIO || !isHuman(participant)) return;
        readTrack(track, publication.sid);
      });
      room.on(RoomEvent.TrackUnsubscribed, (_track, publication) => {
        stopReading(publication.sid);
      });
      room.on(RoomEvent.Disconnected, () => {
        if (!stopped) onEnded('room-closed');
      });
      const token = await botToken({ ...livekit, meetingId });
      await room.connect(livekit.url, token, { autoSubscribe: true, dynacast: false });
      encoder = startEncoder({ ffmpegPath, filePath });
      startMs = now() + PLAYOUT_DELAY_MS;
      pump = setInterval(writeDue, PUMP_MS);
    },

    humanCount() {
      if (!room) return 0;
      let n = 0;
      for (const p of room.remoteParticipants.values()) if (isHuman(p)) n++;
      return n;
    },

    /** Flushes the mix, closes the file; resolves { durationSec, sizeBytes }. */
    async stop() {
      if (stopped) return { durationSec: written / SAMPLE_RATE, sizeBytes: 0 };
      stopped = true;
      if (pump) clearInterval(pump);
      if (encoder) writeDue();
      for (const sid of [...readers.keys()]) stopReading(sid);
      if (room) await room.disconnect().catch(() => {});
      const sizeBytes = encoder ? await encoder.end() : 0;
      return { durationSec: written / SAMPLE_RATE, sizeBytes };
    },
  };
}

module.exports = { createRoomRecorder, botToken, isHuman, BOT_IDENTITY };
