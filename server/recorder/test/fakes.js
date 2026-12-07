// Test doubles: an in-memory Firestore-ish db and a fake room recorder.

function fakeDb() {
  const docs = new Map();
  const calls = [];
  return {
    docs,
    calls,
    doc(p) {
      return {
        async set(data) {
          calls.push(['set', p, data]);
          docs.set(p, { ...data });
        },
        async update(data) {
          calls.push(['update', p, data]);
          if (!docs.has(p)) throw Object.assign(new Error('not found'), { code: 'not-found' });
          docs.set(p, { ...docs.get(p), ...data });
        },
        async get() {
          return { exists: docs.has(p), data: () => docs.get(p) };
        },
        async delete() {
          calls.push(['delete', p]);
          docs.delete(p);
        },
      };
    },
  };
}

function fakeRecorderFactory({ failStart = false, durationSec = 61, sizeBytes = 2048 } = {}) {
  const made = [];
  const factory = (args) => {
    const rec = {
      args,
      humans: 1,
      started: false,
      stopped: 0,
      async start() {
        if (failStart) throw Object.assign(new Error('x'), { code: 'join-failed' });
        rec.started = true;
      },
      humanCount: () => rec.humans,
      async stop() {
        rec.stopped++;
        return { durationSec, sizeBytes };
      },
    };
    made.push(rec);
    return rec;
  };
  factory.made = made;
  return factory;
}

module.exports = { fakeDb, fakeRecorderFactory };
