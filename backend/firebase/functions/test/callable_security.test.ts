import assert from 'node:assert/strict';
import { test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { createProfileHandlers } from '../src/profile';
import { receiptDigest } from '../src/deletion_request';
import { createStatusThrottle } from '../src/status_throttle';
import { account, auth, callable, db } from './security_fixture';

test('status admission has a finite per-instance budget that resets after one minute', () => {
  let now = 1_000;
  const admit = createStatusThrottle(() => now);
  for (let i = 0; i < 120; i++) admit();
  assert.throws(admit, { code: 'resource-exhausted' });
  now += 59_999;
  assert.throws(admit, { code: 'resource-exhausted' });
  now++;
  assert.doesNotThrow(admit);
});

test('callables enforce payload allowlists and the pending guard independently of rules', async (t) => {
  const owner = await account('callable-security-owner');
  t.after(() => auth.deleteUser(owner.uid));
  const profile = db.doc('profiles/' + owner.uid);
  const guard = db.doc('deletionJobs/' + owner.uid);
  t.after(async () => { await Promise.all([profile.delete(), guard.delete()]); });

  assert.equal((await callable('ensureProfile', {})).error?.status, 'UNAUTHENTICATED');
  assert.ok((await callable('ensureProfile', {}, owner.idToken)).result);
  for (const data of [[], { uid: 'other' }, { expectedRevision: 0, role: 'fixture' },
    { expectedRevision: 0, displayName: 42 }, { expectedRevision: 0, theme: 'unknown' }]) {
    assert.equal((await callable('updateProfile', data, owner.idToken)).error?.status,
      'INVALID_ARGUMENT');
  }
  assert.equal((await profile.get()).get('revision'), 0);
  assert.equal((await callable('requestAccountDeletion', { uid: 'other' }, owner.idToken)).error?.status,
    'INVALID_ARGUMENT');
  const first = await callable('requestAccountDeletion', {}, owner.idToken);
  const receipt = first.result?.receipt;
  assert.ok(receipt);
  t.after(() => db.doc('deletionReceipts/' + receiptDigest(receipt)).delete());
  assert.deepEqual(await callable('requestAccountDeletion', {}, owner.idToken), first);
  assert.equal((await callable('updateProfile', { expectedRevision: 0, theme: 'dark' },
    owner.idToken)).error?.details?.reason, 'pending_deletion');
  assert.deepEqual((await callable('deletionStatus', { receipt })).result, { status: 'pending' });
  assert.equal((await callable('deletionStatus', { receipt, uid: owner.uid })).error?.status,
    'INVALID_ARGUMENT');
  assert.equal((await callable('deletionStatus', { receipt: 'x'.repeat(43) })).error?.status,
    'NOT_FOUND');
});

test('Firebase Auth project binding rejects a session issued for another project', async (t) => {
  const owner = await account('callable-security-project');
  t.after(() => auth.deleteUser(owner.uid));
  const foreign = initializeApp({ projectId: 'demo-milesoft-other' }, 'foreign-verifier');
  t.after(() => deleteApp(foreign));
  const verify = (token: string) => getAuth(foreign).verifyIdToken(token, true);
  await assert.rejects(verify(owner.idToken), { code: 'auth/argument-error' });
  const handlers = createProfileHandlers(db, verify);
  await assert.rejects(handlers.ensure({ ...owner, emailVerified: true }, {}),
    { code: 'permission-denied' });
  assert.equal((await db.doc('profiles/' + owner.uid).get()).exists, false);
});
