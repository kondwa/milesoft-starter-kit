# Feature Specification — Identity and Profiles

**Feature branch** — `codex/phase-2-identity-profiles`

**Created** — 2026-11-27

**Status** — 02.02 approved by the project owner on 2026-11-27. 02.03 approved by the project owner on 2026-11-27. 02.04 approved by the project owner on 2026-11-27. The owner approved the 02.06 remediation and authorized 02.07.

**Input** — [Phase 2 prompt 02.02](../../docs/development/Phase_2_Prompts.md) for internal v0.3.0, based on the [SRS](../../docs/requirements/SRS.md), [SAD](../../docs/architecture/SAD.md) and [approved internal release criteria](../../docs/adr/internal-release-quality.md).

## Clarifications

### Session 2026-11-27

- Question 1 asked whether to approve separate Firebase projects for each product and environment and independent user accounts for each product. The owner approved both. [ADR-003](../../docs/adr/ADR-003-backend-isolation.md) · [ADR-004](../../docs/adr/ADR-004-product-identity.md)
- Question 2 asked which sign-in policy applies to internal v0.3.0. The owner approved email/password and Google on Android and web, verified email for protected operations, and deferral of account linking, MFA, alternate production adapters, Apple sign-in and iOS validation for this milestone. Apple remains mandatory for any release where required.
- Question 3 asked what users can edit in their internal v0.3.0 profile. The owner approved display name and a Light, Dark or System theme preference. Avatar storage and product-specific profile fields are deferred. On an offline or conflicting save, keep the user's draft and let them retry after refreshing.
- Question 4 asked which deletion and retention policy the showcase should use. The owner approved a five-minute reauthentication window, automatic retries for recoverable cleanup failures, a 24-hour completion target, and retention of a non-identifying completion record for 30 days. The product supplies cleanup handlers and identity removal comes last. Production products must approve their own retention policies.
- Question 5 asked which test environment and package distribution scope to use. The owner approved fake mode by default, explicit emulator opt-in using `demo-milesoft-app-kit`, real Google checks in a separate nonproduction Firebase project with synthetic identities, existing Android and Chrome accessibility profiles, and private workspace packages with publishing disabled and internal licence and notice review. External distribution stays deferred under ADR-002 and ADR-013.

**Internal v0.3.0 scope follow-up (2026-11-30)** — The owner approved
manual cleanup for live Spark QA and retained emulator verification of
coordinated deletion. The owner kept private OnePub distribution and
clean registry-consumer verification in scope. The earlier packaging
decision is superseded for this release by ADR-002 and SC-004.

**Google policy follow-up** — The owner approved Firebase-managed automatic linking or replacement of sign-in methods under its documented trusted-provider rules. Google remains required on Android and web. The owner authorized nonproduction Identity Platform evaluation if the standard Firebase setup cannot meet the revised policy. Explicit user-managed linking remains deferred.

### US-1 — Register and verify an account (P1)

A first-time user creates an account and can recover if profile setup is interrupted. This is the entry point for a new user. Test with a fresh identity and an injected provisioning failure.

- **A1** — Valid email and password create one identity and one profile. Invalid input gives actionable field feedback. Repeated submission or an already registered address creates no second account or profile.
- **A2** — Verification can be requested and resent under the approved policy. A valid action updates verification status. Expired or invalid actions keep the prior status and provide a recovery path. Access that requires verification remains denied until the account satisfies the policy.
- **A3** — If profile provisioning fails after registration, returning to the account and retrying restores the missing profile under the same identity. Concurrent retries create exactly one profile.

### US-2 — Sign in, resume and sign out (P1)

A returning user can regain access and safely end a session. Test independently with two existing accounts, protected destinations and delayed operations.

- **A4** — Correct email/password signs in. Invalid or disabled credentials produce safe feedback. Restart restores a valid session and sends an expired or revoked session to a signed-out or recovery state consistent with policy. Protected content stays unavailable during unresolved restoration.
- **A5** — Sign-out clears user-scoped state. When a second user signs in, the prior user's content never appears, including when delayed work finishes. Session observers reflect current identity and verification changes without reviving an older session.
- **A6** — An unauthorized user is redirected to a safe destination and sees an actionable explanation. An authorized user can resume an allowed internal destination. External or malformed return destinations are rejected. Protected data access independently denies unauthenticated or unauthorized requests.

### US-3 — Recover access or sign in with a provider (P1)

A user can recover a password or use an applicable social provider. Test recovery with existing and unknown addresses, and provider access with controlled outcomes plus real platform evidence.

