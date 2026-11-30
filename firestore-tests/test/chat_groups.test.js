// Chat groups (Chat v1.1): conversations/{cid} with type "group". Only
// Admins (users/{uid}.defaultRole == "leader") create them, empty; members
// read and send; unread = messageCount - readCount[me].
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const ST = () => FieldValue.serverTimestamp();
const past = Timestamp.fromDate(new Date(2026, 10, 1, 9));

/** A new group as `ChatRepository.createGroup` writes it. */
function newGroup(me, others, overrides = {}) {
  const memberIds = [me, ...others];
  return {
    type: 'group',
    name: 'Design Team',
    memberIds,
    createdBy: me,
    createdAt: ST(),
    lastMessage: '',
    lastMessageAt: ST(),
    lastSenderId: me,
    lastMessageId: '',
    messageCount: 0,
    readCount: Object.fromEntries(memberIds.map((u) => [u, 0])),
    ...overrides,
  };
}

/** A group message's group update, as `ChatRepository.sendToGroup` sends it. */
function sendPatch(me, mid, text, currentCount, overrides = {}) {
  return {
    lastMessage: text,
    lastMessageAt: ST(),
    lastSenderId: me,
    lastMessageId: mid,
    messageCount: currentCount + 1,
    [`readCount.${me}`]: currentCount + 1,
    ...overrides,
  };
}

const newMsg = (sender, text) => ({ senderId: sender, text, createdAt: ST() });

