// Chat v1: the rules against the exact writes the app builds. The payloads
// come from lib/features/chat/data/chat_payloads.dart (sendWrites /
// markReadUpdate) via ../fixtures/chat_app_payloads.json, which
// test/chat/chat_payload_fixture_test.dart keeps in sync. Each send is
// replayed as ChatRepository.send does it: one transaction that reads the
// conversation, sets the message, then sets (first message) or updates
// (later ones) the conversation.
const fs = require('fs');
const path = require('path');
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const fixtures = JSON.parse(
  fs.readFileSync(
    path.join(__dirname, '..', 'fixtures', 'chat_app_payloads.json'),
    'utf8',
  ),
);
const past = Timestamp.fromDate(new Date(2026, 10, 1, 9));

/** The app's sentinels → Firestore field values. */
function resolve(value) {
  if (value === '__serverTimestamp__') return FieldValue.serverTimestamp();
  if (value === '__increment1__') return FieldValue.increment(1);
  if (Array.isArray(value)) return value.map(resolve);
  if (value && typeof value === 'object') {
    return Object.fromEntries(
      Object.entries(value).map(([k, v]) => [k, resolve(v)]),
    );
  }
  return value;
}

describe('chat rules vs. the app payloads (chat_payloads.dart)', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // Users a, b, c, m1, m2 (Members) and lead (Admin). dm_a_b (1 unread
  // for b), a's self chat dm_a_a and group g1 (lead, m1, m2; 1 message)
  // exist.
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (const uid of ['a', 'b', 'c', 'm1', 'm2', 'lead']) {
        await db.doc(`users/${uid}`).set({
          name: uid.toUpperCase(),
          email: `${uid}@example.com`,
          emailLower: `${uid}@example.com`,
          defaultRole: uid === 'lead' ? 'leader' : 'member',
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
      await db.doc('conversations/dm_a_b').set({
        type: 'dm',
        memberIds: ['a', 'b'],
        createdAt: past,
        lastMessage: 'Hi',
        lastMessageAt: past,
        lastSenderId: 'a',
        lastMessageId: 'm0',
        readAt: { a: past },
        unreadCounts: { a: 0, b: 1 },
      });
      await db
        .doc('conversations/dm_a_b/messages/m0')
        .set({ senderId: 'a', text: 'Hi', createdAt: past });
      await db.doc('conversations/dm_a_a').set({
        type: 'dm',
        memberIds: ['a'],
        createdAt: past,
        lastMessage: 'Note',
        lastMessageAt: past,
        lastSenderId: 'a',
        lastMessageId: 's0',
        readAt: { a: past },
        unreadCounts: { a: 0 },
      });
      await db
        .doc('conversations/dm_a_a/messages/s0')
        .set({ senderId: 'a', text: 'Note', createdAt: past });
    });
  });

  /** Replays one fixture the way ChatRepository.send writes it. */
  function replay(p, { conversation = p.conversation } = {}) {
    const db = env.authenticatedContext(p.me).firestore();
    const convRef = db.doc(`conversations/${p.conversationId}`);
    const msgRef = convRef.collection('messages').doc(p.messageId);
    return db.runTransaction(async (tx) => {
      const current = await tx.get(convRef);
      if (current.exists === p.createsConversation) {
        throw new Error(
          `fixture expects exists=${!p.createsConversation}, got ${current.exists}`,
        );
      }
      tx.set(msgRef, resolve(p.message));
      if (p.createsConversation) tx.set(convRef, resolve(conversation));
      else tx.update(convRef, resolve(conversation));
    });
  }

  async function stored(cid) {
    let data;
    await env.withSecurityRulesDisabled(async (ctx) => {
      data = (await ctx.firestore().doc(`conversations/${cid}`).get()).data();
    });
    return data;
  }

  it('self chat, first message (app payload) is accepted', async () => {
    await assertSucceeds(replay(fixtures.selfFirst));
    const c = await stored('dm_c_c');
    if (JSON.stringify(c.memberIds) !== '["c"]') throw new Error('memberIds');
    if (JSON.stringify(c.unreadCounts) !== '{"c":0}') throw new Error('counts');
    if (!(c.createdAt instanceof Timestamp)) throw new Error('createdAt');
    if (c.lastMessageId !== 'app1') throw new Error('lastMessageId');
  });

  it('self chat, follow-up (app payload) is accepted; counts stay {me: 0}', async () => {
    await assertSucceeds(replay(fixtures.selfFollowUp));
    const c = await stored('dm_a_a');
    if (JSON.stringify(c.unreadCounts) !== '{"a":0}') {
      throw new Error(`counts ${JSON.stringify(c.unreadCounts)}`);
    }
    if (c.lastMessage !== 'Another note') throw new Error('lastMessage');
  });

  it('self chat, 2000-character first message (200-character preview)', async () => {
    if (fixtures.selfLong.conversation.lastMessage.length !== 200) {
      throw new Error('preview length');
    }
    await assertSucceeds(replay(fixtures.selfLong));
  });

  it('two-person first message and follow-up (app payloads) are accepted', async () => {
    await assertSucceeds(replay(fixtures.dmFirst));
    await assertSucceeds(replay(fixtures.dmFollowUp));
    const c = await stored('dm_a_b');
    if (c.unreadCounts.a !== 1 || c.unreadCounts.b !== 0) {
      throw new Error(`counts ${JSON.stringify(c.unreadCounts)}`);
    }
  });

  it('mark read (app payload) is accepted', async () => {
    const p = fixtures.markRead;
    await assertSucceeds(
      env
        .authenticatedContext(p.me)
        .firestore()
        .doc(`conversations/${p.conversationId}`)
        .update(resolve(p.update)),
    );
  });

  it('group create (app payload) is accepted for the Admin only', async () => {
    const p = fixtures.groupCreate;
    await assertSucceeds(
      env
        .authenticatedContext(p.me)
        .firestore()
        .doc(`conversations/${p.conversationId}`)
        .set(resolve(p.group)),
    );
    // The same payload from a Member (as creator) is refused.
    const asMember = { ...p.group, createdBy: 'm1', lastSenderId: 'm1' };
    await assertFails(
      env
        .authenticatedContext('m1')
        .firestore()
        .doc('conversations/grpApp2')
        .set(resolve(asMember)),
    );
  });

  it('group send (app payload, in a transaction) is accepted', async () => {
    const p = fixtures.groupSend;
    const db = env.authenticatedContext(p.me).firestore();
    const ref = db.doc(`conversations/${p.conversationId}`);
    await assertSucceeds(
      db.runTransaction(async (tx) => {
        const current = await tx.get(ref);
        if (current.data().messageCount !== 1) throw new Error('count');
        tx.set(ref.collection('messages').doc(p.messageId), resolve(p.message));
        tx.update(ref, resolve(p.group));
      }),
    );
    const g = await stored('g1');
    if (g.messageCount !== 2 || g.readCount.m1 !== 2) {
      throw new Error(JSON.stringify(g));
    }
  });

  it('group mark read (app payload) is accepted', async () => {
    const p = fixtures.groupMarkRead;
    await assertSucceeds(
      env
        .authenticatedContext(p.me)
        .firestore()
        .doc(`conversations/${p.conversationId}`)
        .update(resolve(p.update)),
    );
  });

  it('sanity: the same replay with one field off is rejected', async () => {
    const self = fixtures.selfFirst;
    await assertFails(
      replay(self, {
        conversation: { ...self.conversation, memberIds: ['c', 'a'] },
      }),
    );
    await assertFails(
      replay(self, {
        conversation: { ...self.conversation, unreadCounts: { c: 1 } },
      }),
    );
  });
});
