import assert from 'node:assert/strict';
import { after, test } from 'node:test';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createProfileHandlers } from '../src/profile';
import { createDeletionWorker } from '../src/deletion_worker';

const project = 'demo-milesoft-app-kit';
const authOrigin = 'http://127.0.0.1:9099';
const functionsOrigin = 'http://127.0.0.1:5001';
if (
  process.env.GCLOUD_PROJECT !== project ||
  process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099' ||
  process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8080'
) {
  throw new Error('Run the profile suite inside the isolated demo emulators.');
}

const app = initializeApp({ projectId: project });
const auth = getAuth(app);
const db = getFirestore(app);
after(async () => {
  await db.terminate();
  await deleteApp(app);
});

type Session = { localId: string; idToken: string };
type Reply = {
  result?: {
    uid: string;
    schemaVersion: number;
    displayName: string;
    theme: string;
    createdAt: string;
    updatedAt: string;
    revision: number;
  };
  error?: { status: string; details?: { reason: string } };
};

async function account(name: string, verified = true): Promise<Session> {
  const email = `${name}@example.test`;
  const password = 'synthetic-password';
  const user = await auth.createUser({ email, password, emailVerified: verified });
  const response = await fetch(
    `${authOrigin}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake-api-key`,
    {
      signal: AbortSignal.timeout(30000),
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  );
  assert.equal(response.status, 200);
  const session = await response.json() as Session;
  assert.equal(session.localId, user.uid);
  return session;
}

async function call<T = NonNullable<Reply['result']>>(name: string, data: unknown, session?: Session):
Promise<{ result?: T; error?: Reply['error'] }> {
  const response = await fetch(`${functionsOrigin}/${project}/us-central1/${name}`, {
    signal: AbortSignal.timeout(30000),
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      ...(session && { authorization: `Bearer ${session.idToken}` }),
    },
    body: JSON.stringify({ data }),
  });
  return await response.json() as { result?: T; error?: Reply['error'] };
}

test('real deletion callables accept an authenticated owner and keep anonymous completion status', async () => {
  const owner = await account('lifecycle-owner');
  const other = await account('lifecycle-other');
  assert.equal((await call('requestAccountDeletion', {})).error?.status, 'UNAUTHENTICATED');
  assert.equal((await call('requestAccountDeletion', { uid: owner.localId }, other)).error?.status,
    'INVALID_ARGUMENT');
  assert.ok((await call('ensureProfile', {}, owner)).result);
  const caller = { uid: owner.localId, emailVerified: true, idToken: owner.idToken };
  let entered!: () => void;
  let release!: () => void;
  const atAuthCheck = new Promise<void>((resolve) => { entered = resolve; });
  const proceed = new Promise<void>((resolve) => { release = resolve; });
  const racing = createProfileHandlers(db, async (token) => {
    entered();
    await proceed;
    return auth.verifyIdToken(token, true);
  });
  const write = Promise.allSettled([racing.update(caller, { expectedRevision: 0, theme: 'dark' })]);
  await Promise.race([atAuthCheck, write.then(() => { throw new Error('No Auth check'); })]);
  const accepting = call<{ receipt: string; status: string }>('requestAccountDeletion', {}, owner);
  release();
  const accepted = await accepting;
  assert.equal(accepted.result?.status, 'pending');
  const receipt = accepted.result?.receipt;
  assert.ok(receipt);
  assert.deepEqual((await call('deletionStatus', { receipt })).result, { status: 'pending' });
  await createDeletionWorker(db, (uid) => auth.deleteUser(uid)).run();
  await write;
  assert.deepEqual((await call('deletionStatus', { receipt })).result, { status: 'complete' });
  await assert.rejects(auth.getUser(owner.localId), { code: 'auth/user-not-found' });
  assert.ok(['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes(
    (await call('ensureProfile', {}, owner)).error?.status ?? ''));
  assert.equal((await db.doc('profiles/' + owner.localId).get()).exists, false);
  assert.equal((await auth.getUser(other.localId)).uid, other.localId);
});

test('concurrent ensure provisions one stable owner profile and updates reject stale revisions', async () => {
  const owner = await account('profile-owner');
  const [first, second] = await Promise.all([
    call('ensureProfile', {}, owner),
    call('ensureProfile', {}, owner),
  ]);
  assert.ok(first.result);
  assert.deepEqual(second, first);
  assert.equal(first.result.uid, owner.localId);
  assert.equal(first.result.schemaVersion, 1);
  assert.equal(first.result.displayName, '');
  assert.equal(first.result.theme, 'system');
  assert.equal(first.result.revision, 0);
  assert.equal(first.result.createdAt, first.result.updatedAt);

  const results = await Promise.all([
    call('updateProfile', { expectedRevision: 0, displayName: '  Demo  ', theme: 'dark' }, owner),
    call('updateProfile', { expectedRevision: 0, displayName: '  Demo  ', theme: 'dark' }, owner),
  ]);
  const saved = results.find((reply) => reply.result)?.result;
  assert.ok(saved);
  assert.equal(saved.displayName, 'Demo');
  assert.equal(saved.theme, 'dark');
  assert.equal(saved.revision, 1);
  assert.equal(saved.createdAt, first.result.createdAt);
  assert.ok(Date.parse(saved.updatedAt) >= Date.parse(saved.createdAt));
  assert.equal(results.find((reply) => reply.error)?.error?.details?.reason, 'conflict');
});

