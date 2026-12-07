// A tiny on-disk list of the recordings in progress
// (<RECORDINGS_DIR>/.active.json). If the laptop sleeps, the process is
// killed or crashes, the next start marks those recordings 'failed'
// (error code 'interrupted'), keeping whatever audio was written.
const fs = require('fs');
const path = require('path');

function createJournal(dir) {
  const file = path.join(dir, '.active.json');

  function read() {
    try {
      const list = JSON.parse(fs.readFileSync(file, 'utf8'));
      return Array.isArray(list) ? list : [];
    } catch {
      return [];
    }
  }

  function write(list) {
    fs.mkdirSync(dir, { recursive: true });
    fs.writeFileSync(file, JSON.stringify(list));
  }

  return {
    list: read,
    async add(entry) {
      write([...read().filter((e) => e.recordingId !== entry.recordingId), entry]);
    },
    async remove(recordingId) {
      write(read().filter((e) => e.recordingId !== recordingId));
    },
  };
}

/** Marks every journaled recording 'failed' / 'interrupted', then clears it. */
async function recoverInterrupted({ journal, metadata, recordingsDir, log = () => {} }) {
  for (const e of journal.list()) {
    let sizeBytes = 0;
    try {
      sizeBytes = fs.statSync(path.join(recordingsDir, e.meetingId, e.fileName)).size;
    } catch {
      // no file
    }
    try {
      await metadata.fail({
        meetingId: e.meetingId,
        recordingId: e.recordingId,
        errorCode: 'interrupted',
        sizeBytes,
      });
      log(`marked interrupted: meeting=${e.meetingId} recording=${e.recordingId}`);
    } catch {
      log(`could not mark interrupted: recording=${e.recordingId}`);
    }
    await journal.remove(e.recordingId);
  }
}

module.exports = { createJournal, recoverInterrupted };
