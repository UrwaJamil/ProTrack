// Phase 13: meetings/{mid} and the meeting_scheduled / meeting_updated /
// meeting_cancelled notifications.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, projectDoc, FieldValue, Timestamp } = require('./helpers');

// p1 (active): lead + lead2 lead it; m1, m2, m3 are Members.
// p2: the same people, archived. p3: other leads it, m1 is a Member.
const P1 = {
  lead: 'leader',
  lead2: 'leader',
  m1: 'member',
  m2: 'member',
  m3: 'member',
};
const at = (d, h, min = 0) =>
  Timestamp.fromDate(new Date(2026, 10, d, h, min));

/** A meeting as `MeetingRepository.schedule` writes it. */
function newMeeting(organizer, overrides = {}) {
  return {
    title: 'Sprint review',
    agenda: '',
    projectId: 'p1',
    organizerId: organizer,
    startAt: at(20, 15),
    endAt: at(20, 16),
    participantIds: [organizer, 'm1'],
    rsvp: {},
    status: 'scheduled',
    scheduleVersion: 0,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    ...overrides,
  };
}

/** A stored meeting (resolved timestamps), for seeding. */
function storedMeeting(overrides = {}) {
  return {
    ...newMeeting('lead'),
    participantIds: ['lead', 'm1', 'm3'],
    createdAt: at(1, 9),
    updatedAt: at(1, 9),
    ...overrides,
  };
}

function notice(type, recipient, meetingId, overrides = {}) {
  return {
    userId: recipient,
    senderId: 'lead',
    type,
    projectId: 'p1',
    meetingId,
    message: 'Lead scheduled Sprint review',
    detail: 'Fri, 20 Nov · 3:00 – 4:00 PM',
    read: false,
    createdAt: FieldValue.serverTimestamp(),
    ...overrides,
  };
}

