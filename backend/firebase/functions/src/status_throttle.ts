import { HttpsError } from 'firebase-functions/v2/https';

/** Limits receipt lookups without storing caller or receipt identifiers. */
export function createStatusThrottle(now = Date.now) {
  let until = 0;
  let remaining = 0;
  return () => {
    const time = now();
    if (time >= until) {
      until = time + 60_000;
      remaining = 120;
    }
    if (remaining === 0) {
      throw new HttpsError('resource-exhausted', 'Try again shortly.');
    }
    remaining--;
  };
}
