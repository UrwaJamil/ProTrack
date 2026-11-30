// Profile photo: users/{uid}.photoB64 (a ≤ 20,000-char JPEG base64,
// starts with "/9j/"). Only the owner writes it, in a write that changes
// nothing else; removing deletes the field; never set at signup.
const {
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const { createEnv, FieldValue, Timestamp } = require('./helpers');

const past = Timestamp.fromDate(new Date(2026, 0, 10));

/** A valid-looking JPEG base64 of exactly [length] characters. */
function jpegB64(length) {
  const body = 'A'.repeat(length - 4 - 2);
  return `/9j/${body}==`;
}

function profile(uid, overrides = {}) {
  return {
    name: uid.toUpperCase(),
    email: `${uid}@example.com`,
    emailLower: `${uid}@example.com`,
    defaultRole: 'member',
    skillTags: [],
    createdAt: past,
    ...overrides,
  };
}

describe('users photo rules (photoB64)', () => {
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
      await db.doc('users/a').set(profile('a'));
      await db.doc('users/b').set(profile('b', { photoB64: jpegB64(100) }));
    });
  });

  const me = (uid) => env.authenticatedContext(uid).firestore();

  it('I set my own photo, and remove it (field deleted)', async () => {
    await assertSucceeds(me('a').doc('users/a').update({ photoB64: jpegB64(8000) }));
    await assertSucceeds(
      me('a').doc('users/a').update({ photoB64: FieldValue.delete() }),
    );
    let data;
    await env.withSecurityRulesDisabled(async (ctx) => {
      data = (await ctx.firestore().doc('users/a').get()).data();
    });
    if ('photoB64' in data) throw new Error('photoB64 not deleted');
  });

  it("another user's photo is rejected (set or remove)", async () => {
    await assertFails(me('a').doc('users/b').update({ photoB64: jpegB64(100) }));
    await assertFails(
      me('a').doc('users/b').update({ photoB64: FieldValue.delete() }),
    );
  });

  it('exactly 20,000 characters is accepted; 20,001 is rejected', async () => {
    const max = jpegB64(20000);
    if (max.length !== 20000) throw new Error(`length ${max.length}`);
    await assertSucceeds(me('a').doc('users/a').update({ photoB64: max }));
    const over = jpegB64(20001);
    if (over.length !== 20001) throw new Error(`length ${over.length}`);
    await assertFails(me('a').doc('users/a').update({ photoB64: over }));
  });

  it('wrong type or content is rejected', async () => {
    const ref = me('a').doc('users/a');
    await assertFails(ref.update({ photoB64: 12345 }));
    await assertFails(ref.update({ photoB64: '' }));
    await assertFails(ref.update({ photoB64: '/9j/not base64!' }));
    // PNG (starts "iVBOR"), not a JPEG.
    await assertFails(ref.update({ photoB64: `iVBOR${'A'.repeat(100)}` }));
    await assertFails(ref.update({ photoB64: { b64: jpegB64(100) } }));
  });

  it('other fields cannot change in the same write as the photo', async () => {
    const ref = me('a').doc('users/a');
    await assertFails(ref.update({ photoB64: jpegB64(100), name: 'New' }));
    await assertFails(
      ref.update({ photoB64: jpegB64(100), skillTags: ['Flutter'] }),
    );
    // Removing b's photo (b has one) together with a name change.
    await assertFails(
      me('b').doc('users/b').update({ photoB64: FieldValue.delete(), name: 'New' }),
    );
  });

  it('other own-profile edits still work (no photo involved)', async () => {
    const ref = me('a').doc('users/a');
    await assertSucceeds(ref.update({ name: 'Ada' }));
    await assertSucceeds(ref.update({ skillTags: ['Flutter'] }));
    await assertSucceeds(ref.update({ emailLower: 'a@example.com' }));
    // b (who has a photo) edits their name: the photo is untouched.
    await assertSucceeds(me('b').doc('users/b').update({ name: 'Bea' }));
  });

  it('signup with a photo is rejected; without one it works', async () => {
    await assertFails(
      me('c').doc('users/c').set(profile('c', { photoB64: jpegB64(100) })),
    );
    await assertSucceeds(me('c').doc('users/c').set(profile('c')));
  });

  it('anyone signed in reads a profile with its photo', async () => {
    await assertSucceeds(me('a').doc('users/b').get());
  });
});
