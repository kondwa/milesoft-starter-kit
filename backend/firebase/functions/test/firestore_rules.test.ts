import assert from 'node:assert/strict';
import { test } from 'node:test';
import { account, auth, db, project } from './security_fixture';

test('rules permit only a verified owner document get while deletion is inactive', async (t) => {
  const owner = await account('rules-matrix-owner');
  t.after(() => auth.deleteUser(owner.uid));
  const other = await account('rules-matrix-other');
  t.after(() => auth.deleteUser(other.uid));
  const unverified = await account('rules-matrix-unverified', false);
  t.after(() => auth.deleteUser(unverified.uid));
  const paths = ['profiles/' + owner.uid, 'profiles/' + unverified.uid,
    'profiles/' + owner.uid + '/private/record', 'deletionJobs/' + owner.uid,
    'deletionReceipts/security-fixture', 'entitlements/' + owner.uid];
  t.after(async () => { await Promise.all(paths.map((path) => db.doc(path).delete())); });
  await Promise.all(paths.filter((_, index) => index !== 3)
    .map((path) => db.doc(path).set({ uid: path.split('/')[1], fixture: true })));

  async function request(path: string, method: string, token?: string, body?: unknown) {
    const response = await fetch(
      'http://127.0.0.1:8080/v1/projects/' + project + '/databases/(default)/documents/' + path,
      { method, signal: AbortSignal.timeout(30000), headers: {
        'content-type': 'application/json', ...(token && { authorization: 'Bearer ' + token }),
      }, ...(body != null && { body: JSON.stringify(body) }) },
    );
    await response.body?.cancel();
    return response.status;
  }

  assert.equal(await request(paths[0], 'GET', owner.idToken), 200);
  await db.doc(paths[0]).update({ uid: other.uid });
  assert.equal(await request(paths[0], 'GET', owner.idToken), 403);
  await db.doc(paths[0]).update({ uid: owner.uid });
  assert.equal(await request(paths[0], 'GET'), 403);
  assert.equal(await request(paths[0], 'GET', other.idToken), 403);
  assert.equal(await request(paths[1], 'GET', unverified.idToken), 403);
  assert.equal(await request('profiles/' + other.uid, 'GET', other.idToken), 404);
  assert.equal(await request('profiles', 'GET', owner.idToken), 403);
  for (const path of paths.slice(2)) {
    assert.equal(await request(path, 'GET', owner.idToken), 403);
  }
  const patch = { fields: { role: { stringValue: 'fixture' } } };
  assert.equal(await request(paths[0], 'PATCH', owner.idToken, patch), 403);
  assert.equal(await request(paths[0], 'DELETE', owner.idToken), 403);
  assert.equal(await request('profiles/' + other.uid, 'PATCH', other.idToken, patch), 403);
  await db.doc(paths[3]).set({ phase: 'accepted' });
  assert.equal(await request(paths[0], 'GET', owner.idToken), 403);
  assert.equal(await request(paths[0], 'PATCH', owner.idToken, patch), 403);
});
