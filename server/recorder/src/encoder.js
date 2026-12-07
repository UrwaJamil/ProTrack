// Encodes raw mono 48 kHz s16le PCM into Opus in an Ogg container (about
// 32 kbps, voice mode: CPU-light, ~14 MB per hour) with the bundled free
// ffmpeg binary (ffmpeg-static). Writes only to the given local file.
const { spawn: nodeSpawn } = require('child_process');
const fs = require('fs');
const path = require('path');

function ffmpegArgs(filePath) {
  return [
    '-hide_banner',
    '-loglevel', 'error',
    '-y',
    '-f', 's16le',
    '-ar', '48000',
    '-ac', '1',
    '-i', 'pipe:0',
    '-c:a', 'libopus',
    '-b:a', '32k',
    '-vbr', 'on',
    '-application', 'voip',
    '-f', 'ogg',
    filePath,
  ];
}

/**
 * @returns {{ write(buf: Buffer): void, end(): Promise<number> }} end()
 *   closes the input and resolves with the file size once ffmpeg exits.
 */
function startEncoder({ ffmpegPath, filePath, spawn = nodeSpawn }) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  const proc = spawn(ffmpegPath, ffmpegArgs(filePath), {
    stdio: ['pipe', 'ignore', 'ignore'],
    windowsHide: true,
  });
  let failed = null;
  const exited = new Promise((resolve) => {
    proc.on('error', (e) => {
      failed = e;
      resolve(-1);
    });
    proc.on('close', (code) => resolve(code));
  });
  proc.stdin.on('error', () => {}); // ffmpeg gone: reported by end()

  return {
    write(buf) {
      if (!failed && !proc.stdin.destroyed) proc.stdin.write(buf);
    },
    async end() {
      if (!proc.stdin.destroyed) proc.stdin.end();
      const code = await exited;
      if (failed || code !== 0) {
        const err = new Error('encoder failed');
        err.code = 'encoder-failed';
        throw err;
      }
      return fs.statSync(filePath).size;
    },
  };
}

module.exports = { startEncoder, ffmpegArgs };