- **A7** — A valid reset action allows sign-in with the new password. Unknown and registered addresses receive equivalent public responses. Invalid or expired actions offer a safe retry. Repeated requests follow the approved abuse controls.
- **A8** — Google sign-in succeeds on Android and web in the nonproduction provider test environment. Cancellation, provider unavailability and network failure return control with a safe next step and no unintended session change. When Firebase resolves a collision through documented trusted-provider linking or replacement, the app follows the resulting Firebase identity and refreshes provider and verification state. A collision rejected by Firebase gives a safe recovery path. The app never creates a separate email-based merge. Verify profile access follows the authenticated UID and grants no cross-user or cross-product access.

### US-4 — View and edit a profile (P1)

A signed-in user can update approved personal fields and preferences. Test with a provisioned profile, a second user, and conflicting edits.

- **A9** — Valid display name and Light, Dark or System theme updates survive reload. Invalid or unsupported fields are rejected. Creation time stays constant and modification time advances on a successful edit. An offline or conflicting save shows clear feedback, preserves the current user's draft, and allows retry after refreshing the saved profile. The app reports success only once the save is confirmed.
- **A10** — User A cannot read or modify user B's profile. Clients cannot change ownership, roles, entitlements or authoritative timestamps. Drafts are cleared when the user signs out or changes accounts.

### US-5 — Reauthenticate and delete an account (P1)

An account owner can confirm a sensitive action and request erasure. Test independently with an owned account, a stale session, a second account and injected cleanup failures.

- **A11** — The service denies a showcase deletion request when authentication falls outside the preceding five minutes. Successful reauthentication permits an otherwise valid request. Cancellation or failure leaves data intact. The service denies requests targeting another user.
- **A12** — Repeated deletion requests produce one workflow. Protected writes are blocked from acceptance while deletion is pending. Recoverable cleanup failures trigger automatic retries without duplicate effects. Product-supplied handlers remove applicable product data before identity removal. After completion, previously issued sessions and mutations racing deletion cannot recreate a profile. The showcase targets completion within 24 hours of acceptance and retains only a non-identifying completion record for 30 days after completion. The user can safely see progress and confirmation and receives applicable store subscription cancellation guidance.

### Edge Cases

- Network loss during restoration, registration, recovery, profile save or deletion keeps the app usable. An ambiguous outcome can be recovered without creating duplicate records.
- Late session or profile updates after sign-out or account switch cannot change the current user's data. Unauthenticated, cross-user, malformed and privileged-field requests are rejected at the service boundary.
- Provider or device access gaps remain visible in the evidence. Tests with simulated providers cover behavior and failure handling. Real provider evidence covers live provider compatibility.

## Requirements

### Functional Requirements

- **FR-001** — Support email/password registration and sign-in on Android and web, verification, recovery, durable sessions, sign-out, session observation and protected navigation (US-1 through US-3). The v0.3.0 showcase requires verified email for protected operations and enforces this at the service boundary.
- **FR-002** — Require Google sign-in on Android and web for internal v0.3.0. The owner approved deferring Apple sign-in and iOS validation for this milestone. Apple sign-in remains mandatory where required. Firebase-managed Google linking or replacement is approved. User-managed account linking (**Should**), multi-factor authentication (**Could**) and alternative production identity adapters (**Could**) are deferred from v0.3.0.
- **FR-003** — Provision a recoverable profile with an editable display name and a Light, Dark or System theme preference. Record authoritative timestamps and protect privileged fields. Preserve a user-scoped draft after an offline or conflicting save and allow retry after refresh. Profile pictures and product-specific extensions are **Should** and are deferred from internal v0.3.0.
- **FR-004** — Enforce recent authentication for approved sensitive operations and provide recoverable, idempotent account deletion. Apply the showcase policy in A11–A12 for internal v0.3.0. Production products must approve their own retention policies and supply cleanup handlers for their data.
- **FR-005** — Apply authentication, ownership, validation, abuse controls, privacy and administrative audit controls to Phase 2 operations. Each product and environment uses a separate Firebase project. Accounts are independent per product, and signing into one product grants no access to another. Provide reusable backend capabilities and isolated verification. Scheduled work and background recovery mechanisms are **Should**, while recoverable provisioning and deletion outcomes remain mandatory.
- **FR-006** — Demonstrate identity and profile flows in the existing showcase using responsive, accessible and localized presentation. Preserve the Phase 1 catalogue. Default to fake mode and require explicit opt-in for emulator mode with `demo-milesoft-app-kit`. Reject a missing or mismatched project configuration in emulator mode.

### Key Entities

