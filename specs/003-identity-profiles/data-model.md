# Data model — Identity and Profiles

| Entity | Fields and invariants |
| --- | --- |
| Identity | Immutable product-scoped UID, current email, provider and verification state. Credentials and tokens stay with the SDK. |
| Session | Initializing, signed out, verification required, signed in or recoverable error. Only a verified current session may reach showcase protected data. Increment a generation on sign-out or identity switch and discard older results. |
| Profile | profiles/{uid}, schema version, displayName, theme (light, dark, system), createdAt, updatedAt and revision. Provision an empty name and System theme. Proposed explicit name edit accepts trimmed 1–80 Unicode characters. Authoritative UTC timestamps and revision are server-managed. |
| Draft | Holds editable values and the base revision in memory under the active user scope. Preserve on conflict/offline. Refresh the base and let the user explicitly retry. Clear on sign-out, account switch or accepted deletion. |
| Deletion job | Private UID-keyed record with accepted time, phase, handler checkpoint, attempts, next due time and lease token. Creation atomically enables the pending guard and writes a private pending status record keyed by receipt digest. No user-supplied fields beyond the defined request contract. |
| Completion receipt | Private record keyed by digest of a high-entropy receipt with completion and expiry times. No UID or profile data. Return status using proof of receipt possession, and purge after 30 days. |

The worker advances accepted → cleaning → identity removal → completion. Persist checkpoints before progressing. On a crash, reclaim after lease expiry and safely repeat the current idempotent operation. A missing identity counts as removed only in the identity-removal phase. Update the digest-keyed status record to complete and remove UID-bearing job data in one completion transaction. Expiry checks take effect even if the purge worker runs late. Keep receipt values out of URLs and logs.

## Canonical fields

| Identity and session field | Constraint |
| --- | --- |
| Identity.uid | Immutable, opaque and scoped to one product. |
| Identity.email | Current provider email. |
| Identity.provider | Provider for the authenticated identity. |
| Identity.verification state | Current verification state gates showcase protected access. |
| Session.state | Initializing, signed out, verification required, signed in or recoverable error. |
| Session.generation | Changes on sign-out or identity switch. Discard results from older generations. |

| Profile and draft field | Constraint |
| --- | --- |
| Profile.uid | Owner UID, derived from authenticated context. |
| Profile.schema version | Server-managed and used for compatible reads. |
| Profile.displayName | Initially empty. Proposed explicit edits use 1–80 trimmed Unicode characters. |
| Profile.theme | Light, Dark or System. Defaults to System. |
| Profile.createdAt | Server-managed UTC creation time. |
| Profile.updatedAt | Server-managed UTC time of successful modification. |
| Profile.revision | Server-managed monotonic revision checked on edits. |
| Draft.editable values | User-scoped in-memory name and theme changes. Clear on sign-out, switch or accepted deletion. |
| Draft.base revision | Current edit base. Refresh before explicit retry after conflict. |

| Deletion and receipt field | Constraint |
| --- | --- |
| Deletion job.uid | Private job key derived from authenticated context. |
| Deletion job.accepted time | Authoritative time when the guard is created atomically. |
| Deletion job.phase | Accepted, cleaning or identity removal while the job exists. |
| Deletion job.handler checkpoint | Durable successful cleanup step. |
| Deletion job.attempts | Server-controlled retry count. |
| Deletion job.next due time | Server-controlled next eligible attempt. |
| Deletion job.lease token | Server-owned lease token required for checkpoint writes. |
| Completion receipt.digest | Digest of the high-entropy opaque receipt, used as the private record key. |
| Completion receipt.completion time | Set after cleanup and confirmed identity removal. |
| Completion receipt.expiry time | Completion time plus 30 days. Enforce at lookup. |

Version documents. Make changes additive and tolerate unknown fields on read. No avatar objects or product extensions in v0.3.0.
