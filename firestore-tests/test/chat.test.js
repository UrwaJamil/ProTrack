// Chat v1: conversations/{cid} (1:1 DMs) and their messages.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const ST = () => FieldValue.serverTimestamp();
const past = Timestamp.fromDate(new Date(2026, 10, 1, 9));

/** The conversation as `ChatRepository.send` creates it. */
function newConv(me, other, mid, text, overrides = {}) {
  return {
    type: 'dm',
    memberIds: [me, other].sort(),
    createdAt: ST(),
    lastMessage: text,
    lastMessageAt: ST(),
    lastSenderId: me,
    lastMessageId: mid,
    readAt: { [me]: ST() },
    unreadCounts: { [me]: 0, [other]: 1 },
    ...overrides,
  };
}

function newMsg(sender, text, overrides = {}) {
  return { senderId: sender, text, createdAt: ST(), ...overrides };
}

/** A later message's conversation update, as `ChatRepository.send` sends it. */
function sendPatch(me, other, mid, text, overrides = {}) {
  return {
    lastMessage: text,
    lastMessageAt: ST(),
    lastSenderId: me,
    lastMessageId: mid,
    [`readAt.${me}`]: ST(),
    [`unreadCounts.${me}`]: 0,
    [`unreadCounts.${other}`]: FieldValue.increment(1),
    ...overrides,
  };
}

