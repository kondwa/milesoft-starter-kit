import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import type { Firestore, Transaction, DocumentReference } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';

type Caller = { uid: string; emailVerified: boolean; idToken: string };
type VerifySession = (idToken: string) => Promise<{ uid: string; email_verified?: boolean }>;
type Theme = 'light' | 'dark' | 'system';
type Edit = { expectedRevision: number; displayName?: string; theme?: Theme };

function invalid(): never {
  throw new HttpsError('invalid-argument', 'Invalid profile request.');
}

function object(value: unknown): Record<string, unknown> {
  if (!value || typeof value !== 'object' || Array.isArray(value)) invalid();
  return value as Record<string, unknown>;
}

function isTheme(value: unknown): value is Theme {
  return value === 'light' || value === 'dark' || value === 'system';
}

function edit(input: unknown): Edit {
  const data = object(input);
  if (Object.keys(data).some((key) => !['expectedRevision', 'displayName', 'theme'].includes(key))) {
    invalid();
  }
  const { expectedRevision, theme } = data;
  if (typeof expectedRevision !== 'number' || !Number.isSafeInteger(expectedRevision) || expectedRevision < 0) {
    invalid();
  }
  const result: Edit = { expectedRevision };
  if ('displayName' in data) {
    if (typeof data.displayName !== 'string') invalid();
    const name = data.displayName.trim();
    if (!name || [...name].length > 80) invalid();
    result.displayName = name;
  }
  if ('theme' in data) {
    if (!isTheme(theme)) invalid();
    result.theme = theme;
  }
  if (!('displayName' in result) && !('theme' in result)) invalid();
  return result;
}

function serialize(data: Record<string, unknown> | undefined, uid: string) {
  if (!data) throw new HttpsError('not-found', 'Profile is unavailable.');
  const { schemaVersion, displayName, theme, createdAt, updatedAt, revision } = data;
  if (
    data.uid !== uid || schemaVersion !== 1 || typeof displayName !== 'string' ||
    !isTheme(theme) || !(createdAt instanceof Timestamp) || !(updatedAt instanceof Timestamp) ||
    typeof revision !== 'number' || !Number.isSafeInteger(revision) || revision < 0
  ) {
    throw new HttpsError('failed-precondition', 'Profile is unavailable.');
  }
  return {
    uid, schemaVersion, displayName, theme, revision,
    createdAt: createdAt.toDate().toISOString(),
    updatedAt: updatedAt.toDate().toISOString(),
  };
}

export function createProfileHandlers(db: Firestore, verifySession: VerifySession) {
  async function mutate(
    caller: Caller | null,
    apply: (transaction: Transaction, profile: DocumentReference) => Promise<void>,
  ) {
    if (!caller) throw new HttpsError('unauthenticated', 'Sign in to continue.');
    if (!caller.emailVerified || !caller.uid || caller.uid.includes('/')) {
      throw new HttpsError('permission-denied', 'Verified account required.');
    }
    const profile = db.collection('profiles').doc(caller.uid);
    const deletion = db.collection('deletionJobs').doc(caller.uid);
    await db.runTransaction(async (transaction) => {
      // Read the guard before checking Auth. Keep both checks inside every
      // attempt so a deletion race cannot reopen an account after cleanup.
      if ((await transaction.get(deletion)).exists) {
        throw new HttpsError('failed-precondition', 'Profile is unavailable.', {
          reason: 'pending_deletion',
        });
      }
      let live: Awaited<ReturnType<VerifySession>>;
      try {
        live = await verifySession(caller.idToken);
      } catch {
        throw new HttpsError('permission-denied', 'Session could not be verified.');
      }
      if (live.uid !== caller.uid || live.email_verified !== true) {
        throw new HttpsError('permission-denied', 'Verified account required.');
      }
      await apply(transaction, profile);
    });
    return serialize((await profile.get()).data(), caller.uid);
  }

  return {
    ensure(caller: Caller | null, input: unknown) {
      if (Object.keys(object(input)).length !== 0) invalid();
      return mutate(caller, async (transaction, profile) => {
        if ((await transaction.get(profile)).exists) return;
        transaction.create(profile, {
          uid: profile.id,
          schemaVersion: 1,
          displayName: '',
          theme: 'system',
          createdAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
          revision: 0,
        });
      });
    },
    update(caller: Caller | null, input: unknown) {
      const { expectedRevision, ...fields } = edit(input);
      return mutate(caller, async (transaction, profile) => {
        const current = serialize((await transaction.get(profile)).data(), profile.id);
        if (current.revision !== expectedRevision) {
          throw new HttpsError('aborted', 'Refresh the profile before retrying.', {
            reason: 'conflict',
          });
        }
        transaction.update(profile, {
          ...fields,
          updatedAt: FieldValue.serverTimestamp(),
          revision: current.revision + 1,
        });
      });
    },
  };
}
