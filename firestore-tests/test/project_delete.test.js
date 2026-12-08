// Project delete with cascade: a project leader with an Admin account
// (users/{uid}.defaultRole == 'leader') deletes every task and its
// comments / history (any status, any project state), in batches, then the
// project doc last. Members, non-members and signed-out users can't, and
// nothing outside the project is reachable through this path.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, day, projectDoc, storedTask } = require('./helpers');

const TASKS = 140; // > 50 tasks, each with a comment and a history entry

describe('project delete cascade rules', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // admin: Admin account, leader of p1 (active), arch (archived), done
  // (completed). lead2: leader of p1 too, but a Member account. m1: member
  // of p1. other: Admin account leading p2 (admin is not in p2).
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const roles = { admin: 'leader', lead2: 'member', m1: 'member', other: 'leader' };
      for (const [uid, role] of Object.entries(roles)) {
        await db.doc(`users/${uid}`).set({ defaultRole: role });
      }
      const members = { admin: 'leader', lead2: 'leader', m1: 'member' };
      await db.doc('projects/p1').set(projectDoc(members));
      await db
        .doc('projects/arch')
        .set(projectDoc(members, { status: 'archived' }));
      await db.doc('projects/done').set(
        projectDoc(members, { status: 'completed', completedAt: day(2026, 11, 1) }),
      );
      await db
        .doc('projects/p2')
        .set(projectDoc({ other: 'leader', m1: 'member' }, { createdBy: 'other' }));
      // p1: many incomplete tasks, each with a comment and a history entry.
      let batch = db.batch();
      let ops = 0;
      const flush = async () => {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      };
      for (let i = 0; i < TASKS; i++) {
        const t = `projects/p1/tasks/t${i}`;
        batch.set(db.doc(t), storedTask({ status: i % 3 === 0 ? 'completed' : 'todo' }));
        batch.set(db.doc(`${t}/comments/c${i}`), {
          authorId: 'm1',
          text: 'Comment',
          createdAt: day(2026, 10, 5),
        });
        batch.set(db.doc(`${t}/history/h${i}`), {
          who: 'admin',
          action: 'created',
          at: day(2026, 10, 2),
        });
        ops += 3;
        if (ops >= 400) await flush();
      }
      await flush();
      for (const pid of ['arch', 'done', 'p2']) {
        await db.doc(`projects/${pid}/tasks/t1`).set(storedTask());
        await db
          .doc(`projects/${pid}/tasks/t1/comments/c1`)
          .set({ authorId: 'm1', text: 'Hi', createdAt: day(2026, 10, 5) });
        await db
          .doc(`projects/${pid}/tasks/t1/history/h1`)
          .set({ who: 'admin', action: 'created', at: day(2026, 10, 2) });
      }
    });
  });

  const as = (uid) => env.authenticatedContext(uid).firestore();

  /** Every dependent doc path of p1, comments / history first, then tasks. */
  function p1Paths() {
    const children = [];
    const tasks = [];
    for (let i = 0; i < TASKS; i++) {
      const t = `projects/p1/tasks/t${i}`;
      children.push(`${t}/comments/c${i}`, `${t}/history/h${i}`);
      tasks.push(t);
    }
    return [...children, ...tasks];
  }

  /** Deletes [paths] as [uid] in batches of up to [size]. */
  async function deleteInBatches(uid, paths, size = 400) {
    const db = as(uid);
    for (let i = 0; i < paths.length; i += size) {
      const batch = db.batch();
      for (const p of paths.slice(i, i + size)) batch.delete(db.doc(p));
      await batch.commit();
    }
  }

  async function exists(path) {
    let found;
    await env.withSecurityRulesDisabled(async (ctx) => {
      found = (await ctx.firestore().doc(path).get()).exists;
    });
    return found;
  }

  it('Admin: 140 incomplete tasks + comments + history (a full 400-op batch + 20), then the project', async () => {
    const paths = p1Paths();
    // 400 deletes in one batch: only the project and my users doc
    // are read, so the access-call limit is never reached.
    await assertSucceeds(deleteInBatches('admin', paths, 400));
    await assertSucceeds(as('admin').doc('projects/p1').delete());
    expect(await exists('projects/p1')).toBe(false);
    expect(await exists('projects/p1/tasks/t0')).toBe(false);
    expect(await exists('projects/p1/tasks/t5/history/h5')).toBe(false);
    // Other projects untouched.
    expect(await exists('projects/p2/tasks/t1')).toBe(true);
  });

  it('Admin: small batches work too, and a retry after a partial run finishes', async () => {
    const paths = p1Paths();
    // "Fail" halfway: only the first 50 dependents are gone.
    await assertSucceeds(deleteInBatches('admin', paths.slice(0, 50), 25));
    expect(await exists('projects/p1')).toBe(true);
    // Retry: the remaining ones, then the project.
    await assertSucceeds(deleteInBatches('admin', paths.slice(50), 25));
    await assertSucceeds(as('admin').doc('projects/p1').delete());
  });

  it('Admin: archived and completed projects cascade the same way', async () => {
    for (const pid of ['arch', 'done']) {
      await assertSucceeds(
        deleteInBatches('admin', [
          `projects/${pid}/tasks/t1/comments/c1`,
          `projects/${pid}/tasks/t1/history/h1`,
          `projects/${pid}/tasks/t1`,
        ]),
      );
      await assertSucceeds(as('admin').doc(`projects/${pid}`).delete());
    }
  });

  it('Admin: the project with its tasks still present (rules cannot count them)', async () => {
    // The app always cascades first; the rule itself only checks who.
    await assertSucceeds(as('admin').doc('projects/arch').delete());
  });

  it('a leader with a Member account cannot delete the project or cascade', async () => {
    await assertFails(as('lead2').doc('projects/p1').delete());
    await assertFails(as('lead2').doc('projects/arch/tasks/t1').delete());
    await assertFails(as('lead2').doc('projects/arch/tasks/t1/history/h1').delete());
    // Their old powers on an active project stay: task delete, comments.
    await assertSucceeds(as('lead2').doc('projects/p1/tasks/t1').delete());
  });

  it('Members cannot delete the project, tasks or history', async () => {
    await assertFails(as('m1').doc('projects/p1').delete());
    await assertFails(as('m1').doc('projects/p1/tasks/t1').delete());
    await assertFails(as('m1').doc('projects/p1/tasks/t1/history/h1').delete());
    await assertFails(as('m1').doc('projects/arch/tasks/t1/comments/c1').delete());
    // Own comment on an active project: unchanged (allowed before too).
    await assertSucceeds(as('m1').doc('projects/p1/tasks/t2/comments/c2').delete());
  });

  it('non-members and signed-out users are refused', async () => {
    const anon = env.unauthenticatedContext().firestore();
    for (const db of [as('other'), anon]) {
      await assertFails(db.doc('projects/p1').delete());
      await assertFails(db.doc('projects/p1/tasks/t1').delete());
      await assertFails(db.doc('projects/p1/tasks/t1/comments/c1').delete());
      await assertFails(db.doc('projects/p1/tasks/t1/history/h1').delete());
    }
  });

  it('nothing outside the project is reachable through this path', async () => {
    // admin leads p1 but not p2.
    await assertFails(as('admin').doc('projects/p2').delete());
    await assertFails(as('admin').doc('projects/p2/tasks/t1').delete());
    await assertFails(as('admin').doc('projects/p2/tasks/t1/history/h1').delete());
    // A batch mixing p1 and p2 fails as a whole.
    const db = as('admin');
    const batch = db.batch();
    batch.delete(db.doc('projects/p1/tasks/t1'));
    batch.delete(db.doc('projects/p2/tasks/t1'));
    await assertFails(batch.commit());
    expect(await exists('projects/p1/tasks/t1')).toBe(true);
    // Other collections stay as before.
    await assertFails(db.doc('users/m1').delete());
  });

  it('history is still never edited, even by the Admin', async () => {
    await assertFails(
      as('admin').doc('projects/p1/tasks/t1/history/h1').update({ action: 'edited' }),
    );
  });

  it('a deleted project reads as missing (no permission error); lists stay member-only', async () => {
    await deleteInBatches('admin', p1Paths());
    await as('admin').doc('projects/p1').delete();
    const snap = await assertSucceeds(as('m1').doc('projects/p1').get());
    expect(snap.exists).toBe(false);
    await assertSucceeds(as('other').doc('projects/p1').get());
    // An existing project is still refused to outsiders.
    await assertFails(as('other').doc('projects/arch').get());
    await assertFails(env.unauthenticatedContext().firestore().doc('projects/p1').get());
    await assertSucceeds(
      as('m1').collection('projects').where('memberIds', 'array-contains', 'm1').get(),
    );
    await assertFails(as('m1').collection('projects').get());
  });
});

function expect(actual) {
  const assert = require('assert');
  return { toBe: (expected) => assert.strictEqual(actual, expected) };
}