describe('chat group rules', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // lead (Admin), m1, m2, m3 (Members). Group g1: lead, m1, m2 with one
  // message (g0, from lead) — read by lead only.
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const users = { lead: 'leader', m1: 'member', m2: 'member', m3: 'member' };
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
      await db.doc('conversations/g1').set({
        type: 'group',
        name: 'Design Team',
        memberIds: ['lead', 'm1', 'm2'],
        createdBy: 'lead',
        createdAt: past,
        lastMessage: 'Welcome',
        lastMessageAt: past,
        lastSenderId: 'lead',
        lastMessageId: 'g0',
        messageCount: 1,
        readCount: { lead: 1, m1: 0, m2: 0 },
      });
      await db
        .doc('conversations/g1/messages/g0')
        .set({ senderId: 'lead', text: 'Welcome', createdAt: past });
    });
  });

  const as = (uid, claims) => env.authenticatedContext(uid, claims).firestore();

  const create = (uid, data, { id = 'grpNew', claims } = {}) =>
    as(uid, claims).doc(`conversations/${id}`).set(data);

  /** A group message in g1, as `me`: the message + the group update. */
  function send(me, patch, msg, { mid = 'g1m' } = {}) {
    const db = as(me);
    const batch = db.batch();
    if (msg) batch.set(db.doc(`conversations/g1/messages/${mid}`), msg);
    if (patch) batch.update(db.doc('conversations/g1'), patch);
    return batch.commit();
  }

  async function stored(id) {
    let data;
    await env.withSecurityRulesDisabled(async (ctx) => {
      data = (await ctx.firestore().doc(`conversations/${id}`).get()).data();
    });
    return data;
  }

  describe('create (Admins only, empty)', () => {
    it('an Admin creates an empty group', async () => {
      await assertSucceeds(create('lead', newGroup('lead', ['m1', 'm2'])));
    });

    it('30 members (me included) is the maximum', async () => {
      const others = Array.from({ length: 29 }, (_, i) => `u${i}`);
      await assertSucceeds(create('lead', newGroup('lead', others)));
      const tooMany = Array.from({ length: 30 }, (_, i) => `u${i}`);
      await assertFails(create('lead', newGroup('lead', tooMany), { id: 'grp31' }));
    });

    it('a Member cannot create a group', async () => {
      await assertFails(create('m1', newGroup('m1', ['m2'])));
    });

    it('the role comes from users/{uid}, never from the request', async () => {
      // m1's users doc says "member": a token claiming Admin doesn't help.
      await assertFails(
        create('m1', newGroup('m1', ['m2']), {
          claims: { defaultRole: 'leader', role: 'leader', admin: true },
        }),
      );
      // Nor does a role field in the group itself (not whitelisted).
      await assertFails(
        create('m1', newGroup('m1', ['m2'], { defaultRole: 'leader' })),
      );
    });

    it('createdBy must be me, and I must be a member', async () => {
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { createdBy: 'm1' })),
      );
      await assertFails(
        create(
          'lead',
          newGroup('lead', ['m1'], {
            memberIds: ['m1', 'm2'],
            readCount: { m1: 0, m2: 0 },
          }),
        ),
      );
    });

    it('only me (no one else) is rejected', async () => {
      await assertFails(create('lead', newGroup('lead', [])));
    });

    it('the creator listed twice, or any duplicate, is rejected', async () => {
      await assertFails(create('lead', newGroup('lead', ['lead', 'm1'])));
      await assertFails(create('lead', newGroup('lead', ['m1', 'm1'])));
    });

    it('readCount must be exactly the members, all 0', async () => {
      // An extra key (not a member).
      await assertFails(
        create(
          'lead',
          newGroup('lead', ['m1'], { readCount: { lead: 0, m1: 0, m3: 0 } }),
        ),
      );
      // A member missing.
      await assertFails(
        create('lead', newGroup('lead', ['m1', 'm2'], {
          readCount: { lead: 0, m1: 0 },
        })),
      );
      // A non-zero count, or messages already counted.
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { readCount: { lead: 0, m1: 1 } })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { messageCount: 1 })),
      );
    });

    it('the name: trimmed, 1–50 characters', async () => {
      await assertFails(create('lead', newGroup('lead', ['m1'], { name: '' })));
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { name: 'x'.repeat(51) })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { name: ' Design' })),
      );
      await assertSucceeds(
        create('lead', newGroup('lead', ['m1'], { name: 'x'.repeat(50) })),
      );
    });

    it('it starts empty, at request.time, with a non-DM id', async () => {
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { lastMessage: 'Hi' })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { lastMessageId: 'x' })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { lastMessageAt: past })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1'], { lastSenderId: 'm1' })),
      );
      await assertFails(
        create('lead', newGroup('lead', ['m1']), { id: 'dm_lead_m1' }),
      );
    });
  });

  describe('send (any member)', () => {
    it('a Member sends: messageCount + 1, own readCount = it', async () => {
      await assertSucceeds(send('m1', sendPatch('m1', 'g1m', 'Hi all', 1), newMsg('m1', 'Hi all')));
      const g = await stored('g1');
      if (g.messageCount !== 2) throw new Error(`count ${g.messageCount}`);
      const rc = g.readCount;
      if (Object.keys(rc).length !== 3 || rc.lead !== 1 || rc.m1 !== 2 || rc.m2 !== 0) {
        throw new Error(`readCount ${JSON.stringify(rc)}`);
      }
      // Unread now: lead 1, m1 0, m2 2.
    });

    it('messageCount must rise by exactly 1', async () => {
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { messageCount: 3, 'readCount.m1': 3 }), newMsg('m1', 'Hi')),
      );
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { messageCount: 1, 'readCount.m1': 1 }), newMsg('m1', 'Hi')),
      );
    });

    it("my readCount must equal the new count; others' untouched", async () => {
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { 'readCount.m1': 1 }), newMsg('m1', 'Hi')),
      );
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { 'readCount.m2': 2 }), newMsg('m1', 'Hi')),
      );
    });

    it('impersonation is rejected', async () => {
      await assertFails(send('m1', sendPatch('m1', 'g1m', 'Hi', 1), newMsg('m2', 'Hi')));
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { lastSenderId: 'm2' }), newMsg('m2', 'Hi')),
      );
    });

    it('lastMessageAt other than request.time is rejected', async () => {
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'Hi', 1, { lastMessageAt: past }), newMsg('m1', 'Hi')),
      );
    });

    it('a message without the group update, or the reverse, is rejected', async () => {
      await assertFails(send('m1', null, newMsg('m1', 'Hi')));
      await assertFails(send('m1', sendPatch('m1', 'g1m', 'Hi', 1), null));
    });

    it('empty or over-long text is rejected', async () => {
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'x', 1), newMsg('m1', '')),
      );
      await assertFails(
        send('m1', sendPatch('m1', 'g1m', 'x'.repeat(200), 1), newMsg('m1', 'x'.repeat(2001))),
      );
    });
  });

  describe('mark read (own readCount only)', () => {
    it('my readCount = the current messageCount', async () => {
      await assertSucceeds(as('m2').doc('conversations/g1').update({ 'readCount.m2': 1 }));
    });

    it('a lower or higher value, or someone else, is rejected', async () => {
      await assertFails(as('m2').doc('conversations/g1').update({ 'readCount.m2': 2 }));
      await assertFails(as('lead').doc('conversations/g1').update({ 'readCount.lead': 0 }));
      await assertFails(as('m1').doc('conversations/g1').update({ 'readCount.m2': 1 }));
    });
  });

  describe('members only; fixed in v1', () => {
    it('a non-member cannot read, list, send or mark read', async () => {
      const db = as('m3');
      await assertFails(db.doc('conversations/g1').get());
      await assertFails(db.doc('conversations/g1/messages/g0').get());
      await assertFails(db.collection('conversations/g1/messages').limit(30).get());
      await assertFails(send('m3', sendPatch('m3', 'g1m', 'Hi', 1), newMsg('m3', 'Hi')));
      await assertFails(db.doc('conversations/g1').update({ 'readCount.m3': 1 }));
      // A missing group can't be probed.
      await assertFails(as('lead').doc('conversations/grpMissing').get());
    });

    it('members read the group, its messages and their list', async () => {
      await assertSucceeds(as('m1').doc('conversations/g1').get());
      await assertSucceeds(
        as('m1').collection('conversations/g1/messages').orderBy('createdAt', 'desc').limit(30).get(),
      );
      await assertSucceeds(
        as('m2')
          .collection('conversations')
          .where('memberIds', 'array-contains', 'm2')
          .orderBy('lastMessageAt', 'desc')
          .limit(100)
          .get(),
      );
    });

    it('memberIds, name, createdBy and type never change; no delete', async () => {
      const ref = as('lead').doc('conversations/g1');
      await assertFails(ref.update({ memberIds: ['lead', 'm1', 'm2', 'm3'] }));
      await assertFails(ref.update({ name: 'Renamed' }));
      await assertFails(ref.update({ createdBy: 'm1' }));
      await assertFails(ref.update({ type: 'dm' }));
      await assertFails(ref.delete());
      // Not even alongside a valid send.
      await assertFails(
        send('lead', sendPatch('lead', 'g1m', 'Hi', 1, { name: 'Renamed' }), newMsg('lead', 'Hi')),
      );
    });
  });
});
