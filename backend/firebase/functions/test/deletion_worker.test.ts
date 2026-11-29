import assert from 'node:assert/strict';
import { after, test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { createDeletionRequests, receiptDigest } from '../src/deletion_request';
import { createDeletionWorker } from '../src/deletion_worker';
import { createProfileHandlers } from '../src/profile';

if (process.env.GCLOUD_PROJECT !== 'demo-milesoft-app-kit' ||
    process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080') {
  throw new Error('Isolated Firestore emulator required.');
}
const app = initializeApp({ projectId: 'demo-milesoft-app-kit' });
const db = getFirestore(app);
after(async () => { await db.terminate(); await deleteApp(app); });

test('retries a partial cleanup, removes identity last and expires a redacted receipt', async () => {
  const caller = { uid: 'deletion-worker-test', idToken: 'fixture', emailVerified: true };
  let time = 1700000000000;
  const now = () => time;
  let removed = false;
  const verify = async () => {
    if (removed) throw new Error('missing account');
    return { uid: caller.uid, email_verified: true, auth_time: now() / 1000 };
  };
  const profiles = createProfileHandlers(db, verify);
  await profiles.ensure(caller, {});
  const requests = createDeletionRequests(db, verify, now);
  const { receipt } = await requests.request(caller, {});
  const steps: string[] = [];
  let failed = false;
  const worker = createDeletionWorker(db, async (uid) => {
    assert.equal(uid, caller.uid);
    assert.equal((await db.doc('profiles/' + uid).get()).exists, false);
    removed = true;
    throw { code: 'auth/user-not-found' };
  }, [
    { id: 'first', run: async () => { steps.push('first'); } },
    { id: 'second', run: async () => {
      steps.push('second');
      if (!failed) { failed = true; throw new Error('synthetic failure'); }
    } },
  ], now);
  await worker.run();
  assert.equal(removed, false);
  assert.deepEqual(await requests.status({ receipt }), { status: 'pending' });
  time += 3600000;
  await worker.run();
  assert.deepEqual(steps, ['first', 'second', 'second']);
  assert.equal(removed, true);
  assert.deepEqual(await requests.status({ receipt }), { status: 'complete' });
  assert.equal((await db.doc('deletionJobs/' + caller.uid).get()).exists, false);
  const statusRecord = db.doc('deletionReceipts/' + receiptDigest(receipt));
  assert.deepEqual(Object.keys((await statusRecord.get()).data()!).sort(),
    ['completedAt', 'expiresAt', 'status']);
  await assert.rejects(profiles.ensure(caller, {}), { code: 'permission-denied' });
  time += 30 * 86400000;
  await assert.rejects(requests.status({ receipt }), { code: 'not-found' });
  await worker.run();
  assert.equal((await statusRecord.get()).exists, false);
});

test('expired lease allows recovery and fences a stale cleanup worker', async () => {
  const caller = { uid: 'deletion-overlap-test', idToken: 'fixture', emailVerified: true };
  let time = 1700000000000;
  const now = () => time;
  const requests = createDeletionRequests(db, async () => ({
    uid: caller.uid, email_verified: true, auth_time: now() / 1000,
  }), now);
  const { receipt } = await requests.request(caller, {});
  let removalCount = 0;
  let handlerCount = 0;
  let markEntered!: () => void;
  let release!: () => void;
  const entered = new Promise<void>((resolve) => { markEntered = resolve; });
  const released = new Promise<void>((resolve) => { release = resolve; });
  const worker = createDeletionWorker(db, async () => { removalCount++; }, [
    { id: 'overlap', run: async () => {
      if (++handlerCount !== 1) return;
      markEntered();
      await released;
    } },
  ], now);
  const first = worker.run();
  await Promise.race([entered, first.then(() => { throw new Error('No handler'); })]);
  try {
    await worker.run();
    assert.equal(handlerCount, 1);
    time += 5 * 60_000;
    await worker.run();
    assert.equal(handlerCount, 2);
    assert.equal(removalCount, 1);
  } finally {
    release();
    await first;
  }
  assert.equal(removalCount, 1);
  assert.deepEqual(await requests.status({ receipt }), { status: 'complete' });
});