describe('meeting rules (Phase 13)', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.doc('projects/p1').set(projectDoc(P1, { createdBy: 'lead' }));
      await db
        .doc('projects/p2')
        .set(projectDoc(P1, { createdBy: 'lead', status: 'archived' }));
      await db
        .doc('projects/p3')
        .set(projectDoc({ other: 'leader', m1: 'member' }, {
          createdBy: 'other',
        }));
      await db.doc('meetings/mt1').set(storedMeeting());
      await db
        .doc('meetings/cx')
        .set(storedMeeting({ status: 'cancelled' }));
      // Invited, then removed from the project.
      await db.doc('meetings/stale').set(
        storedMeeting({ participantIds: ['lead', 'm1', 'gone'] }),
      );
    });
  });

  const as = (uid) => env.authenticatedContext(uid).firestore();
  const now = () => FieldValue.serverTimestamp();
  const meeting = (uid, id = 'mt1') => as(uid).doc(`meetings/${id}`);
  const meetings = (uid) => as(uid).collection('meetings');

  // ------------------------------------------------------------ create
  describe('create', () => {
    it('a project leader schedules a valid meeting', async () => {
      await assertSucceeds(meetings('lead').add(newMeeting('lead')));
      await assertSucceeds(
        meetings('lead2').add(
          newMeeting('lead2', {
            agenda: 'Demo and next steps',
            link: 'https://meet.example.com/abc',
            location: 'Room 2B',
            participantIds: ['lead2', 'm1', 'm2', 'lead'],
          }),
        ),
      );
    });

    it('a non-leader cannot create', async () => {
      await assertFails(meetings('m1').add(newMeeting('m1')));
      // A leader of another project, not in p1.
      await assertFails(meetings('other').add(newMeeting('other')));
    });

    it('not in an archived project', async () => {
      await assertFails(
        meetings('lead').add(newMeeting('lead', { projectId: 'p2' })),
      );
    });

    it('the organizer must be the writer, and invited', async () => {
      await assertFails(meetings('lead').add(newMeeting('lead2')));
      await assertFails(
        meetings('lead').add(newMeeting('lead', { participantIds: ['m1'] })),
      );
    });

    it('a participant outside the project is rejected', async () => {
      await assertFails(
        meetings('lead').add(
          newMeeting('lead', { participantIds: ['lead', 'm1', 'outsider'] }),
        ),
      );
      await assertFails(
        meetings('lead').add(
          newMeeting('lead', { participantIds: ['lead', 'm1', 'm1'] }),
        ),
      );
    });

    it('end before (or at) start is rejected', async () => {
      await assertFails(
        meetings('lead').add(newMeeting('lead', { endAt: at(20, 14) })),
      );
      await assertFails(
        meetings('lead').add(newMeeting('lead', { endAt: at(20, 15) })),
      );
    });

    it('a bad link is rejected', async () => {
      for (const link of [
        'meet.example.com',
        'ftp://example.com',
        'javascript:alert(1)',
        'https://',
        'https://has space.com',
        `https://${'x'.repeat(300)}`,
      ]) {
        await assertFails(meetings('lead').add(newMeeting('lead', { link })));
      }
    });

    it('rejects bad fields', async () => {
      const bad = [
        { title: '' },
        { title: 'x'.repeat(101) },
        { agenda: 'x'.repeat(1001) },
        { location: 'x'.repeat(101) },
        { status: 'cancelled' },
        { status: 'past' },
        { scheduleVersion: 1 },
        { rsvp: { m1: 'yes' } },
        { createdAt: at(1, 9) },
        { secret: true },
      ];
      for (const overrides of bad) {
        await assertFails(meetings('lead').add(newMeeting('lead', overrides)));
      }
    });
  });

  // -------------------------------------------------------------- read
  describe('read', () => {
    it('organizer and participants read it', async () => {
      await assertSucceeds(meeting('lead').get());
      await assertSucceeds(meeting('m1').get());
    });

    it('a non-participant cannot, even a project leader', async () => {
      await assertFails(meeting('m2').get());
      await assertFails(meeting('lead2').get());
      await assertFails(meeting('outsider').get());
    });

    it('list queries must ask for your own meetings', async () => {
      await assertSucceeds(
        meetings('m1').where('participantIds', 'array-contains', 'm1').get(),
      );
      await assertFails(
        meetings('m2').where('participantIds', 'array-contains', 'm1').get(),
      );
      await assertFails(meetings('m1').get());
    });
  });

  // -------------------------------------------------------------- RSVP
  describe('participant RSVP', () => {
    it('a participant changes only their own rsvp', async () => {
      await assertSucceeds(
        meeting('m1').update({ 'rsvp.m1': 'yes', updatedAt: now() }),
      );
      await assertSucceeds(
        meeting('m1').update({ 'rsvp.m1': 'no', updatedAt: now() }),
      );
    });

    it('only "yes" or "no"', async () => {
      await assertFails(
        meeting('m1').update({ 'rsvp.m1': 'maybe', updatedAt: now() }),
      );
    });

    it("cannot set someone else's rsvp", async () => {
      await assertFails(
        meeting('m1').update({ 'rsvp.m3': 'no', updatedAt: now() }),
      );
      await assertFails(
        meeting('m1').update({
          'rsvp.m1': 'yes',
          'rsvp.m3': 'yes',
          updatedAt: now(),
        }),
      );
    });

    it('cannot edit the title, times or scheduleVersion', async () => {
      for (const change of [
        { title: 'Mine now' },
        { startAt: at(20, 14) },
        { scheduleVersion: 1 },
        { status: 'cancelled' },
        { participantIds: ['lead', 'm1', 'm2'] },
      ]) {
        await assertFails(
          meeting('m1').update({
            'rsvp.m1': 'yes',
            ...change,
            updatedAt: now(),
          }),
        );
      }
    });

    it('needs a server updatedAt', async () => {
      await assertFails(meeting('m1').update({ 'rsvp.m1': 'yes' }));
    });

    it('a non-participant cannot reply', async () => {
      await assertFails(
        meeting('m2').update({ 'rsvp.m2': 'yes', updatedAt: now() }),
      );
    });

    it('not after cancelling, nor once removed from the project', async () => {
      await assertFails(
        meeting('m1', 'cx').update({ 'rsvp.m1': 'yes', updatedAt: now() }),
      );
      await assertFails(
        meeting('gone', 'stale').update({
          'rsvp.gone': 'yes',
          updatedAt: now(),
        }),
      );
    });
  });

  // --------------------------------------------------------- organizer
  describe('organizer edits and cancels', () => {
    it('edits details without touching scheduleVersion', async () => {
      await assertSucceeds(
        meeting('lead').update({
          title: 'Sprint review + demo',
          agenda: 'Demo first',
          location: 'Room 2B',
          link: 'http://meet.example.com/x',
          participantIds: ['lead', 'm1', 'm2'],
          updatedAt: now(),
        }),
      );
    });

    it('reschedules only with scheduleVersion + 1', async () => {
      await assertFails(
        meeting('lead').update({ startAt: at(21, 15), endAt: at(21, 16),
          updatedAt: now() }),
      );
      await assertFails(
        meeting('lead').update({ startAt: at(21, 15), endAt: at(21, 16),
          scheduleVersion: 2, updatedAt: now() }),
      );
      await assertSucceeds(
        meeting('lead').update({ startAt: at(21, 15), endAt: at(21, 16),
          scheduleVersion: 1, updatedAt: now() }),
      );
    });

    it('cannot raise scheduleVersion without a time change', async () => {
      await assertFails(
        meeting('lead').update({ scheduleVersion: 1, updatedAt: now() }),
      );
    });

    it('cannot move it to another project or organizer', async () => {
      await assertFails(
        meeting('lead').update({ projectId: 'p3', updatedAt: now() }),
      );
      await assertFails(
        meeting('lead').update({ organizerId: 'lead2', updatedAt: now() }),
      );
    });

    it("cannot set participants' replies, only drop removed ones",
      async () => {
        await env.withSecurityRulesDisabled((ctx) =>
          ctx.firestore().doc('meetings/mt1').update({ rsvp: { m3: 'no' } }));
        await assertFails(
          meeting('lead').update({ 'rsvp.m1': 'yes', updatedAt: now() }),
        );
        // Removing m3 must drop m3's reply too.
        await assertFails(
          meeting('lead').update({
            participantIds: ['lead', 'm1'],
            updatedAt: now(),
          }),
        );
        await assertSucceeds(
          meeting('lead').update({
            participantIds: ['lead', 'm1'],
            rsvp: {},
            updatedAt: now(),
          }),
        );
      });

    it('end before start is rejected on edit too', async () => {
      await assertFails(
        meeting('lead').update({ endAt: at(20, 14), scheduleVersion: 1,
          updatedAt: now() }),
      );
    });

    it('cancels; a cancelled meeting is read-only', async () => {
      await assertSucceeds(
        meeting('lead').update({ status: 'cancelled', updatedAt: now() }),
      );
      await assertFails(
        meeting('lead').update({ status: 'scheduled', updatedAt: now() }),
      );
      await assertFails(
        meeting('lead').update({ title: 'Back on', updatedAt: now() }),
      );
    });

    it('nobody else edits or cancels', async () => {
      await assertFails(
        meeting('m1').update({ status: 'cancelled', updatedAt: now() }),
      );
      await assertFails(
        meeting('lead2').update({ title: 'Mine', updatedAt: now() }),
      );
    });

    it('only the organizer deletes', async () => {
      await assertFails(meeting('m1').delete());
      await assertFails(meeting('lead2').delete());
      await assertSucceeds(meeting('lead').delete());
    });
  });

  // ----------------------------------------------------- notifications
  describe('meeting notifications', () => {
    const noticeRef = (db, id) => db.doc(`notifications/${id}`);

    it('scheduled: only in the create batch, to invited non-organizers',
      async () => {
        const db = as('lead');
        const ref = db.collection('meetings').doc('new1');
        const ok = db.batch()
          .set(ref, newMeeting('lead', { participantIds: ['lead', 'm1'] }))
          .set(
            noticeRef(db, 'meeting_scheduled_new1_m1'),
            notice('meeting_scheduled', 'm1', 'new1'),
          );
        await assertSucceeds(ok.commit());

        // Not for a meeting that already exists (no create in the batch).
        await assertFails(
          noticeRef(db, 'meeting_scheduled_mt1_m3').set(
            notice('meeting_scheduled', 'm3', 'mt1'),
          ),
        );
      });

    it('scheduled: never to a non-participant, the organizer, or a '
      + 'wrong id', async () => {
      for (const [id, data] of [
        ['meeting_scheduled_new2_m2', notice('meeting_scheduled', 'm2', 'new2')],
        ['meeting_scheduled_new2_lead',
          notice('meeting_scheduled', 'lead', 'new2')],
        ['meeting_scheduled_new2', notice('meeting_scheduled', 'm1', 'new2')],
        ['meeting_scheduled_new2_m1',
          notice('meeting_scheduled', 'm1', 'new2', { taskId: 't1' })],
      ]) {
        const db = as('lead');
        const batch = db.batch()
          .set(db.doc('meetings/new2'),
            newMeeting('lead', { participantIds: ['lead', 'm1'] }))
          .set(noticeRef(db, id), data);
        await assertFails(batch.commit());
      }
    });

    it('rescheduled: once per scheduleVersion, in the bumping write',
      async () => {
        const db = as('lead');
        const reschedule = (version, start, noticeVersion = version) =>
          db.batch()
            .update(db.doc('meetings/mt1'), {
              startAt: at(start, 15),
              endAt: at(start, 16),
              scheduleVersion: version,
              updatedAt: now(),
            })
            .set(
              noticeRef(db, `meeting_updated_mt1_${noticeVersion}_m1`),
              notice('meeting_updated', 'm1', 'mt1'),
            )
            .commit();

        await assertSucceeds(reschedule(1, 21));
        // The same notice id again (stale version) is refused.
        await assertFails(reschedule(2, 22, 1));
        // The next reschedule gets its own id.
        await assertSucceeds(reschedule(2, 22));
      });

    it('rescheduled: not without a reschedule', async () => {
      const db = as('lead');
      await assertFails(
        noticeRef(db, 'meeting_updated_mt1_0_m1').set(
          notice('meeting_updated', 'm1', 'mt1'),
        ),
      );
      const titleOnly = db.batch()
        .update(db.doc('meetings/mt1'), { title: 'New', updatedAt: now() })
        .set(
          noticeRef(db, 'meeting_updated_mt1_1_m1'),
          notice('meeting_updated', 'm1', 'mt1'),
        );
      await assertFails(titleOnly.commit());
    });

    it('cancelled: only in the cancelling write', async () => {
      const db = as('lead');
      await assertFails(
        noticeRef(db, 'meeting_cancelled_mt1_m1').set(
          notice('meeting_cancelled', 'm1', 'mt1'),
        ),
      );
      const cancel = db.batch()
        .update(db.doc('meetings/mt1'), {
          status: 'cancelled',
          updatedAt: now(),
        })
        .set(
          noticeRef(db, 'meeting_cancelled_mt1_m1'),
          notice('meeting_cancelled', 'm1', 'mt1'),
        )
        .set(
          noticeRef(db, 'meeting_cancelled_mt1_m3'),
          notice('meeting_cancelled', 'm3', 'mt1'),
        );
      await assertSucceeds(cancel.commit());
    });

    it('a participant cannot send meeting notices', async () => {
      const db = as('m1');
      const batch = db.batch()
        .update(db.doc('meetings/mt1'), { 'rsvp.m1': 'yes', updatedAt: now() })
        .set(
          noticeRef(db, 'meeting_cancelled_mt1_m3'),
          notice('meeting_cancelled', 'm3', 'mt1', { senderId: 'm1' }),
        );
      await assertFails(batch.commit());
    });

    it('recipient only: read, mark read, delete', async () => {
      const db = as('lead');
      await db.batch()
        .update(db.doc('meetings/mt1'), {
          status: 'cancelled',
          updatedAt: now(),
        })
        .set(
          noticeRef(db, 'meeting_cancelled_mt1_m1'),
          notice('meeting_cancelled', 'm1', 'mt1'),
        )
        .commit();
      const id = 'notifications/meeting_cancelled_mt1_m1';
      await assertSucceeds(as('m1').doc(id).get());
      await assertFails(as('m3').doc(id).get());
      await assertFails(as('lead').doc(id).get());
      await assertFails(as('m1').doc(id).update({ message: 'x' }));
      await assertSucceeds(as('m1').doc(id).update({ read: true }));
      await assertFails(as('m3').doc(id).delete());
      await assertSucceeds(as('m1').doc(id).delete());
    });
  });

  // ------------------------------------------- large participant lists
  // Each notice's rules read the project and the meeting (before/after);
  // Firestore caps rule document-access calls per request, so the whole
  // batch (meeting + one notice per participant) must stay under it. 50
  // is the participantIds cap in the rules and the form.
  describe('large participant lists (one batch per change)', () => {
    const big = (n) => Array.from({ length: n }, (_, i) => `b${i + 1}`);
    const noticeRef = (db, nid) => db.doc(`notifications/${nid}`);

    beforeEach(async () => {
      const members = { lead: 'leader' };
      for (const uid of big(49)) members[uid] = 'member';
      await env.withSecurityRulesDisabled((ctx) =>
        ctx.firestore().doc('projects/p9').set(
          projectDoc(members, { createdBy: 'lead' }),
        ));
    });

    // n = total participants, organizer included.
    for (const n of [15, 30, 50]) {
      it(`${n} participants: schedule, reschedule, cancel`, async () => {
        const db = as('lead');
        const invited = big(n - 1);
        const id = `big${n}`;
        const ref = db.doc(`meetings/${id}`);
        const bigNotice = (type, uid) =>
          notice(type, uid, id, { projectId: 'p9' });

        const schedule = db.batch().set(
          ref,
          newMeeting('lead', {
            projectId: 'p9',
            participantIds: ['lead', ...invited],
          }),
        );
        for (const uid of invited) {
          schedule.set(
            noticeRef(db, `meeting_scheduled_${id}_${uid}`),
            bigNotice('meeting_scheduled', uid),
          );
        }
        await assertSucceeds(schedule.commit());

        const reschedule = db.batch().update(ref, {
          startAt: at(21, 15),
          endAt: at(21, 16),
          scheduleVersion: 1,
          updatedAt: now(),
        });
        for (const uid of invited) {
          reschedule.set(
            noticeRef(db, `meeting_updated_${id}_1_${uid}`),
            bigNotice('meeting_updated', uid),
          );
        }
        await assertSucceeds(reschedule.commit());

        const cancel = db.batch().update(ref, {
          status: 'cancelled',
          updatedAt: now(),
        });
        for (const uid of invited) {
          cancel.set(
            noticeRef(db, `meeting_cancelled_${id}_${uid}`),
            bigNotice('meeting_cancelled', uid),
          );
        }
        await assertSucceeds(cancel.commit());
      });
    }

    it('51 participants are refused (the cap)', async () => {
      const members = { lead: 'leader' };
      for (const uid of big(50)) members[uid] = 'member';
      await env.withSecurityRulesDisabled((ctx) =>
        ctx.firestore().doc('projects/p9').set(
          projectDoc(members, { createdBy: 'lead' }),
        ));
      await assertFails(
        meetings('lead').add(
          newMeeting('lead', {
            projectId: 'p9',
            participantIds: ['lead', ...big(50)],
          }),
        ),
      );
    });
  });

  // ------------------------- fixed 60-minute meetings (the app sets endAt)
  describe('fixed 60-minute meetings', () => {
    const plus60 = (d, h) => ({ startAt: at(d, h), endAt: at(d, h + 1) });

    it('a meeting with endAt = startAt + 60 min is accepted', async () => {
      await assertSucceeds(
        meetings('lead').add(newMeeting('lead', plus60(25, 9))),
      );
    });

    it('moving the start moves endAt (scheduleVersion + 1)', async () => {
      await assertSucceeds(
        meeting('lead').update({
          ...plus60(22, 11),
          scheduleVersion: 1,
          updatedAt: now(),
        }),
      );
    });

    it('an organizer edit keeps a hidden agenda and location', async () => {
      await env.withSecurityRulesDisabled((ctx) =>
        ctx.firestore().doc('meetings/mt1').update({
          agenda: 'Old agenda',
          location: 'Room 2B',
        }));
      // What the app sends: the editable fields, with agenda and location
      // passed back unchanged.
      await assertSucceeds(
        meeting('lead').update({
          title: 'Renamed',
          ...plus60(22, 11),
          agenda: 'Old agenda',
          location: 'Room 2B',
          participantIds: ['lead', 'm1', 'm3'],
          rsvp: {},
          scheduleVersion: 1,
          updatedAt: now(),
        }),
      );
      // A title-only edit leaves them alone too.
      await assertSucceeds(
        meeting('lead').update({ title: 'Again', updatedAt: now() }),
      );
      await env.withSecurityRulesDisabled(async (ctx) => {
        const d = (await ctx.firestore().doc('meetings/mt1').get()).data();
        if (d.agenda !== 'Old agenda' || d.location !== 'Room 2B') {
          throw new Error('agenda / location were lost');
        }
      });
    });
  });

  // ------------- participants are mandatory (organizer + at least one)
  describe('participants are mandatory', () => {
    // An older meeting with only the organizer, from before the minimum.
    const seedSolo = () =>
      env.withSecurityRulesDisabled((ctx) =>
        ctx.firestore().doc('meetings/solo').set(
          storedMeeting({ participantIds: ['lead'] }),
        ));

    it('create with only the organizer is rejected', async () => {
      await assertFails(
        meetings('lead').add(newMeeting('lead', { participantIds: ['lead'] })),
      );
    });

    it('create with the organizer plus one is accepted', async () => {
      await assertSucceeds(
        meetings('lead').add(
          newMeeting('lead', { participantIds: ['lead', 'm2'] }),
        ),
      );
    });

    it('an edit cannot drop everyone but the organizer', async () => {
      await assertFails(
        meeting('lead').update({ participantIds: ['lead'], updatedAt: now() }),
      );
    });

    it('an older organizer-only meeting stays editable', async () => {
      await seedSolo();
      // Unchanged participantIds: title, reschedule and cancel all work.
      await assertSucceeds(
        meeting('lead', 'solo').update({ title: 'Renamed', updatedAt: now() }),
      );
      await assertSucceeds(
        meeting('lead', 'solo').update({
          participantIds: ['lead'],
          startAt: at(22, 11),
          endAt: at(22, 12),
          scheduleVersion: 1,
          updatedAt: now(),
        }),
      );
      // Changing the list must leave someone besides the organizer.
      await assertSucceeds(
        meeting('lead', 'solo').update({
          participantIds: ['lead', 'm1'],
          updatedAt: now(),
        }),
      );
      await assertSucceeds(
        meeting('lead', 'solo').update({
          status: 'cancelled',
          updatedAt: now(),
        }),
      );
    });

    it('the organizer is never sent an updated or cancelled notice',
      async () => {
        const db = as('lead');
        const toLead = (type, nid) =>
          db.batch()
            .update(db.doc('meetings/mt1'), type === 'meeting_updated'
              ? { startAt: at(21, 15), endAt: at(21, 16), scheduleVersion: 1,
                updatedAt: now() }
              : { status: 'cancelled', updatedAt: now() })
            .set(db.doc(`notifications/${nid}`), notice(type, 'lead', 'mt1'))
            .commit();
        await assertFails(
          toLead('meeting_updated', 'meeting_updated_mt1_1_lead'),
        );
        await assertFails(
          toLead('meeting_cancelled', 'meeting_cancelled_mt1_lead'),
        );
      });
  });
});
