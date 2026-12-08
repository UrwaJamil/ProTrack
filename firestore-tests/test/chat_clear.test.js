// "Delete chat" (for me only): conversations/{cid}.clearedAt {uid: time}.
// A member sets only their own key (= request.time) and resets only their
// own unread (DM / self: unreadCounts[me] = 0; group: readCount[me] =
// messageCount). Undo removes only their own key. Messages stay immutable
// and conversations are never deleted.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const ST = () => FieldValue.serverTimestamp();
const DEL = () => FieldValue.delete();
const past = Timestamp.fromDate(new Date(2026, 10, 1, 9));
const later = Timestamp.fromDate(new Date(2026, 10, 2, 9));

describe('chat "Delete chat" rules (clearedAt)', () => {
  let env;

  before(async () => {
    env = await createEnv();
  });

  after(async () => {
    await env.cleanup();
  });

  // a, b, c exist (lead is an Admin). dm_a_b: 1 message (m0 from a), 1
  // unread for b. dm_a_a: a's self chat. g1: group lead, a, b with 2
  // messages, read by lead only.
  beforeEach(async () => {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const users = { a: 'member', b: 'member', c: 'member', lead: 'leader' };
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
      await db.doc('conversations/g1').set({
        type: 'group',
        name: 'Design Team',
        memberIds: ['lead', 'a', 'b'],
        createdBy: 'lead',
        createdAt: past,
        lastMessage: 'Second',
        lastMessageAt: past,
        lastSenderId: 'lead',
        lastMessageId: 'g1',
        messageCount: 2,
        readCount: { lead: 2, a: 0, b: 1 },
      });
      for (const [mid, text] of [['g0', 'First'], ['g1', 'Second']]) {
        await db
          .doc(`conversations/g1/messages/${mid}`)
          .set({ senderId: 'lead', text, createdAt: past });
      }
    });
  });

  const as = (uid) => env.authenticatedContext(uid).firestore();
  const update = (uid, cid, patch) =>
    as(uid).doc(`conversations/${cid}`).update(patch);

  async function stored(id) {
    let data;
    await env.withSecurityRulesDisabled(async (ctx) => {
      data = (await ctx.firestore().doc(`conversations/${id}`).get()).data();
    });
    return data;
  }

  /** Puts clearedAt on a doc directly (an earlier deletion). */
  async function seedCleared(cid, clearedAt) {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await ctx.firestore().doc(`conversations/${cid}`).update({ clearedAt });
    });
  }

  // The shapes ChatRepository.clearChats writes (chat_payloads.dart).
  const dmClear = (me, overrides = {}) => ({
    [`clearedAt.${me}`]: ST(),
    [`unreadCounts.${me}`]: 0,
    ...overrides,
  });
  const groupClear = (me, count, overrides = {}) => ({
    [`clearedAt.${me}`]: ST(),
    [`readCount.${me}`]: count,
    ...overrides,
  });

  describe('a member clears their own copy', () => {
    it('DM: my clearedAt = now and my unread 0 (the other is untouched)', async () => {
      await assertSucceeds(update('b', 'dm_a_b', dmClear('b')));
      const d = await stored('dm_a_b');
      expect(Object.keys(d.clearedAt)).toEqual(['b']);
      expect(d.unreadCounts).toEqual({ a: 0, b: 0 });
      expect(d.lastMessageId).toEqual('m0');
    });

    it('DM: the other member clears too (their own key)', async () => {
      await seedCleared('dm_a_b', { b: past });
      await assertSucceeds(update('a', 'dm_a_b', dmClear('a')));
      expect(Object.keys((await stored('dm_a_b')).clearedAt).sort()).toEqual([
        'a',
        'b',
      ]);
    });

    it('DM: clearing again moves my clearedAt to now', async () => {
      await seedCleared('dm_a_b', { b: past });
      await assertSucceeds(update('b', 'dm_a_b', dmClear('b')));
    });

    it('self chat: my clearedAt = now, my count stays 0', async () => {
      await assertSucceeds(update('a', 'dm_a_a', dmClear('a')));
      const d = await stored('dm_a_a');
      expect(Object.keys(d.clearedAt)).toEqual(['a']);
      expect(d.unreadCounts).toEqual({ a: 0 });
    });

    it('group: my clearedAt = now and my readCount = messageCount', async () => {
      await assertSucceeds(update('a', 'g1', groupClear('a', 2)));
      const d = await stored('g1');
      expect(Object.keys(d.clearedAt)).toEqual(['a']);
      expect(d.readCount).toEqual({ lead: 2, a: 2, b: 1 });
      expect(d.messageCount).toEqual(2);
    });

    it('several chats in one transaction-style batch', async () => {
      const db = as('a');
      const batch = db.batch();
      batch.update(db.doc('conversations/dm_a_b'), dmClear('a'));
      batch.update(db.doc('conversations/dm_a_a'), dmClear('a'));
      batch.update(db.doc('conversations/g1'), groupClear('a', 2));
      await assertSucceeds(batch.commit());
    });
  });

  describe('refused', () => {
    it("someone else's key", async () => {
      await assertFails(
        update('b', 'dm_a_b', { 'clearedAt.a': ST(), 'unreadCounts.b': 0 }),
      );
      await assertFails(
        update('a', 'g1', { 'clearedAt.b': ST(), 'readCount.a': 2 }),
      );
    });

    it('my key plus someone else\'s', async () => {
      await assertFails(
        update('b', 'dm_a_b', dmClear('b', { 'clearedAt.a': ST() })),
      );
    });

    it('a time other than request.time', async () => {
      await assertFails(update('b', 'dm_a_b', dmClear('b', { 'clearedAt.b': later })));
      await assertFails(update('a', 'dm_a_a', dmClear('a', { 'clearedAt.a': past })));
      await assertFails(update('a', 'g1', groupClear('a', 2, { 'clearedAt.a': later })));
    });

    it('clearedAt not a map', async () => {
      await assertFails(update('b', 'dm_a_b', { clearedAt: ST(), 'unreadCounts.b': 0 }));
    });

    it('extra fields', async () => {
      await assertFails(update('b', 'dm_a_b', dmClear('b', { lastMessage: 'x' })));
      await assertFails(update('b', 'dm_a_b', dmClear('b', { 'readAt.b': ST() })));
      await assertFails(update('a', 'g1', groupClear('a', 2, { name: 'Renamed' })));
      await assertFails(update('a', 'g1', groupClear('a', 2, { messageCount: 0 })));
      await assertFails(update('a', 'dm_a_a', dmClear('a', { memberIds: ['a'] , type: 'group' })));
    });

    it('a wrong unread count / readCount', async () => {
      await assertFails(update('b', 'dm_a_b', dmClear('b', { 'unreadCounts.b': 1 })));
      await assertFails(update('a', 'dm_a_a', dmClear('a', { 'unreadCounts.a': 2 })));
      await assertFails(update('a', 'g1', groupClear('a', 1)));
      await assertFails(update('a', 'g1', groupClear('a', 3)));
    });

    it("resetting the other member's unread / readCount", async () => {
      await assertFails(update('a', 'dm_a_b', dmClear('a', { 'unreadCounts.b': 0 })));
      await assertFails(update('a', 'g1', groupClear('a', 2, { 'readCount.b': 2 })));
    });

    it('the DM shape on a group, or the group shape on a DM', async () => {
      await assertFails(update('a', 'g1', { 'clearedAt.a': ST(), 'unreadCounts.a': 0 }));
      await assertFails(update('b', 'dm_a_b', { 'clearedAt.b': ST(), 'readCount.b': 0 }));
    });

    it('a non-member', async () => {
      await assertFails(update('c', 'dm_a_b', dmClear('c')));
      await assertFails(update('c', 'dm_a_a', dmClear('c')));
      await assertFails(update('c', 'g1', groupClear('c', 2)));
      await assertFails(update('b', 'dm_a_a', dmClear('b')));
    });

    it('signed out', async () => {
      const db = env.unauthenticatedContext().firestore();
      await assertFails(db.doc('conversations/dm_a_b').update(dmClear('b')));
    });

    it('clearedAt on create (not part of a new chat)', async () => {
      const db = as('a');
      const batch = db.batch();
      batch.set(db.doc('conversations/dm_a_c/messages/m1'), {
        senderId: 'a',
        text: 'Hello',
        createdAt: ST(),
      });
      batch.set(db.doc('conversations/dm_a_c'), {
        type: 'dm',
        memberIds: ['a', 'c'],
        createdAt: ST(),
        lastMessage: 'Hello',
        lastMessageAt: ST(),
        lastSenderId: 'a',
        lastMessageId: 'm1',
        readAt: { a: ST() },
        unreadCounts: { a: 0, c: 1 },
        clearedAt: { a: ST() },
      });
      await assertFails(batch.commit());
    });

    it('conversation delete stays denied (cleared or not)', async () => {
      await assertFails(as('a').doc('conversations/dm_a_b').delete());
      await seedCleared('dm_a_b', { a: past });
      await assertFails(as('a').doc('conversations/dm_a_b').delete());
      await assertFails(as('a').doc('conversations/g1').delete());
    });

    it('messages stay immutable after clearing', async () => {
      await assertSucceeds(update('a', 'dm_a_b', dmClear('a')));
      const msg = as('a').doc('conversations/dm_a_b/messages/m0');
      await assertFails(msg.delete());
      await assertFails(msg.update({ text: 'edited' }));
    });
  });

  describe('Undo: removing my own clearedAt key', () => {
    it('allowed for my own key only (DM, self, group)', async () => {
      await seedCleared('dm_a_b', { a: past, b: past });
      await seedCleared('dm_a_a', { a: past });
      await seedCleared('g1', { a: past, lead: past });
      await assertSucceeds(update('a', 'dm_a_b', { 'clearedAt.a': DEL() }));
      await assertSucceeds(update('a', 'dm_a_a', { 'clearedAt.a': DEL() }));
      await assertSucceeds(update('a', 'g1', { 'clearedAt.a': DEL() }));
      expect((await stored('dm_a_b')).clearedAt).toEqual({ b: past });
      expect((await stored('g1')).clearedAt).toEqual({ lead: past });
    });

    it("refused: someone else's key, extra fields, or a non-member", async () => {
      await seedCleared('dm_a_b', { a: past, b: past });
      await seedCleared('g1', { a: past, lead: past });
      await assertFails(update('a', 'dm_a_b', { 'clearedAt.b': DEL() }));
      await assertFails(update('a', 'g1', { 'clearedAt.lead': DEL() }));
      await assertFails(
        update('a', 'dm_a_b', { 'clearedAt.a': DEL(), 'unreadCounts.a': 5 }),
      );
      await assertFails(
        update('a', 'g1', { 'clearedAt.a': DEL(), 'readCount.a': 2 }),
      );
      await assertFails(update('c', 'dm_a_b', { 'clearedAt.a': DEL() }));
      // Moving it to another time is not a removal (only request.time is
      // a valid clear).
      await assertFails(update('a', 'dm_a_b', { 'clearedAt.a': later }));
    });
  });

  describe('sending and reading still work after a clear', () => {
    it('DM: the other member sends, I send, I open it', async () => {
      await assertSucceeds(update('b', 'dm_a_b', dmClear('b')));
      let db = as('a');
      let batch = db.batch();
      batch.set(db.doc('conversations/dm_a_b/messages/m1'), {
        senderId: 'a',
        text: 'Back again',
        createdAt: ST(),
      });
      batch.update(db.doc('conversations/dm_a_b'), {
        lastMessage: 'Back again',
        lastMessageAt: ST(),
        lastSenderId: 'a',
        lastMessageId: 'm1',
        'readAt.a': ST(),
        'unreadCounts.a': 0,
        'unreadCounts.b': 1,
      });
      await assertSucceeds(batch.commit());
      db = as('b');
      batch = db.batch();
      batch.set(db.doc('conversations/dm_a_b/messages/m2'), {
        senderId: 'b',
        text: 'Hi',
        createdAt: ST(),
      });
      batch.update(db.doc('conversations/dm_a_b'), {
        lastMessage: 'Hi',
        lastMessageAt: ST(),
        lastSenderId: 'b',
        lastMessageId: 'm2',
        'readAt.b': ST(),
        'unreadCounts.b': 0,
        'unreadCounts.a': 1,
      });
      await assertSucceeds(batch.commit());
      await assertSucceeds(
        update('a', 'dm_a_b', { 'readAt.a': ST(), 'unreadCounts.a': 0 }),
      );
      // Messages remain readable by members (a view rule, not security).
      await assertSucceeds(as('b').doc('conversations/dm_a_b/messages/m0').get());
    });

    it('self chat: a new note after clearing', async () => {
      await assertSucceeds(update('a', 'dm_a_a', dmClear('a')));
      const db = as('a');
      const batch = db.batch();
      batch.set(db.doc('conversations/dm_a_a/messages/s1'), {
        senderId: 'a',
        text: 'Again',
        createdAt: ST(),
      });
      batch.update(db.doc('conversations/dm_a_a'), {
        lastMessage: 'Again',
        lastMessageAt: ST(),
        lastSenderId: 'a',
        lastMessageId: 's1',
        'readAt.a': ST(),
        'unreadCounts.a': 0,
      });
      await assertSucceeds(batch.commit());
    });

    it('group: a member sends and another reads after a clear', async () => {
      await assertSucceeds(update('a', 'g1', groupClear('a', 2)));
      const db = as('lead');
      const batch = db.batch();
      batch.set(db.doc('conversations/g1/messages/g2'), {
        senderId: 'lead',
        text: 'Third',
        createdAt: ST(),
      });
      batch.update(db.doc('conversations/g1'), {
        lastMessage: 'Third',
        lastMessageAt: ST(),
        lastSenderId: 'lead',
        lastMessageId: 'g2',
        messageCount: 3,
        'readCount.lead': 3,
      });
      await assertSucceeds(batch.commit());
      await assertSucceeds(update('b', 'g1', { 'readCount.b': 3 }));
      await assertSucceeds(update('a', 'g1', { 'readCount.a': 3 }));
    });

    it('the clearing member queries only newer messages', async () => {
      await assertSucceeds(update('a', 'dm_a_b', dmClear('a')));
      const snap = await assertSucceeds(
        as('a')
          .collection('conversations/dm_a_b/messages')
          .where('createdAt', '>', later)
          .orderBy('createdAt', 'desc')
          .limit(30)
          .get(),
      );
      expect(snap.size).toEqual(0);
    });
  });
});

// Minimal expect (the suite uses plain asserts elsewhere).
function expect(actual) {
  const assert = require('assert');
  return {
    toEqual: (expected) => assert.deepStrictEqual(normalize(actual), normalize(expected)),
  };
}

function normalize(v) {
  if (v && typeof v.toMillis === 'function') return { ts: v.toMillis() };
  if (Array.isArray(v)) return v.map(normalize);
  if (v && typeof v === 'object') {
    return Object.fromEntries(Object.entries(v).map(([k, x]) => [k, normalize(x)]));
  }
  return v;
}
