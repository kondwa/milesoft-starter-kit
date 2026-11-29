import assert from 'node:assert/strict';
import { after } from 'node:test';
import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

export const project = 'demo-milesoft-app-kit';
assert.equal(process.env.GCLOUD_PROJECT, project);
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, '127.0.0.1:9099');
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8080');

const app = initializeApp({ projectId: project });
export const auth = getAuth(app);
export const db = getFirestore(app);
after(async () => { await db.terminate(); await deleteApp(app); });

export async function account(uid: string, emailVerified = true) {
  const email = uid + '@example.test';
  const password = 'synthetic-credential';
  await auth.createUser({ uid, email, emailVerified, password });
  const response = await fetch(
    'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo',
    {
      method: 'POST', signal: AbortSignal.timeout(30000),
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }),
    },
  );
  assert.equal(response.status, 200);
  const { idToken } = await response.json() as { idToken: string };
  return { uid, idToken };
}

export async function callable(name: string, data: unknown, token?: string) {
  const response = await fetch('http://127.0.0.1:5001/' + project + '/us-central1/' + name, {
    method: 'POST', signal: AbortSignal.timeout(30000),
    headers: {
      'content-type': 'application/json',
      ...(token && { authorization: 'Bearer ' + token }),
    },
    body: JSON.stringify({ data }),
  });
  return await response.json() as {
    result?: { receipt?: string; status?: string };
    error?: { status: string; details?: { reason: string } };
  };
}