- **Identity and session** — Account identifier, sign-in method, verification status and current access state.
- **Profile** — User-owned record with a display name, theme preference, authoritative timestamps and protected attributes.
- **Deletion request** — Owner-bound record of confirmation, processing state, retry status and completion under approved retention rules.

## Success Criteria

### Measurable Outcomes

- **SC-001** — A1–A7 pass on Android and web reference profiles. A8 passes for Google on both reference platforms. Record the approved Apple and iOS deferral in internal v0.3.0 evidence. Determine Apple applicability and record separate iOS evidence before acceptance of a release that requires it.
- **SC-002** — A3 and A9–A12 pass. Duplicate provisioning and deletion inputs each yield one logical record. All unauthenticated, cross-user, stale-authentication and privileged-field negative cases receive the expected denial. In a controlled recovery test, deletion retries automatically and completes within 24 hours of acceptance. A retention test verifies expiry 30 days after completion. For internal v0.3.0, coordinated deletion is verified in the emulator. Live Spark QA uses administrative cleanup of test accounts. Self-service deletion, retries and receipts remain release requirements where applicable.
- **SC-003** — Representative Android phone and expanded profiles and Chrome at 320 and 1280 logical pixels cover light and dark presentation and default and 200% text scaling. Required controls have meaningful names and states, remain reachable without clipped actions, and convey status beyond colour. On web, keyboard users can complete the representative flow with visible focus. Sampled text meets 4.5:1 contrast, large text and applicable non-text controls meet 3:1, and targets meet 48 × 48 logical pixels on Android and 24 × 24 CSS pixels on web or an applicable documented exception. Record automation and manual evidence and block release for confirmed critical accessibility defects.
- **SC-004** — Required CI passes analysis, regression tests and applicable builds. Isolated authorization and lifecycle tests pass against `demo-milesoft-app-kit`. Verify that the default fake mode requires no Firebase connectivity and that missing or mismatched emulator project configuration prevents initialization. Verify MileSoft packages target the approved private OnePub registry and that an authenticated external Flutter consumer resolves the released package graph without overrides. Dependency, licence and notice evidence and the owner decision identify the reviewed revision.

## Scope and Traceability

M, S and C preserve SRS priorities. All verification below is planned.

