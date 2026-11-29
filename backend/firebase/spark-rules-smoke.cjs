const assert = require('node:assert/strict');
const { test } = require('node:test');
const { account, auth, db, project } = require('./functions/build/test/security_fixture');

test('Spark rules allow only verified, revisioned owner profile writes', async (t) => {
  const owner = await account('spark-owner');
  const other = await account('spark-other');
  const unverified = await account('spark-unverified', false);
  const root = 'projects/' + project + '/databases/(default)/documents';
  const profile = root + '/profiles/' + owner.uid;
  t.after(async () => {
    await Promise.all([
      db.doc('profiles/' + owner.uid).delete(),
      db.doc('deletionJobs/' + owner.uid).delete(),
    ]);
    await Promise.all([owner, other, unverified].map(({ uid }) => auth.deleteUser(uid)));
  });

  async function send(path, method, token, body) {
    const response = await fetch('http://127.0.0.1:8080/v1/' + path, {
      method, signal: AbortSignal.timeout(30000),
      headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}) },
      ...(body ? { body: JSON.stringify(body) } : {}),
    });
    await response.body?.cancel();
    return response.status;
  }
  const create = (uid, extra = {}, transforms = ['createdAt', 'updatedAt']) => ({
    update: { name: root + '/profiles/' + uid, fields: {
      uid: { stringValue: uid }, schemaVersion: { integerValue: '1' },
      displayName: { stringValue: '' }, theme: { stringValue: 'system' },
      revision: { integerValue: '0' }, ...extra,
    } },
    currentDocument: { exists: false },
    updateTransforms: transforms.map((fieldPath) => ({ fieldPath, setToServerValue: 'REQUEST_TIME' })),
  });
  const edit = (revision, extra = {}) => {
    const fields = { displayName: { stringValue: 'QA profile' }, revision: { integerValue: String(revision) }, ...extra };
    return {
      update: { name: profile, fields },
      updateMask: { fieldPaths: Object.keys(fields) },
      currentDocument: { exists: true },
      updateTransforms: [{ fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' }],
    };
  };
  const commit = (token, write) => send(root + ':commit', 'POST', token, { writes: [write] });

  assert.equal(await send(profile, 'GET', owner.idToken), 404);
  assert.equal(await commit(undefined, create(owner.uid)), 403);
  assert.equal(await commit(other.idToken, create(owner.uid)), 403);
  assert.equal(await commit(unverified.idToken, create(unverified.uid)), 403);
  assert.equal(await commit(owner.idToken, create(owner.uid, { role: { stringValue: 'admin' } })), 403);
  assert.equal(await commit(owner.idToken, create(owner.uid, { createdAt: { timestampValue: '2000-01-01T00:00:00Z' } }, ['updatedAt'])), 403);
  assert.equal(await commit(owner.idToken, create(owner.uid)), 200);
  assert.equal(await send(profile, 'GET', other.idToken), 403);
  assert.equal(await send(root + '/profiles', 'GET', owner.idToken), 403);
  assert.equal(await commit(owner.idToken, edit(2)), 403);
  assert.equal(await commit(owner.idToken, edit(1, { uid: { stringValue: other.uid } })), 403);
  assert.equal(await commit(owner.idToken, edit(1, { theme: { stringValue: 'invalid' } })), 403);
  assert.equal(await commit(owner.idToken, edit(1, { displayName: { stringValue: ' padded ' } })), 403);
  assert.equal(await commit(owner.idToken, edit(1)), 200);
  assert.equal(await commit(owner.idToken, edit(1)), 403);
  assert.equal(await send(profile, 'DELETE', owner.idToken), 403);
  const saved = (await db.doc('profiles/' + owner.uid).get()).data();
  assert.equal(saved.revision, 1);
  assert.equal(saved.displayName, 'QA profile');
  assert.ok(saved.updatedAt.toMillis() >= saved.createdAt.toMillis());
  await db.doc('deletionJobs/' + owner.uid).set({ phase: 'manual-cleanup' });
  assert.equal(await send(profile, 'GET', owner.idToken), 403);
  assert.equal(await commit(owner.idToken, edit(2)), 403);
});
