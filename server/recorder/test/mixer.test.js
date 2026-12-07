const test = require('node:test');
const assert = require('node:assert/strict');
const { Mixer, samplesDue, clampToInt16 } = require('../src/mixer');

const i16 = (...v) => Int16Array.from(v);

test('two tracks are summed sample by sample', () => {
  const m = new Mixer();
  m.push('a', i16(100, 200, 300));
  m.push('b', i16(1, 2, 3));
  assert.deepEqual([...m.read(3)], [101, 202, 303]);
});

test('the sum is clamped to the int16 range (clipping protection)', () => {
  const m = new Mixer();
  m.push('a', i16(30000, -30000, 20000));
  m.push('b', i16(10000, -10000, 1000));
  assert.deepEqual([...m.read(3)], [32767, -32768, 21000]);
  assert.deepEqual([...clampToInt16(Int32Array.from([40000, -40000, 5]))], [32767, -32768, 5]);
});

test('missing audio is filled with silence so the timeline stays correct', () => {
  const m = new Mixer();
  assert.deepEqual([...m.read(4)], [0, 0, 0, 0]); // nobody at all
  m.push('a', i16(5, 6));
  m.addTrack('muted');
  assert.deepEqual([...m.read(4)], [5, 6, 0, 0]); // a runs out, muted is silent
  assert.deepEqual([...m.read(2)], [0, 0]);
});

test('reads continue across chunk boundaries', () => {
  const m = new Mixer();
  m.push('a', i16(1, 2));
  m.push('a', i16(3, 4, 5));
  assert.deepEqual([...m.read(3)], [1, 2, 3]);
  assert.deepEqual([...m.read(3)], [4, 5, 0]);
});

test('a removed track (participant left) no longer contributes', () => {
  const m = new Mixer();
  m.push('a', i16(1, 1));
  m.push('b', i16(2, 2));
  m.removeTrack('b');
  assert.equal(m.trackCount, 1);
  assert.deepEqual([...m.read(2)], [1, 1]);
});

test('a track that runs ahead is trimmed to the buffer cap (oldest dropped)', () => {
  const m = new Mixer({ maxBufferedSamples: 3 });
  m.push('a', i16(1, 2));
  m.push('a', i16(3, 4, 5));
  assert.deepEqual([...m.read(4)], [3, 4, 5, 0]);
});

test('samplesDue follows the wall clock', () => {
  assert.equal(samplesDue(0, 1000, 0), 48000);
  assert.equal(samplesDue(0, 20, 0), 960);
  assert.equal(samplesDue(0, 20, 960), 0);
  assert.equal(samplesDue(1000, 500, 0), 0); // not started yet: never negative
});
