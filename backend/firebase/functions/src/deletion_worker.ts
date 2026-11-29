import { randomUUID } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import type { DocumentReference, Firestore } from 'firebase-admin/firestore';
import {
  jobCollection, receiptCollection, receiptDigest, receiptLifetimeMs,
} from './deletion_request';
import type { DeletionJob } from './deletion_request';

type CleanupHandler = { id: string; run(uid: string): Promise<void> };
const leaseMs = 5 * 60_000;
const batchSize = 20;

export function createDeletionWorker(
  db: Firestore,
  removeIdentity: (uid: string) => Promise<void>,
  productHandlers: readonly CleanupHandler[] = [],
  now = Date.now,
  report: (event: 'retry' | 'completed') => void = () => {},
) {
  const cleanup: CleanupHandler[] = [
    ...productHandlers,
    { id: 'profile', run: async (uid) => { await db.doc('profiles/' + uid).delete(); } },
  ];
  if (new Set(cleanup.map(({ id }) => id)).size !== cleanup.length ||
      cleanup.some(({ id }) => !id)) throw new Error('Cleanup steps need distinct stable IDs.');

  async function process(ref: DocumentReference) {
    const token = randomUUID();
    const job = await db.runTransaction(async (tx) => {
      const data = (await tx.get(ref)).data() as DeletionJob | undefined;
      const time = now();
      if (!data || data.nextDueAt.toMillis() > time ||
          (data.leaseUntil && data.leaseUntil.toMillis() > time)) return null;
      const until = Timestamp.fromMillis(time + leaseMs);
      tx.update(ref, {
        leaseToken: token, leaseUntil: until, nextDueAt: until, attempts: data.attempts + 1,
      });
      return data;
    });
    if (!job) return;

    const fence = (apply: (tx: FirebaseFirestore.Transaction) => void) =>
      db.runTransaction(async (tx) => {
        const data = (await tx.get(ref)).data() as DeletionJob | undefined;
        if (data?.leaseToken !== token || !data.leaseUntil ||
            data.leaseUntil.toMillis() <= now()) return false;
        apply(tx);
        return true;
      });

    try {
      if (job.phase !== 'identity-removal') {
        if (!await fence((tx) => { tx.update(ref, { phase: 'cleaning' }); })) return;
        const checkpoint = [...job.checkpoint];
        for (const handler of cleanup) {
          if (checkpoint.includes(handler.id)) continue;
          if (!await fence(() => {})) return;
          await handler.run(ref.id);
          checkpoint.push(handler.id);
          if (!await fence((tx) => { tx.update(ref, { checkpoint }); })) return;
        }
        if (!await fence((tx) => { tx.update(ref, { phase: 'identity-removal' }); })) return;
      }
      if (!await fence(() => {})) return;
      try {
        await removeIdentity(ref.id);
      } catch (error) {
        if (!(error && typeof error === 'object' && 'code' in error &&
            error.code === 'auth/user-not-found')) throw error;
      }
      if (await fence((tx) => {
        const time = now();
        tx.set(db.collection(receiptCollection).doc(receiptDigest(job.receipt)), {
          status: 'complete', completedAt: Timestamp.fromMillis(time),
          expiresAt: Timestamp.fromMillis(time + receiptLifetimeMs),
        });
        tx.delete(ref);
      })) report('completed');
    } catch {
      const delay = Math.min(3600_000, 60_000 * 2 ** Math.min(job.attempts, 6));
      if (await fence((tx) => {
        tx.update(ref, {
          leaseToken: null, leaseUntil: null, nextDueAt: Timestamp.fromMillis(now() + delay),
        });
      })) report('retry');
    }
  }

  return {
    async run() {
      const time = Timestamp.fromMillis(now());
      const expired = await db.collection(receiptCollection).where('expiresAt', '<=', time)
        .limit(batchSize).get();
      const purge = db.batch();
      for (const receipt of expired.docs) purge.delete(receipt.ref);
      if (!expired.empty) await purge.commit();

      const due = await db.collection(jobCollection).where('nextDueAt', '<=', time)
        .limit(batchSize).get();
      const results = await Promise.allSettled(due.docs.map((job) => process(job.ref)));
      if (results.some((result) => result.status === 'rejected')) {
        throw new Error('Deletion batch could not finish.');
      }
    },
  };
}
