import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall } from 'firebase-functions/v2/https';
import type { CallableRequest } from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { info } from 'firebase-functions/logger';
import { createDeletionRequests } from './deletion_request';
import { createDeletionWorker } from './deletion_worker';
import { createProfileHandlers } from './profile';
import { createStatusThrottle } from './status_throttle';

const app = initializeApp();
const auth = getAuth(app);
const db = getFirestore(app);
const verify = (token: string) => auth.verifyIdToken(token, true);
const profiles = createProfileHandlers(db, verify);
const deletion = createDeletionRequests(db, verify);
// The reference product stores only a profile and Firebase identity.
const deletionWorker = createDeletionWorker(db, (uid) => auth.deleteUser(uid), [], Date.now,
  (event) => { info('account_deletion', { event }); },
);
const options = { region: 'us-central1', maxInstances: 10 };

function caller(request: CallableRequest<unknown>) {
  const idToken = request.rawRequest.get('authorization')?.match(/^Bearer (\S+)$/i)?.[1];
  if (!request.auth || !idToken) return null;
  return {
    uid: request.auth.uid,
    emailVerified: request.auth.token.email_verified === true,
    idToken,
  };
}

export const ensureProfile = onCall(options, (request) =>
  profiles.ensure(caller(request), request.data),
);

export const updateProfile = onCall(options, (request) =>
  profiles.update(caller(request), request.data),
);

export const requestAccountDeletion = onCall(options, (request) =>
  deletion.request(caller(request), request.data),
);

const admitStatus = createStatusThrottle();
export const deletionStatus = onCall({ ...options, maxInstances: 2 }, (request) => {
  admitStatus();
  return deletion.status(request.data);
});

export const processDeletionJobs = onSchedule(
  { ...options, maxInstances: 1, timeoutSeconds: 240, schedule: 'every 5 minutes' },
  () => deletionWorker.run(),
);
