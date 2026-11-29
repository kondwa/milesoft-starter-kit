# Identity, profile and backend contracts

## Public Dart boundaries

- **Auth domain** exports immutable identity, provider capabilities, session snapshots and an AuthRepository. Observe session, register, sign in with email or available provider, sign out, request verification/recovery, reload and reauthenticate. Observation first reports initialization and then current resolution. Cancel on disposal. New scopes discard stale events and form completions.
- **Profile domain** exports Profile, ProfilePatch, ProfileRepository and AccountDeletionRepository. Ensure, read/watch and save take authenticated session scope. A save carries expected revision and editable fields. The lifecycle port requests deletion and checks status. Firebase adapters verify the session is current before returning asynchronous results to the host.
- **Presentation** uses separate entry points with constructor-injected Cubits, localized copy and callbacks. A host route resolver admits only known internal relative destinations after session/verification checks. Backend authorization remains authoritative. Google uses Firebase-managed collision resolution. Refresh the authenticated UID and session state after sign-in and clear any prior account state. Never merge profiles by email.
- **Outcomes** use core Result with validation, authorization and transient categories. Stable reason identifiers distinguish cancelled, wrong credentials, network, rate limit, recent login, conflict, unavailable provider and pending deletion. Do not expose provider exceptions or submitted values. Expected cancellation leaves settled session state intact.

## Firebase boundary

| Operation | Input and success | Enforcement |
| --- | --- | --- |
| ensureProfile | Empty object. Returns authoritative profile and revision. | Verified caller UID. Create once in transaction and return the same record on retries. Deny pending deletion. |
| Direct profile read/watch | Document for current user. | Verified owner with no pending job. The stored UID must agree with the document key. Deny collection listing and all client writes. |
| updateProfile | Expected revision and display name or theme. Returns committed profile and revision. | Verify caller, allowlist fields, validate values, compare revision, block pending deletion and commit authoritative timestamps in one transaction. |
| requestAccountDeletion | Empty object. Returns acceptance and an opaque receipt. | Verified caller, server-checked auth time within five minutes, claim once per UID and return same receipt while active. No caller UID. |
| deletionStatus | Receipt in request body. Returns pending or complete status for valid receipt. | Narrow capability endpoint. High-entropy receipts, rate-limit and enforce expiry, return no identity or metadata beyond status. Store the raw receipt only in the private active job and return it to the initiating owner. Delete the private job on completion. |
| processDeletionJobs | Private scheduler invokes bounded batch service. | Transactional lease and fenced checkpoint writes. Cleanup handlers must be idempotent because lease expiry can overlap a prior worker. Clear profile and applicable product data before deleting identity. |

Every protected profile mutation must first read the UID-keyed deletion guard inside the same Firestore transaction as its write. If the guard is present, deny the request. After reading the guard and before writing, check that the authenticated Firebase user still exists and is enabled and that the presented session has not been revoked. Repeat the guard read and account check on each transaction retry. Fail closed on lookup failure. This order ties concurrent deletion acceptance to a transaction conflict and makes requests after guard removal observe the removed identity. Do not remove the guard until identity removal succeeds. Verify no profile can be recreated by a previously issued token or by a mutation paused across acceptance and completion.

Admin SDK bypasses Firestore rules. Every callable independently checks privilege and validates its payload. Rules deny by default for other paths and job/receipt records. Authenticated cross-user and unauthorized direct writes remain denied even when callers bypass routes. Status remains available after account deletion using the secret receipt. Keep receipt handling out of logs and document its in-session availability and recovery limits. Use only synthetic deletion cases during verification.
