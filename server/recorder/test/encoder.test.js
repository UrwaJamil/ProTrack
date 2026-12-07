// End-to-end check of the bundled ffmpeg: one second of mixed PCM becomes
// a small Ogg/Opus file. Skipped if the binary isn't installed.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { startEncoder } = require('../src/encoder');
const { Mixer } = require('../src/mixer');

let ffmpegPath = null;
try {
  ffmpegPath = require('ffmpeg-static');
} catch {
  // not installed
}

test('ffmpeg-static writes an Ogg/Opus file', { skip: !ffmpegPath || !fs.existsSync(ffmpegPath) }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rec-enc-'));
  const file = path.join(dir, 'm1', 'r1.ogg');
  const enc = startEncoder({ ffmpegPath, filePath: file });
  const mixer = new Mixer();
  const tone = (hz) =>
    Int16Array.from({ length: 48000 }, (_, i) => Math.round(8000 * Math.sin((2 * Math.PI * hz * i) / 48000)));
  mixer.push('a', tone(440));
  mixer.push('b', tone(660));
  for (let i = 0; i < 50; i++) {
    const pcm = mixer.read(960);
    enc.write(Buffer.from(pcm.buffer, pcm.byteOffset, pcm.byteLength));
  }
  const size = await enc.end();
  const head = fs.readFileSync(file).subarray(0, 4).toString('latin1');
  assert.equal(head, 'OggS');
  assert.ok(size > 500 && size < 20000, `size ${size}`);
  fs.rmSync(dir, { recursive: true, force: true });
});
