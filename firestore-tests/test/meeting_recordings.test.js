// Audio recordings' metadata: meetingRecords/{mid}/recordings/{rid}.
// Written only by the recorder service (firebase-admin, which bypasses the
// rules); the host Admin reads it by the doc's own organizerId, even after
// the meeting doc is deleted. Every client write is refused.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, Timestamp } = require('./helpers');

const hoursFromNow = (h) => Timestamp.fromDate(new Date(Date.now() + h * 3600e3));
const past = hoursFromNow(-48);

function recording(organizer, overrides = {}) {
  return {
    organizerId: organizer,
    meetingId: 'mPast',
    status: 'ready',
    startedAt: hoursFromNow(-3),
    endedAt: hoursFromNow(-2),
    durationSec: 3600,
    sizeBytes: 14000000,
    fileName: 'r1.ogg',
    format: 'ogg-opus',
    ...overrides,
  };
}

describe('meeting recordings rules', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // host (Admin) organizes mPast and owns r1; admin2 is another Admin;
  // p1 is a participant Member; fake is a Member who "owns" rFake (a
  // doc claiming organizerId fake: the role still decides).
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const users = { host: 'leader', admin2: 'leader', p1: 'member', fake: 'member' };
      for (const [uid, role] of Object.entries(users)) {
        await db.doc(`users/${uid}`).set({
          name: uid,
          email: `${uid}@example.com`,
          emailLower: `${uid}@example.com`,
          defaultRole: role,
          skillTags: [],
          createdAt: past,
        });
      }
      await db.doc('meetings/mPast').set({
        title: 'Sprint review',
        projectId: 'p1',
        organizerId: 'host',
        startAt: hoursFromNow(-3),
        endAt: hoursFromNow(-2),
        participantIds: ['host', 'p1', 'admin2'],
        rsvp: {},
        status: 'scheduled',
        scheduleVersion: 0,
        inApp: true,
        createdAt: past,
        updatedAt: past,
      });
      await db.doc('meetingRecords/mPast/recordings/r1').set(recording('host'));
      await db
        .doc('meetingRecords/mPast/recordings/rFake')
        .set(recording('fake'));
      // A recording whose meeting doc no longer exists.
      await db
        .doc('meetingRecords/mGone/recordings/r2')
        .set(recording('host', { meetingId: 'mGone' }));
    });
  });

  const db = (uid) => env.authenticatedContext(uid).firestore();
  const r1 = (uid) => db(uid).doc('meetingRecords/mPast/recordings/r1');

  it('lets the host Admin read their own recording', async () => {
    await assertSucceeds(r1('host').get());
  });

  it('keeps it readable after the meeting doc is deleted', async () => {
    await assertSucceeds(db('host').doc('meetingRecords/mGone/recordings/r2').get());
  });

  it('lets the host list their own recordings (organizerId filter)', async () => {
    await assertSucceeds(
      db('host')
        .collection('meetingRecords/mPast/recordings')
        .where('organizerId', '==', 'host')
        .get(),
    );
  });

  it('refuses an unfiltered list (it would include others)', async () => {
    await assertFails(db('host').collection('meetingRecords/mPast/recordings').get());
  });

  it('refuses another Admin', async () => {
    await assertFails(r1('admin2').get());
    await assertFails(
      db('admin2')
        .collection('meetingRecords/mPast/recordings')
        .where('organizerId', '==', 'host')
        .get(),
    );
  });

  it('refuses a participant Member', async () => {
    await assertFails(r1('p1').get());
  });

  it('refuses a Member even when the doc claims they organize it', async () => {
    await assertFails(db('fake').doc('meetingRecords/mPast/recordings/rFake').get());
    await assertFails(
      db('fake')
        .collection('meetingRecords/mPast/recordings')
        .where('organizerId', '==', 'fake')
        .get(),
    );
  });

  it('refuses signed-out reads', async () => {
    await assertFails(
      env.unauthenticatedContext().firestore().doc('meetingRecords/mPast/recordings/r1').get(),
    );
  });

  it('refuses every client write, even by the host', async () => {
    const col = (uid) => db(uid).collection('meetingRecords/mPast/recordings');
    await assertFails(col('host').doc('new').set(recording('host')));
    await assertFails(col('host').add(recording('host')));
    await assertFails(r1('host').update({ status: 'failed' }));
    await assertFails(r1('host').set(recording('host', { durationSec: 1 })));
    await assertFails(r1('host').delete());
    await assertFails(col('admin2').doc('x').set(recording('admin2')));
    await assertFails(col('p1').doc('x').set(recording('p1')));
    await assertFails(r1('p1').delete());
  });
});