test('rejects unverified, unauthenticated and privileged payloads', async () => {
  const owner = await account('validation-owner');
  const unverified = await account('unverified', false);
  assert.equal((await call('ensureProfile', {})).error?.status, 'UNAUTHENTICATED');
  assert.equal((await call('ensureProfile', {}, unverified)).error?.status, 'PERMISSION_DENIED');
  assert.equal((await call('ensureProfile', { uid: unverified.localId }, owner)).error?.status, 'INVALID_ARGUMENT');
  assert.ok((await call('ensureProfile', {}, owner)).result);
  for (const fields of [
    { uid: unverified.localId }, { role: 'admin' }, { entitlements: [] },
    { updatedAt: 'forged' }, { theme: 'unsupported' }, { displayName: ' ' },
    { extensions: { other: true } },
  ]) {
    assert.equal(
      (await call('updateProfile', { expectedRevision: 0, ...fields }, owner)).error?.status,
      'INVALID_ARGUMENT',
    );
  }
  assert.equal((await db.doc(`profiles/${owner.localId}`).get()).get('revision'), 0);
});

test('the deletion guard precedes the live account check and stale accounts cannot provision', async () => {
  const removed = await account('removed');
  const guard = db.doc(`deletionJobs/${removed.localId}`);
  await guard.set({ phase: 'accepted' });
  let checks = 0;
  const handlers = createProfileHandlers(db, async () => {
    checks++;
    throw new Error('Live Auth must not be queried for pending deletion.');
  });
  await assert.rejects(
    handlers.ensure({ uid: removed.localId, emailVerified: true, idToken: removed.idToken }, {}),
    { code: 'failed-precondition' },
  );
  assert.equal(checks, 0);
  assert.equal(
    (await call('ensureProfile', {}, removed)).error?.details?.reason, 'pending_deletion',
  );
  await auth.deleteUser(removed.localId);
  await guard.delete();
  assert.ok(['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes((await call('ensureProfile', {}, removed)).error?.status ?? ''));
  assert.equal((await db.doc(`profiles/${removed.localId}`).get()).exists, false);

  const disabled = await account('disabled');
  await auth.updateUser(disabled.localId, { disabled: true });
  assert.ok(['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes((await call('ensureProfile', {}, disabled)).error?.status ?? ''));

  const revoked = await account('revoked');
  await new Promise((resolve) => setTimeout(resolve, 1100));
  await auth.revokeRefreshTokens(revoked.localId);
  assert.ok(['PERMISSION_DENIED', 'UNAUTHENTICATED'].includes((await call('ensureProfile', {}, revoked)).error?.status ?? ''));
});

test('profile documents allow verified owner gets and deny other client access', async () => {
  const owner = await account('rules-owner');
  const other = await account('rules-other');
  assert.ok((await call('ensureProfile', {}, owner)).result);
  const url = `http://127.0.0.1:8080/v1/projects/${project}/databases/(default)/documents/profiles/${owner.localId}`;
  const headers = (session: Session) => ({
    authorization: `Bearer ${session.idToken}`,
    'content-type': 'application/json',
  });
  assert.equal((await fetch(url, { headers: headers(owner) })).status, 200);
  assert.equal((await fetch(url, { headers: headers(other) })).status, 403);
  assert.equal((await fetch(url)).status, 403);
  assert.equal((await fetch(url, {
    method: 'PATCH',
    headers: headers(owner),
    body: JSON.stringify({ fields: { theme: { stringValue: 'dark' } } }),
  })).status, 403);
});

test('parallel handler transactions coalesce provisioning and reject a competing edit', async () => {
  const owner = await account('transaction-owner');
  const caller = { uid: owner.localId, emailVerified: true, idToken: owner.idToken };
  const handlers = createProfileHandlers(db, (token) => auth.verifyIdToken(token, true));
  const [first, second] = await Promise.all([
    handlers.ensure(caller, {}),
    handlers.ensure(caller, {}),
  ]);
  assert.deepEqual(second, first);
  const edits = await Promise.allSettled([
    handlers.update(caller, { expectedRevision: 0, theme: 'dark' }),
    handlers.update(caller, { expectedRevision: 0, theme: 'light' }),
  ]);
  assert.equal(edits.filter((result) => result.status === 'fulfilled').length, 1);
  const loser = edits.find((result) => result.status === 'rejected');
  assert.equal(loser?.reason?.code, 'aborted');
  assert.equal((await db.doc(`profiles/${owner.localId}`).get()).get('revision'), 1);
});