describe('chat rules (Chat v1)', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // Users a, b, c exist (zz doesn't). dm_a_b exists with one message
  // (m0, from a), 1 unread for b.
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      for (const uid of ['a', 'b', 'c']) {
        await db.doc(`users/${uid}`).set({
          name: uid.toUpperCase(),
          email: `${uid}@example.com`,
          emailLower: `${uid}@example.com`,
          defaultRole: 'member',
          skillTags: [],
          createdAt: past,
        });
      }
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
      // a's "Message yourself" chat, with one note (s0).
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

  const as = (uid) => env.authenticatedContext(uid).firestore();

  /** Conversation + first message in one batch, as `me`. */
  function firstSend(me, cid, conv, msg, { mid = 'm1' } = {}) {
    const db = as(me);
    const batch = db.batch();
    if (msg) batch.set(db.doc(`conversations/${cid}/messages/${mid}`), msg);
    if (conv) batch.set(db.doc(`conversations/${cid}`), conv);
    return batch.commit();
  }

  /** A later message in dm_a_b, as `me`. */
  function laterSend(me, patch, msg, { mid = 'm1' } = {}) {
    const db = as(me);
    const batch = db.batch();
    if (msg) batch.set(db.doc(`conversations/dm_a_b/messages/${mid}`), msg);
    if (patch) batch.update(db.doc('conversations/dm_a_b'), patch);
    return batch.commit();
  }

  describe('create (first message)', () => {
    it('a valid DM with its first message', async () => {
      await assertSucceeds(
        firstSend('a', 'dm_a_c', newConv('a', 'c', 'm1', 'Hello'), newMsg('a', 'Hello')),
      );
    });

    it('wrong id (unsorted) is rejected', async () => {
      await assertFails(
        firstSend('a', 'dm_c_a', newConv('a', 'c', 'm1', 'Hello'), newMsg('a', 'Hello')),
      );
    });

    it('id for other people is rejected', async () => {
      await assertFails(
        firstSend('a', 'dm_b_c', newConv('a', 'c', 'm1', 'Hello'), newMsg('a', 'Hello')),
      );
    });

    it('three members are rejected', async () => {
      await assertFails(
        firstSend(
          'a',
          'dm_a_c',
          newConv('a', 'c', 'm1', 'Hello', {
            memberIds: ['a', 'b', 'c'],
            unreadCounts: { a: 0, b: 1, c: 1 },
          }),
          newMsg('a', 'Hello'),
        ),
      );
    });

    it('an unknown other user is rejected', async () => {
      await assertFails(
        firstSend('a', 'dm_a_zz', newConv('a', 'zz', 'm1', 'Hello'), newMsg('a', 'Hello')),
      );
    });

    it('memberIds without me are rejected', async () => {
      await assertFails(
        firstSend('b', 'dm_a_c', newConv('a', 'c', 'm1', 'Hello'), newMsg('b', 'Hello')),
      );
    });

    it('the same uid twice is rejected', async () => {
      await assertFails(
        firstSend(
          'a',
          'dm_a_a',
          newConv('a', 'a', 'm1', 'Hello', { unreadCounts: { a: 0 } }),
          newMsg('a', 'Hello'),
        ),
      );
    });

    it('a conversation without its message is rejected', async () => {
      await assertFails(
        firstSend('a', 'dm_a_c', newConv('a', 'c', 'm1', 'Hello'), null),
      );
    });

    it('a message without its conversation is rejected', async () => {
      await assertFails(firstSend('a', 'dm_a_c', null, newMsg('a', 'Hello')));
    });

    it('a lastMessage that is not the (short) text is rejected', async () => {
      await assertFails(
        firstSend('a', 'dm_a_c', newConv('a', 'c', 'm1', 'Something else'), newMsg('a', 'Hello')),
      );
    });

    it("the other member's count must start at 1, mine at 0", async () => {
      await assertFails(
        firstSend(
          'a',
          'dm_a_c',
          newConv('a', 'c', 'm1', 'Hello', { unreadCounts: { a: 0, c: 2 } }),
          newMsg('a', 'Hello'),
        ),
      );
      await assertFails(
        firstSend(
          'a',
          'dm_a_c',
          newConv('a', 'c', 'm1', 'Hello', { unreadCounts: { a: 1, c: 1 } }),
          newMsg('a', 'Hello'),
        ),
      );
    });

    it('lastMessageAt other than request.time is rejected', async () => {
      await assertFails(
        firstSend(
          'a',
          'dm_a_c',
          newConv('a', 'c', 'm1', 'Hello', { lastMessageAt: past }),
          newMsg('a', 'Hello'),
        ),
      );
    });
  });

  describe('later messages', () => {
    it('a follow-up message updates last* and the counts', async () => {
      await assertSucceeds(
        laterSend('b', sendPatch('b', 'a', 'm1', 'Hey'), newMsg('b', 'Hey')),
      );
      let conv;
      await env.withSecurityRulesDisabled(async (ctx) => {
        conv = (await ctx.firestore().doc('conversations/dm_a_b').get()).data();
      });
      // b sent: a's count 0 → 1, b's own 1 → 0.
      if (conv.unreadCounts.a !== 1 || conv.unreadCounts.b !== 0) {
        throw new Error(`counts ${JSON.stringify(conv.unreadCounts)}`);
      }
    });

    it("adding more than 1 to the other member's count is rejected", async () => {
      await assertFails(
        laterSend(
          'a',
          sendPatch('a', 'b', 'm1', 'Hey', { 'unreadCounts.b': 3 }),
          newMsg('a', 'Hey'),
        ),
      );
    });

    it("lowering the other member's count is rejected", async () => {
      await assertFails(
        laterSend(
          'a',
          sendPatch('a', 'b', 'm1', 'Hey', { 'unreadCounts.b': 0 }),
          newMsg('a', 'Hey'),
        ),
      );
    });

    it('lastMessageAt other than request.time is rejected', async () => {
      await assertFails(
        laterSend(
          'a',
          sendPatch('a', 'b', 'm1', 'Hey', { lastMessageAt: past }),
          newMsg('a', 'Hey'),
        ),
      );
    });

    it('a message without the conversation update is rejected', async () => {
      await assertFails(laterSend('a', null, newMsg('a', 'Hey')));
    });

    it('a conversation update without a new message is rejected', async () => {
      await assertFails(laterSend('a', sendPatch('a', 'b', 'm1', 'Hey'), null));
      // Pointing at the old message doesn't count as new.
      await assertFails(laterSend('a', sendPatch('a', 'b', 'm0', 'Hi'), null));
    });

    it('impersonation: senderId of the other member is rejected', async () => {
      // a writes a message "from b", with a matching conversation update.
      await assertFails(
        laterSend(
          'a',
          sendPatch('a', 'b', 'm1', 'Hey', { lastSenderId: 'b' }),
          newMsg('b', 'Hey'),
        ),
      );
      // ... or with lastSenderId still a.
      await assertFails(
        laterSend('a', sendPatch('a', 'b', 'm1', 'Hey'), newMsg('b', 'Hey')),
      );
    });

    it('empty or over-long text is rejected; 2000 is fine', async () => {
      await assertFails(
        laterSend('a', sendPatch('a', 'b', 'm1', 'x', { lastMessage: 'x' }), newMsg('a', '')),
      );
      const long = 'x'.repeat(2001);
      await assertFails(
        laterSend('a', sendPatch('a', 'b', 'm2', long.slice(0, 200)), newMsg('a', long), { mid: 'm2' }),
      );
      const max = 'y'.repeat(2000);
      await assertSucceeds(
        laterSend('a', sendPatch('a', 'b', 'm3', max.slice(0, 200)), newMsg('a', max), { mid: 'm3' }),
      );
    });

    it('messages are never edited or deleted', async () => {
      const db = as('a');
      await assertFails(
        db.doc('conversations/dm_a_b/messages/m0').update({ text: 'Edited' }),
      );
      await assertFails(db.doc('conversations/dm_a_b/messages/m0').delete());
    });
  });

  describe('readAt / unread', () => {
    it('a member marks the chat read for themselves', async () => {
      await assertSucceeds(
        as('b').doc('conversations/dm_a_b').update({
          'readAt.b': ST(),
          'unreadCounts.b': 0,
        }),
      );
    });

    it("a member cannot change the other member's readAt or count", async () => {
      await assertFails(
        as('a').doc('conversations/dm_a_b').update({ 'readAt.b': ST() }),
      );
      await assertFails(
        as('a').doc('conversations/dm_a_b').update({ 'unreadCounts.b': 0 }),
      );
    });

    it('a member cannot change memberIds, type or createdAt', async () => {
      const ref = as('a').doc('conversations/dm_a_b');
      await assertFails(ref.update({ memberIds: ['a', 'c'] }));
      await assertFails(ref.update({ type: 'group' }));
      await assertFails(ref.update({ createdAt: ST() }));
      await assertFails(ref.delete());
    });
  });

  describe('reads', () => {
    it('members read the conversation and its messages', async () => {
      await assertSucceeds(as('b').doc('conversations/dm_a_b').get());
      await assertSucceeds(
        as('b')
          .collection('conversations/dm_a_b/messages')
          .orderBy('createdAt', 'desc')
          .limit(30)
          .get(),
      );
    });

    it('a non-member cannot read or write it', async () => {
      const db = as('c');
      await assertFails(db.doc('conversations/dm_a_b').get());
      await assertFails(db.doc('conversations/dm_a_b/messages/m0').get());
      await assertFails(
        db.collection('conversations/dm_a_b/messages').limit(30).get(),
      );
      await assertFails(
        laterSend('c', sendPatch('c', 'a', 'm1', 'Hey'), newMsg('c', 'Hey')),
      );
      await assertFails(
        db.doc('conversations/dm_a_b').update({
          'readAt.c': ST(),
          'unreadCounts.c': 0,
        }),
      );
    });

    it('my conversations list (array-contains me) only', async () => {
      await assertSucceeds(
        as('a')
          .collection('conversations')
          .where('memberIds', 'array-contains', 'a')
          .orderBy('lastMessageAt', 'desc')
          .limit(100)
          .get(),
      );
      await assertFails(
        as('c')
          .collection('conversations')
          .where('memberIds', 'array-contains', 'a')
          .get(),
      );
      await assertFails(as('a').collection('conversations').get());
    });

    it('a missing DM can be fetched only by its two people', async () => {
      await assertSucceeds(as('a').doc('conversations/dm_a_c').get());
      await assertSucceeds(as('c').doc('conversations/dm_a_c').get());
      await assertFails(as('b').doc('conversations/dm_a_c').get());
    });
  });

  describe('self chat ("Message yourself")', () => {
    /** c's self chat as `ChatRepository.send` creates it. */
    function newSelf(me, mid, text, overrides = {}) {
      return {
        type: 'dm',
        memberIds: [me],
        createdAt: ST(),
        lastMessage: text,
        lastMessageAt: ST(),
        lastSenderId: me,
        lastMessageId: mid,
        readAt: { [me]: ST() },
        unreadCounts: { [me]: 0 },
        ...overrides,
      };
    }

    /** A later note in a's self chat, as `ChatRepository.send` sends it. */
    function selfPatch(mid, text, overrides = {}) {
      return {
        lastMessage: text,
        lastMessageAt: ST(),
        lastSenderId: 'a',
        lastMessageId: mid,
        'readAt.a': ST(),
        'unreadCounts.a': 0,
        ...overrides,
      };
    }

    function selfSend(me, patch, msg, { mid = 's1' } = {}) {
      const db = as(me);
      const batch = db.batch();
      if (msg) batch.set(db.doc(`conversations/dm_a_a/messages/${mid}`), msg);
      if (patch) batch.update(db.doc('conversations/dm_a_a'), patch);
      return batch.commit();
    }

    it('a self chat with its first note', async () => {
      await assertSucceeds(
        firstSend('c', 'dm_c_c', newSelf('c', 'm1', 'Note'), newMsg('c', 'Note')),
      );
    });

    it('a wrong self id is rejected', async () => {
      // Another id with a single member.
      await assertFails(
        firstSend('c', 'dm_a_c', newSelf('c', 'm1', 'Note'), newMsg('c', 'Note')),
      );
      // Someone else's self id.
      await assertFails(
        firstSend('c', 'dm_b_b', newSelf('c', 'm1', 'Note'), newMsg('c', 'Note')),
      );
      await assertFails(
        firstSend(
          'c',
          'dm_b_b',
          newSelf('c', 'm1', 'Note', { memberIds: ['b'], lastSenderId: 'c' }),
          newMsg('c', 'Note'),
        ),
      );
    });

    it('the self id with two members is rejected', async () => {
      await assertFails(
        firstSend('c', 'dm_c_c', newConv('c', 'a', 'm1', 'Note'), newMsg('c', 'Note')),
      );
      await assertFails(
        firstSend(
          'c',
          'dm_c_c',
          newSelf('c', 'm1', 'Note', { memberIds: ['c', 'c'] }),
          newMsg('c', 'Note'),
        ),
      );
    });

    it('a non-zero or extra count is rejected', async () => {
      await assertFails(
        firstSend(
          'c',
          'dm_c_c',
          newSelf('c', 'm1', 'Note', { unreadCounts: { c: 1 } }),
          newMsg('c', 'Note'),
        ),
      );
      await assertFails(
        firstSend(
          'c',
          'dm_c_c',
          newSelf('c', 'm1', 'Note', { unreadCounts: { c: 0, a: 1 } }),
          newMsg('c', 'Note'),
        ),
      );
    });

    it('a self chat without its note is rejected', async () => {
      await assertFails(firstSend('c', 'dm_c_c', newSelf('c', 'm1', 'Note'), null));
    });

    it('a later note keeps unreadCounts {me: 0}; other counts rejected', async () => {
      await assertSucceeds(selfSend('a', selfPatch('s1', 'Hi'), newMsg('a', 'Hi')));
      let conv;
      await env.withSecurityRulesDisabled(async (ctx) => {
        conv = (await ctx.firestore().doc('conversations/dm_a_a').get()).data();
      });
      if (JSON.stringify(conv.unreadCounts) !== JSON.stringify({ a: 0 })) {
        throw new Error(`counts ${JSON.stringify(conv.unreadCounts)}`);
      }
      await assertFails(
        selfSend('a', selfPatch('s2', 'Hi', { 'unreadCounts.a': 1 }), newMsg('a', 'Hi'), { mid: 's2' }),
      );
      await assertFails(
        selfSend('a', selfPatch('s3', 'Hi', { 'unreadCounts.b': 1 }), newMsg('a', 'Hi'), { mid: 's3' }),
      );
      await assertFails(
        selfSend('a', selfPatch('s4', 'Hi', { lastMessageAt: past }), newMsg('a', 'Hi'), { mid: 's4' }),
      );
    });

    it('impersonation in my self chat is rejected', async () => {
      await assertFails(selfSend('a', selfPatch('s1', 'Hi'), newMsg('b', 'Hi')));
      await assertFails(
        selfSend('a', selfPatch('s1', 'Hi', { lastSenderId: 'b' }), newMsg('b', 'Hi')),
      );
    });

    it('someone else cannot read or write my self chat', async () => {
      const db = as('b');
      await assertFails(db.doc('conversations/dm_a_a').get());
      await assertFails(db.doc('conversations/dm_a_a/messages/s0').get());
      await assertFails(
        db.collection('conversations/dm_a_a/messages').limit(30).get(),
      );
      await assertFails(
        selfSend(
          'b',
          selfPatch('s1', 'Hi', { lastSenderId: 'b' }),
          newMsg('b', 'Hi'),
        ),
      );
      await assertFails(
        db.doc('conversations/dm_a_a').update({
          'readAt.b': ST(),
          'unreadCounts.b': 0,
        }),
      );
      // Nor create someone else's (missing) self chat, nor fetch it.
      await assertFails(
        firstSend('b', 'dm_c_c', newSelf('c', 'm1', 'Note'), newMsg('b', 'Note')),
      );
      await assertFails(as('b').doc('conversations/dm_c_c').get());
      await assertSucceeds(as('c').doc('conversations/dm_c_c').get());
    });

    it('I mark my self chat read (own keys only)', async () => {
      await assertSucceeds(
        as('a').doc('conversations/dm_a_a').update({
          'readAt.a': ST(),
          'unreadCounts.a': 0,
        }),
      );
    });

    it('no conversion: two-person ↔ self via memberIds', async () => {
      // A two-person chat can't become a self chat.
      await assertFails(
        as('a').doc('conversations/dm_a_b').update({ memberIds: ['a'] }),
      );
      await assertFails(
        laterSend(
          'a',
          { ...sendPatch('a', 'b', 'm1', 'Hey'), memberIds: ['a'] },
          newMsg('a', 'Hey'),
        ),
      );
      // A self chat can't gain a second member.
      await assertFails(
        as('a').doc('conversations/dm_a_a').update({ memberIds: ['a', 'b'] }),
      );
      await assertFails(
        selfSend(
          'a',
          { ...selfPatch('s1', 'Hi'), memberIds: ['a', 'b'], 'unreadCounts.b': 1 },
          newMsg('a', 'Hi'),
        ),
      );
    });
  });
});
