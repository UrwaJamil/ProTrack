// Meeting records: meetingRecords/{meetingId}, private to the Admin who
// hosts the meeting. Existing records are authorized by their own
// organizerId (they survive the meeting doc's deletion); create needs the
// meeting (organizer == me, ended or cancelled).
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const ST = () => FieldValue.serverTimestamp();
const hoursFromNow = (h) => Timestamp.fromDate(new Date(Date.now() + h * 3600e3));
const past = hoursFromNow(-48);

function meeting(organizer, overrides = {}) {
  return {
    title: 'Sprint review',
    agenda: '',
    projectId: 'p1',
    organizerId: organizer,
    startAt: hoursFromNow(-3),
    endAt: hoursFromNow(-2),
    participantIds: [organizer, 'p1', 'admin2'],
    rsvp: {},
    status: 'scheduled',
    scheduleVersion: 0,
    createdAt: past,
    updatedAt: past,
    ...overrides,
  };
}

/** A record as `MeetingRecordRepository.save` writes it (first save). */
function newRecord(meetingId, organizer, overrides = {}) {
  return {
    meetingId,
    organizerId: organizer,
    transcript: 'Host: Welcome everyone…',
    notes: 'Ship Friday.',
    createdAt: ST(),
    updatedAt: ST(),
    ...overrides,
  };
}

describe('meeting records rules', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // host (Admin) organizes mPast (ended) and mSoon (upcoming); admin2
  // (Admin, a participant of mPast) organizes mOther; fake is a Member
  // listed as organizer of mFake (shouldn't happen, but the role still
  // decides). rec1 = host's record for mPast.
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
      await db.doc('meetings/mPast').set(meeting('host'));
      await db.doc('meetings/mPast2').set(meeting('host'));
      await db.doc('meetings/mSoon').set(
        meeting('host', { startAt: hoursFromNow(24), endAt: hoursFromNow(25) }),
      );
      await db.doc('meetings/mCancelled').set(
        meeting('host', {
          startAt: hoursFromNow(24),
          endAt: hoursFromNow(25),
          status: 'cancelled',
        }),
      );
      await db.doc('meetings/mOther').set(meeting('admin2'));
      await db.doc('meetings/mFake').set(meeting('fake'));
      await db.doc('meetingRecords/mPast').set({
        meetingId: 'mPast',
        organizerId: 'host',
        transcript: 'Old transcript',
        notes: '',
        createdAt: past,
        updatedAt: past,
      });
    });
  });

  const as = (uid) => env.authenticatedContext(uid).firestore();

  it('the host Admin creates, reads, updates and deletes a record', async () => {
    const db = as('host');
    await assertSucceeds(db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'host')));
    await assertSucceeds(db.doc('meetingRecords/mPast2').get());
    await assertSucceeds(
      db.doc('meetingRecords/mPast2').update({ transcript: 'Edited', updatedAt: ST() }),
    );
    await assertSucceeds(db.doc('meetingRecords/mPast2').delete());
    // A missing record of my meeting can be fetched (the empty screen).
    await assertSucceeds(db.doc('meetingRecords/mCancelled').get());
  });

  it('another Admin (even a participant) cannot read or write it', async () => {
    const db = as('admin2');
    await assertFails(db.doc('meetingRecords/mPast').get());
    await assertFails(
      db.doc('meetingRecords/mPast').update({ transcript: 'x', updatedAt: ST() }),
    );
    await assertFails(db.doc('meetingRecords/mPast').delete());
    await assertFails(db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'admin2')));
    await assertFails(db.doc('meetingRecords/mPast2').get());
  });

  it('a participant Member cannot read or write it', async () => {
    const db = as('p1');
    await assertFails(db.doc('meetingRecords/mPast').get());
    await assertFails(db.doc('meetingRecords/mPast').delete());
    await assertFails(db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'p1')));
  });

  it('an Admin who is not the organizer cannot create one', async () => {
    await assertFails(
      as('host').doc('meetingRecords/mOther').set(newRecord('mOther', 'host')),
    );
  });

  it('a Member-role user listed as organizer is rejected', async () => {
    const db = as('fake');
    await assertFails(db.doc('meetingRecords/mFake').set(newRecord('mFake', 'fake')));
    await assertFails(db.doc('meetingRecords/mFake').get());
  });

  it('size limits: transcript 50,000 ok, 50,001 / notes 2,001 rejected', async () => {
    const db = as('host');
    await assertSucceeds(
      db.doc('meetingRecords/mPast2').set(
        newRecord('mPast2', 'host', { transcript: 'x'.repeat(50000) }),
      ),
    );
    await assertFails(
      db.doc('meetingRecords/mPast').update({
        transcript: 'x'.repeat(50001),
        updatedAt: ST(),
      }),
    );
    await assertFails(
      db.doc('meetingRecords/mPast').update({
        notes: 'n'.repeat(2001),
        updatedAt: ST(),
      }),
    );
  });

  it('unknown fields and wrong ids / owners / times are rejected', async () => {
    const db = as('host');
    await assertFails(
      db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'host', { audioUrl: 'x' })),
    );
    await assertFails(
      db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'admin2')),
    );
    await assertFails(
      db.doc('meetingRecords/mPast2').set(newRecord('mPast', 'host')),
    );
    await assertFails(
      db.doc('meetingRecords/mPast2').set(newRecord('mPast2', 'host', { updatedAt: past })),
    );
    await assertFails(
      db.doc('meetingRecords/mPast').update({ createdAt: ST(), updatedAt: ST() }),
    );
    await assertFails(
      db.doc('meetingRecords/mPast').update({ organizerId: 'admin2', updatedAt: ST() }),
    );
  });

  it('only after the meeting ended, or if it was cancelled', async () => {
    const db = as('host');
    await assertFails(db.doc('meetingRecords/mSoon').set(newRecord('mSoon', 'host')));
    await assertSucceeds(
      db.doc('meetingRecords/mCancelled').set(newRecord('mCancelled', 'host')),
    );
  });

  it('after the meeting doc is deleted: the host still reads and deletes', async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc('meetings/mPast').delete();
    });
    await assertSucceeds(as('host').doc('meetingRecords/mPast').get());
    await assertSucceeds(
      as('host').doc('meetingRecords/mPast').update({ notes: 'Kept', updatedAt: ST() }),
    );
    // Another Admin and a Member still can't.
    await assertFails(as('admin2').doc('meetingRecords/mPast').get());
    await assertFails(as('p1').doc('meetingRecords/mPast').get());
    await assertFails(as('admin2').doc('meetingRecords/mPast').delete());
    await assertFails(as('p1').doc('meetingRecords/mPast').delete());
    await assertSucceeds(as('host').doc('meetingRecords/mPast').delete());
  });

  it('listing: only my own records', async () => {
    await assertSucceeds(
      as('host').collection('meetingRecords').where('organizerId', '==', 'host').get(),
    );
    await assertFails(
      as('admin2').collection('meetingRecords').where('organizerId', '==', 'host').get(),
    );
    await assertFails(as('host').collection('meetingRecords').get());
    await assertFails(
      as('p1').collection('meetingRecords').where('organizerId', '==', 'p1').get(),
    );
  });
});