| SRS ID | Requirement | Acceptance | Verification |
| --- | --- | --- | --- |
| AUT-001 (M) | FR-001 | A1 | Registration, invalid credentials and duplicate-submit tests |
| AUT-002 (M) | FR-001 | A4 | Successful, invalid and disabled-account sign-in tests |
| AUT-003 (M) | FR-001 | A2 | Refresh, expired action and verification gate tests |
| AUT-004 (M) | FR-001 | A7 | Reset, enumeration and resend tests |
| AUT-005 (M) | FR-001 | A4 | Valid and revoked session restart checks on Android and web |
| AUT-006 (M) | FR-001 | A5 | Sign-out and account-switch tests |
| AUT-007 (M, applicable) | FR-002 | A8 | Provider tests and real Google platform runs |
| AUT-008 (M, where required) | FR-002 | SC-001 | Approved internal deferral. Review applicability and capture real Apple platform evidence before any release that requires it. |
| AUT-009 (M) | FR-001 | A5 | Session transition and delayed-event tests |
| AUT-010 (M) | FR-001 | A6 | Protected route, deep link and unauthorized data tests |
| AUT-011 (M) | FR-004 | A12 | Deletion lifecycle, duplicate and retry tests |
| AUT-012 (M) | FR-004 | A11 | Stale, cancelled and successful reauthentication tests |
| AUT-013 (S) | FR-002 | A8 | Verify Firebase-managed linking, replacement and rejected collision outcomes. User-managed linking remains deferred. |
| AUT-014 (C) | FR-002 | SC-001 | MFA deferred by owner for internal v0.3.0 |
| AUT-015 (C) | FR-002 | SC-001 | Alternate production adapters deferred by owner for internal v0.3.0 |
| PRF-001 (M) | FR-003 | A3 | Interrupted and concurrent provisioning tests |
| PRF-002 (M) | FR-003 | A9 | Edit, validation, reload and conflict tests |
| PRF-003 (S) | FR-003 | A10 | Profile pictures and avatar storage deferred by owner for internal v0.3.0 |
| PRF-004 (M) | FR-003 | A9 | Timestamp integrity tests |
| PRF-005 (M) | FR-003 | A9 | Light, Dark and System preference round-trip tests |
| PRF-006 (S) | FR-003 | A10 | Product-specific fields deferred by owner for internal v0.3.0. Verify unsupported-field rejection. |
| PRF-007 (M) | FR-003 | A10 | Privileged-field write denial tests |
| BCK-001 | FR-005 | SC-004 | Reuse and isolated configuration review for Phase 2 workflows |
| BCK-002 | FR-005 | A6, A11 | Unauthenticated and stale-auth request denial tests |
| BCK-004 | FR-005 | A12 | Scheduling disposition and recovery checks if selected |
| BCK-007 | FR-005 | A3 | Isolated provisioning and retry tests |
| BCK-008 | FR-005 | A12 | Isolated deletion, partial failure and completion tests |
| BCK-009 | FR-005 | A7, A9, A12 | Safe structured error checks |
| BCK-010 | FR-005 | A3, A12 | Duplicate and concurrent request tests |
| BCK-011 | FR-005 | A10, A11 | Malformed input, protected fields and ownership denial tests |
| BCK-012 | FR-005 | SC-004 | Secret handling and configuration review |
| BCK-013 | FR-005 | SC-004 | Reproducible Firebase Emulator Suite evidence |
| BCK-014 | FR-005 | SC-004 | Review Phase 2 operation resource limits |
| BCK-015 | FR-005 | A12 | Privileged-action audit evidence without personal data |
| BCK-016 | FR-005 | A12 | Automatic retry tests after an injected recoverable deletion failure |
| UI-001 | FR-006 | SC-003 | Review shared Material 3 theme, modes and colour, type, spacing, elevation and radius tokens |
| UI-002 | FR-006 | SC-003 | Review shared Material 3 theme, modes and colour, type, spacing, elevation and radius tokens |
| UI-003 | FR-006 | SC-003 | Review shared Material 3 theme, modes and colour, type, spacing, elevation and radius tokens |
| UI-004 | FR-006 | SC-003 | Review shared Material 3 theme, modes and colour, type, spacing, elevation and radius tokens |
| UI-005 | FR-006 | A1, A9, A12 | Widget tests for validation, controls and loading, empty, success and error states |
| UI-006 | FR-006 | A1, A9, A12 | Widget tests for validation, controls and loading, empty, success and error states |
| UI-007 | FR-006 | A1, A9, A12 | Widget tests for validation, controls and loading, empty, success and error states |
| UI-008 | FR-006 | SC-003 | Responsive and accessible navigation checks |
| UI-009 | FR-006 | SC-003 | Responsive and accessible navigation checks |
| SHW-001 | FR-006 | SC-001, SC-002 | Showcase journey smoke tests and catalogue regression |
| SHW-002 | FR-006 | SC-001, SC-002 | Showcase journey smoke tests and catalogue regression |
| SHW-003 | FR-006 | SC-001, SC-002 | Showcase journey smoke tests and catalogue regression |
| SHW-006 | FR-006 | SC-003, SC-004 | State, layout, integration, localization and theme checks |
| SHW-007 | FR-006 | SC-003, SC-004 | State, layout, integration, localization and theme checks |
| SHW-008 | FR-006 | SC-003, SC-004 | State, layout, integration, localization and theme checks |
| SHW-009 | FR-006 | SC-003, SC-004 | State, layout, integration, localization and theme checks |
| NFR-SEC-001 | FR-005 | SC-004 | Secure transport and secret-exposure review |
| NFR-SEC-002 | FR-005 | SC-004 | Secure transport and secret-exposure review |
| NFR-SEC-003 | FR-005 | A10, A12 | Firestore and applicable Storage rules tests |
| NFR-SEC-004 | FR-005 | A6, A10–A12 | Service-side negative authorization tests |
| NFR-SEC-007 | FR-005 | A12, SC-004 | Inspect audit and failure logs for privileged events and sensitive fields |
| NFR-SEC-008 | FR-005 | A12, SC-004 | Inspect audit and failure logs for privileged events and sensitive fields |
| NFR-SEC-009 | FR-005 | SC-004 | Dependency vulnerability scan |
| NFR-SEC-010 | FR-005 | A7, SC-004 | Abuse limit tests and App Check applicability and configuration review |
| NFR-SEC-011 | FR-005 | A7, SC-004 | Abuse limit tests and App Check applicability and configuration review |
| NFR-SEC-012 | FR-005 | SC-004 | Product and environment isolation, foreign-session denial and misconfiguration tests |
| NFR-PRI-001 | FR-005 | SC-004 | Configurable legal links and data inventory review |
| NFR-PRI-002 | FR-005 | SC-004 | Configurable legal links and data inventory review |
| NFR-PRI-003 | FR-004 | A12 | Erasure, retained record access and expiry checks |
| NFR-PRI-006 | FR-004 | A12 | Erasure, retained record access and expiry checks |
| NFR-PRI-007 | FR-005 | A8, A12 | Review approved platform and jurisdiction obligations before applicable release |
| NFR-PRI-008 | FR-005 | A8, A12 | Review approved platform and jurisdiction obligations before applicable release |
| NFR-REL-001 | FR-001, FR-003, FR-004 | A3, A7, A9, A12 | Failure injection, safe messaging and recovery tests |
| NFR-REL-002 | FR-001, FR-003, FR-004 | A3, A7, A9, A12 | Failure injection, safe messaging and recovery tests |
| NFR-REL-004 | FR-001, FR-003, FR-004 | A3, A7, A9, A12 | Failure injection, safe messaging and recovery tests |
| NFR-REL-006 | FR-001, FR-003, FR-004 | A3, A7, A9, A12 | Failure injection, safe messaging and recovery tests |
| NFR-ACC-001 | FR-006 | SC-003 | Representative accessibility, semantics and scaling evidence |
| NFR-ACC-002 | FR-006 | SC-003 | Representative accessibility, semantics and scaling evidence |
| NFR-ACC-003 | FR-006 | SC-003 | Representative accessibility, semantics and scaling evidence |
| NFR-ACC-004 | FR-006 | SC-003 | Status cues, keyboard, focus, contrast and target measurements |
| NFR-ACC-005 | FR-006 | SC-003 | Status cues, keyboard, focus, contrast and target measurements |
| NFR-ACC-006 | FR-006 | SC-003 | Status cues, keyboard, focus, contrast and target measurements |
| AC-002 | FR-001, FR-003 | A1, A3, A4, A6 | Register, provision, authenticate and deny protected access |
| AC-003 | FR-001, FR-003 | A1, A3, A4, A6 | Register, provision, authenticate and deny protected access |
| AC-010 | FR-001, FR-003 | A1, A3, A4, A6 | Register, provision, authenticate and deny protected access |
| AC-012 | FR-003, FR-004, FR-005 | A9–A12 | Deletion completion, cross-user denial and network recovery |
| AC-013 | FR-003, FR-004, FR-005 | A9–A12 | Deletion completion, cross-user denial and network recovery |
| AC-015 | FR-003, FR-004, FR-005 | A9–A12 | Deletion completion, cross-user denial and network recovery |
| AC-018 | FR-006 | SC-004 | Passing required CI linked to reviewed source |
| DEV-001 | FR-006 | SC-004 | PR workflow runs analysis and backend lint |
| DEV-002 | FR-006 | SC-004 | PR workflow runs Phase 2 package, backend and emulator suites |
| DEV-003 | FR-006 | SC-004 | PR workflow verifies showcase integration and builds |
| DEV-004 | FR-006 | SC-004 | Required check failure prevents merge |
| DEV-007 | FR-005 | SC-004 | Review workflow permissions and credential isolation |
| DEV-009 | FR-005 | SC-004 | Review version-controlled demo config, rules and Functions settings |

