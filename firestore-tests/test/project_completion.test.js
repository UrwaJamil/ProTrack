// "Mark as completed" / "Reopen project" (projects/{pid}.status
// 'completed' + completedAt). Only a leader of the project changes them;
// active -> completed sets completedAt = now and nothing else; completed
// -> active removes it and nothing else; there's no completed <-> archived
// step; a completed project is read-only (its tasks too) until reopened.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  createEnv,
  day,
  projectDoc,
  storedTask,
  newTask,
  FieldValue,
} = require('./helpers');

describe('project completion rules', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  const members = { admin: 'leader', lead2: 'leader', m1: 'member' };

  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await db.doc('users/admin').set({ defaultRole: 'leader' });
      await db.doc('users/lead2').set({ defaultRole: 'leader' });
      await db.doc('users/m1').set({ defaultRole: 'member' });
      await db.doc('users/m2').set({ defaultRole: 'member' });
      await db.doc('projects/p1').set(projectDoc(members));
      await db
        .doc('projects/done')
        .set(
          projectDoc(members, {
            status: 'completed',
            completedAt: day(2026, 11, 1),
          }),
        );
      await db
        .doc('projects/old')
        .set(projectDoc(members, { status: 'archived' }));
      await db.doc('projects/p1/tasks/t1').set(storedTask());
      await db.doc('projects/done/tasks/t1').set(storedTask());
    });
  });

  const as = (uid) => env.authenticatedContext(uid).firestore();
  const now = () => FieldValue.serverTimestamp();
  const markCompleted = () => ({
    status: 'completed',
    completedAt: now(),
    updatedAt: now(),
  });
  const reopen = () => ({
    status: 'active',
    completedAt: FieldValue.delete(),
    updatedAt: now(),
  });

  describe('mark as completed', () => {
    it('a project leader (creator or not) marks an active project completed', async () => {
      await assertSucceeds(as('admin').doc('projects/p1').update(markCompleted()));
      const snap = await as('m1').doc('projects/p1').get();
      if (snap.data().status !== 'completed' || !snap.data().completedAt) {
        throw new Error('expected status completed with completedAt');
      }
    });

    it('a second (non-creator) leader may too', async () => {
      await assertSucceeds(as('lead2').doc('projects/p1').update(markCompleted()));
    });

    it('Members and outsiders cannot', async () => {
      await assertFails(as('m1').doc('projects/p1').update(markCompleted()));
      await assertFails(as('m2').doc('projects/p1').update(markCompleted()));
    });

    it('completedAt must be the server time, and must be set', async () => {
      await assertFails(
        as('admin').doc('projects/p1').update({
          status: 'completed',
          completedAt: day(2026, 10, 2),
          updatedAt: now(),
        }),
      );
      await assertFails(
        as('admin')
          .doc('projects/p1')
          .update({ status: 'completed', updatedAt: now() }),
      );
      await assertFails(
        as('admin').doc('projects/p1').update({
          status: 'completed',
          completedAt: 'yesterday',
          updatedAt: now(),
        }),
      );
    });

    it('completedAt alone, without the completed status, is refused', async () => {
      await assertFails(
        as('admin')
          .doc('projects/p1')
          .update({ completedAt: now(), updatedAt: now() }),
      );
    });

    it('nothing else may change in the same write', async () => {
      await assertFails(
        as('admin')
          .doc('projects/p1')
          .update({ ...markCompleted(), name: 'Renamed' }),
      );
      await assertFails(
        as('admin').doc('projects/p1').update({
          ...markCompleted(),
          members: { admin: 'leader', lead2: 'leader' },
          memberIds: ['admin', 'lead2'],
        }),
      );
    });

    it('an archived project cannot be marked completed directly', async () => {
      await assertFails(as('admin').doc('projects/old').update(markCompleted()));
    });

    it('a project cannot be created completed', async () => {
      const base = {
        ...projectDoc({ admin: 'leader' }),
        createdAt: now(),
        updatedAt: now(),
      };
      await assertSucceeds(as('admin').collection('projects').add(base));
      await assertFails(
        as('admin')
          .collection('projects')
          .add({ ...base, status: 'completed', completedAt: now() }),
      );
      await assertFails(
        as('admin').collection('projects').add({ ...base, completedAt: now() }),
      );
    });
  });

  describe('reopen', () => {
    it('a project leader reopens a completed project', async () => {
      await assertSucceeds(as('admin').doc('projects/done').update(reopen()));
      const snap = await as('m1').doc('projects/done').get();
      if (snap.data().status !== 'active' || 'completedAt' in snap.data()) {
        throw new Error('expected status active without completedAt');
      }
    });

    it('a second leader may too; Members and outsiders cannot', async () => {
      await assertFails(as('m1').doc('projects/done').update(reopen()));
      await assertFails(as('m2').doc('projects/done').update(reopen()));
      await assertSucceeds(as('lead2').doc('projects/done').update(reopen()));
    });

    it('completedAt must be removed, and nothing else may change', async () => {
      await assertFails(
        as('admin')
          .doc('projects/done')
          .update({ status: 'active', updatedAt: now() }),
      );
      await assertFails(
        as('admin')
          .doc('projects/done')
          .update({ ...reopen(), name: 'Renamed' }),
      );
    });

    it('a completed project cannot be archived directly', async () => {
      await assertFails(
        as('admin').doc('projects/done').update({
          status: 'archived',
          completedAt: FieldValue.delete(),
          updatedAt: now(),
        }),
      );
    });
  });

  describe('a completed project is read-only until reopened', () => {
    it('no detail edits, member changes or completedAt changes', async () => {
      const ref = as('admin').doc('projects/done');
      await assertFails(ref.update({ name: 'Renamed', updatedAt: now() }));
      await assertFails(
        ref.update({
          members: { ...members, m2: 'member' },
          memberIds: [...Object.keys(members), 'm2'],
          updatedAt: now(),
        }),
      );
      await assertFails(ref.update({ completedAt: now(), updatedAt: now() }));
    });

    it('its tasks are frozen, and writable again after reopening', async () => {
      await assertFails(
        as('admin').doc('projects/done/tasks/t2').set(newTask('admin')),
      );
      await assertFails(
        as('m1')
          .doc('projects/done/tasks/t1')
          .update({ status: 'in_progress', updatedAt: now() }),
      );
      await assertSucceeds(as('m1').doc('projects/done/tasks/t1').get());

      await assertSucceeds(as('admin').doc('projects/done').update(reopen()));
      await assertSucceeds(
        as('m1')
          .doc('projects/done/tasks/t1')
          .update({ status: 'in_progress', updatedAt: now() }),
      );
    });

    it('members can still read it', async () => {
      await assertSucceeds(as('m1').doc('projects/done').get());
      await assertFails(as('m2').doc('projects/done').get());
    });
  });

  describe('existing behaviour is unchanged', () => {
    it('archive / restore still work for leaders only', async () => {
      await assertFails(
        as('m1')
          .doc('projects/p1')
          .update({ status: 'archived', updatedAt: now() }),
      );
      await assertSucceeds(
        as('admin')
          .doc('projects/p1')
          .update({ status: 'archived', updatedAt: now() }),
      );
      await assertSucceeds(
        as('admin')
          .doc('projects/old')
          .update({ status: 'active', updatedAt: now() }),
      );
    });

    it('active projects still accept edits and task writes', async () => {
      await assertSucceeds(
        as('admin')
          .doc('projects/p1')
          .update({ name: 'Renamed', updatedAt: now() }),
      );
      await assertSucceeds(
        as('admin').doc('projects/p1/tasks/t2').set(newTask('admin')),
      );
    });

    it('unknown statuses are still refused', async () => {
      await assertFails(
        as('admin')
          .doc('projects/p1')
          .update({ status: 'done', updatedAt: now() }),
      );
    });
  });
});
