import { createHash, randomBytes } from 'node:crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import type { Firestore } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';

type Caller = { uid: string; idToken: string; emailVerified: boolean };
type VerifySession = (token: string) => Promise<{ uid: string; email_verified?: boolean; auth_time: number }>;

export const jobCollection = 'deletionJobs';
export const receiptCollection = 'deletionReceipts';
export const receiptLifetimeMs = 30 * 86400000;

export type DeletionJob = {
  receipt: string;
  phase: 'accepted' | 'cleaning' | 'identity-removal';
  checkpoint: string[];
  attempts: number;
  nextDueAt: Timestamp;
  leaseToken: string | null;
  leaseUntil: Timestamp | null;
};

export function receiptDigest(receipt: string) {
  return createHash('sha256').update(receipt).digest('hex');
}

function payload(input: unknown, keys: string[]): Record<string, unknown> {
  if (input == null || typeof input !== 'object' || Array.isArray(input) ||
      Object.keys(input).length !== keys.length ||
      !keys.every((key) => Object.hasOwn(input, key))) {
    throw new HttpsError('invalid-argument', 'Invalid deletion request.');
  }
  return input as Record<string, unknown>;
}

export function createDeletionRequests(db: Firestore, verify: VerifySession, now = Date.now) {
  return {
    async request(caller: Caller | null, input: unknown) {
      payload(input, []);
      if (!caller) throw new HttpsError('unauthenticated', 'Sign in to continue.');
      const denied = () => new HttpsError('permission-denied', 'Verified account required.');
      if (!caller.emailVerified || !caller.uid || caller.uid.includes('/')) throw denied();
      const job = db.collection(jobCollection).doc(caller.uid);
      return db.runTransaction(async (tx) => {
        const existing = await tx.get(job);
        let live: Awaited<ReturnType<VerifySession>>;
        try {
          live = await verify(caller.idToken);
        } catch {
          throw denied();
        }
        if (live.uid !== caller.uid || live.email_verified !== true) throw denied();
        const age = Math.floor(now() / 1000) - live.auth_time;
        if (!Number.isSafeInteger(live.auth_time) || age < 0 || age > 300) {
          throw new HttpsError('failed-precondition', 'Sign in again to continue.', {
            reason: 'recent_login',
          });
        }
        if (existing.exists) {
          return { receipt: (existing.data() as DeletionJob).receipt, status: 'pending' };
        }
        const receipt = randomBytes(32).toString('base64url');
        tx.create(job, {
          receipt, acceptedAt: FieldValue.serverTimestamp(), phase: 'accepted',
          checkpoint: [], attempts: 0, nextDueAt: Timestamp.fromMillis(now()),
          leaseToken: null, leaseUntil: null,
        });
        tx.create(db.collection(receiptCollection).doc(receiptDigest(receipt)), { status: 'pending' });
        return { receipt, status: 'pending' };
      });
    },

    async status(input: unknown) {
      const { receipt } = payload(input, ['receipt']);
      if (typeof receipt !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(receipt)) {
        throw new HttpsError('invalid-argument', 'Invalid status request.');
      }
      const record = (await db.collection(receiptCollection).doc(receiptDigest(receipt)).get()).data();
      if (record?.status === 'pending') return { status: 'pending' };
      if (record?.status === 'complete' && record.expiresAt instanceof Timestamp &&
          record.expiresAt.toMillis() > now()) return { status: 'complete' };
      throw new HttpsError('not-found', 'Status is unavailable.');
    },
  };
}
