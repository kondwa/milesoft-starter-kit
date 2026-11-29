import assert from 'node:assert/strict';
import { after, test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { createDeletionRequests } from '../src/deletion_request';
import { createProfileHandlers } from '../src/profile';

if (process.env.GCLOUD_PROJECT !== 'demo-milesoft-app-kit' ||
    process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
  throw new Error('Isolated Firestore emulator required.');
}
const app = initializeApp({ projectId: 'demo-milesoft-app-kit' });
const db = getFirestore(app);
after(async () => { await db.terminate(); await deleteApp(app); });

test('request enforces ownership and freshness, claims once, and blocks profile writes', async () => {
  const caller = { uid: 'deletion-request-test', idToken: 'fixture', emailVerified: true };
  let age = 301;
  const now = () => 1800000000000;
  const verify = async () => ({
    uid: caller.uid, email_verified: true, auth_time: now() / 1000 - age,
  });
  const service = createDeletionRequests(db, verify, now);
  await assert.rejects(service.request(null, {}), { code: 'unauthenticated' });
  await assert.rejects(service.request(caller, { uid: 'other' }), { code: 'invalid-argument' });
  await assert.rejects(service.request({ ...caller, uid: 'other' }, {}), { code: 'permission-denied' });
  await assert.rejects(service.request(caller, {}), { code: 'failed-precondition' });
  age = 300;
  const [first, second] = await Promise.all([service.request(caller, {}), service.request(caller, {})]);
  assert.deepEqual(first, second);
  assert.deepEqual(await service.status({ receipt: first.receipt }), { status: 'pending' });
  await assert.rejects(service.status({ receipt: 'x'.repeat(43) }), { code: 'not-found' });
  await assert.rejects(createProfileHandlers(db, verify).ensure(caller, {}), { code: 'failed-precondition' });
});