**Exclusions and later milestones** — Phase 3 owns the full shell, onboarding and general settings. Phase 4 owns billing, entitlements, payment endpoints and reconciliation (BCK-005, BCK-006, NFR-SEC-005, NFR-SEC-006 and applicable commercial criteria). Later milestones own general notifications, analytics and consent-aware tracking (NFR-PRI-005), portability and general exports (NFR-PRI-004), the generator, unrelated HTTP integrations (BCK-003) and production operations. Applicable SRS obligations remain in force for their releases. Any optional Phase 2 disposition or mandatory deferral requires the applicable owner decision.

**Planning and verification dependencies** — See the [technical plan](plan.md) for emulator setup, retry scheduling and verification. A8 requires nonproduction evidence of the approved Firebase-managed behavior before internal acceptance. Real Google checks depend on Android and web provider configuration and access to the separate nonproduction project. Record any missing access as an evidence blocker. External distribution remains subject to ADR-002 and ADR-013.

## Assumptions

- Android and web are the reference targets. iOS validation and Apple applicability are recorded separately.
- The showcase sign-in, profile and deletion policies apply to internal v0.3.0. Reusable capabilities enforce the product's approved policy. Each production product supplies its cleanup handlers and approves its retention policy.
- Verification uses synthetic identities and isolated environments. Real Google verification requires access to a separately configured nonproduction project.
- The reviewed Phase 1 baseline supplies the existing shared UI and showcase. This specification records planned evidence. The plan and tasks will assign implementation, verification commands and evidence locations after clarification.
