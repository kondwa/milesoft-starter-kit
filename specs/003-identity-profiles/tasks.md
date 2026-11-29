# Tasks — Identity and Profiles

**Status** — Draft for 02.05 checkpoint review. [Specification](spec.md) · [Approved plan](plan.md) · [Verification guide](quickstart.md)

Apply Constitution VI. In every task that changes behavior, run and record a focused failing test before production edits, then rerun after implementation. Add regression tests before defect fixes. For every completed task record command, environment, revision, outcome and evidence in the acceptance register. Keep mandatory manual and CI outcomes open until verified.

## Setup

Verify package resolution and architecture checks before feature code.

- [X] T001 **02.07** · Add private auth member and example in `pubspec.yaml` and `packages/milesoft_auth/pubspec.yaml`. Cover public entry point and forbidden imports in `tool/test/check_workspace_dependencies_test.dart` before extending `tool/check_workspace_dependencies.dart`. Run lockfile enforcement, `dart pub workspace list` and both checker commands. (FR-001, SC-004)

## Shared foundations

Exercise contracts against a deterministic fake and reject invalid Firebase configuration before initializing.

- [X] T002 **02.08** · Write identity equality, invariants, stream ordering, and failure mapping tests in `packages/milesoft_auth/test/auth_contract_test.dart`. Then define and export contracts in `packages/milesoft_auth/lib/milesoft_auth.dart`. Cite [Identity.uid, Identity.email, Identity.provider, Identity.verification state and Session.state](data-model.md#canonical-fields) for their constraints. Run `dart test` from the package. (AUT-009, SC-001)
- [X] T003 **02.11** · Write shared port tests for deterministic state, controller disposal, injected failures and cancellation in `packages/milesoft_auth/test/auth_repository_contract_test.dart`. Implement the fake in `packages/milesoft_auth/lib/testing.dart` with injected clock and no real network or credentials. Run `dart test`. (AUT-009, SHW-008)
- [X] T004 **02.12** · Write invalid project, missing endpoint and cross-environment config tests in `packages/milesoft_firebase/test/emulator_config_test.dart`. Add private package, injected Firebase services and fail-closed bootstrap in `packages/milesoft_firebase/pubspec.yaml` and `packages/milesoft_firebase/lib/milesoft_firebase.dart`. Add Auth-only config in `backend/firebase/firebase.json` and validate CLI startup with the quickstart smoke command. Configure enabled emulated services before use. Record compatible SDK pins and licence notices, enforce lockfile and run `flutter test --no-pub`. (BCK-012, BCK-013, NFR-SEC-001, NFR-SEC-002, NFR-SEC-012)

## US1 — Register and verify

Register a new user, inject a provisioning failure, and recover a single profile under the same UID.

- [X] T005 [US1] **02.09** · Write success, cancellation, validation, concurrent submission and safe failure tests in `packages/milesoft_auth/test/auth_use_cases_test.dart`. Implement the approved auth operations in `packages/milesoft_auth/lib/src/application/auth_use_cases.dart` with core Result/Failure. Run `dart test --coverage=coverage`. (AUT-001, AUT-002, AUT-003, AUT-004, AUT-006, AUT-009, AUT-012, A1, A2, A4, A7, A11)
- [X] T006 [US1] **02.13** · Write emulator contract cases for duplicate registration, invalid/disabled credentials, sign-out and session transitions in `packages/milesoft_firebase/test/firebase_auth_test.dart`. Implement SDK-managed email/password and persistence in `packages/milesoft_firebase/lib/src/firebase_auth_repository.dart`. Run the quickstart Auth-only command and leave platform restart to 02.24. (AUT-001, AUT-002, AUT-005, AUT-006, AC-002, A1, A4)
- [X] T007 [US1] **02.14** · Write tests for equivalent reset responses, expired and invalid actions, resend throttling and verification refresh in `packages/milesoft_firebase/test/email_actions_test.dart`. Implement approved action URLs and safe mapping in `packages/milesoft_firebase/lib/src/firebase_auth_repository.dart`. Run the quickstart Auth-only command for `email_actions_test.dart` and record any live email evidence gap without sending live mail. (AUT-003, AUT-004, BCK-009, NFR-SEC-010, NFR-REL-006, A2, A7)
- [X] T008 [US1] **02.16** · Write widget tests for registration, sign-in, reset, verification and reauthentication in `packages/milesoft_auth/test/auth_screens_test.dart`. Cover localized copy, autofill, focus/errors, cancellation, state feedback and 200% scaling in light/dark. Implement shared UI in `packages/milesoft_auth/lib/milesoft_auth_presentation.dart`. Run `flutter test --no-pub`. (UI-001, UI-002, UI-003, UI-004, UI-005, UI-006, UI-007, UI-008, UI-009, A1, A2, A4, A7, A11, SC-003)
- [X] T009 [US1] **02.18** · Write recovery, concurrent provisioning and session switch tests in `packages/milesoft_profile/test/ensure_profile_test.dart`. Implement ensure/get/watch in `packages/milesoft_profile/lib/src/application/ensure_profile.dart`. Run `dart test` using a provider-neutral fixture. (PRF-001, NFR-REL-001, NFR-REL-002, NFR-REL-004, AC-002, A3)

## US2 — Resume and end a session

Restore a verified session, resolve a protected return route, then sign out while a request is in flight.

- [X] T010 [US2] **02.10** · Write Cubit tests for initialization, disposal, sign-out during in-flight work, late emissions, safe internal return and duplicate intents in `packages/milesoft_auth/test/session_cubit_test.dart`. Implement session/form separation and route decision policy in `packages/milesoft_auth/lib/src/presentation/session_cubit.dart`. Apply [Session.state and Session.generation](data-model.md#canonical-fields). Run `flutter test --no-pub`. (AUT-005, AUT-006, AUT-009, AUT-010, AC-003, AC-010, A4, A5, A6)

## US3 — Recover access and use Google

Reset a password with a test account, then demonstrate Google sign-in and cancellation on Android and web.

- [X] T011 [US3] **02.15** · Write controlled success, cancellation, unavailable provider and collision result tests in `packages/milesoft_firebase/test/google_auth_test.dart`. Implement Android Google and web popup in `packages/milesoft_firebase/lib/src/google_auth.dart`. Respect Firebase-managed linking/replacement and never merge profiles by email. Document deferrals and project setup in `packages/milesoft_firebase/README.md`. Run `flutter test --no-pub` and leave real provider results to 02.24. (AUT-007, AUT-008, AUT-013, AUT-014, AUT-015, NFR-PRI-007, A8, SC-001)

## US4 — Edit a profile

Save a display name and theme, inject an offline/conflicting save, and retry after refreshing.

- [X] T012 [US4] **02.17** · Write immutable model, serialization and constrained update tests in `packages/milesoft_profile/test/profile_test.dart`. Add the private member and domain ports in `pubspec.yaml` and `packages/milesoft_profile/lib/milesoft_profile.dart`. Implement [Profile.uid, Profile.schema version, Profile.displayName, Profile.theme, Profile.createdAt, Profile.updatedAt and Profile.revision](data-model.md#canonical-fields). Run lockfile enforcement and `dart test`. (PRF-002, PRF-003, PRF-004, PRF-005, PRF-006, PRF-007, A9, A10)
- [X] T013 [US4] **02.18** · Write conflicts, offline drafts, stale-session mutation and unsupported edit tests in `packages/milesoft_profile/test/update_profile_test.dart`. Implement patch and retry in `packages/milesoft_profile/lib/src/application/update_profile.dart`, applying [Draft.editable values and Draft.base revision](data-model.md#canonical-fields). Run `dart test --coverage=coverage`. (PRF-002, PRF-005, PRF-007, NFR-REL-002, AC-015, A9, A10)
- [X] T014 [US4] **02.19** · Write backend and adapter tests in `backend/firebase/functions/test/profile.test.ts` and `packages/milesoft_firebase/test/firebase_profile_test.dart`. Test deleted, disabled and revoked identities and guard-read ordering. Implement owner-read adapter and transactional ensure/update callables in `packages/milesoft_firebase/lib/src/firebase_profile_repository.dart` and `backend/firebase/functions/src/profile.ts`. Validate [Profile.uid, Profile.schema version, Profile.displayName, Profile.theme, Profile.createdAt, Profile.updatedAt and Profile.revision](data-model.md#canonical-fields). Extend Auth-only `backend/firebase/firebase.json` for Firestore and Functions and prepare isolated backend scripts and run the profile emulator checks using the quickstart. (PRF-001, PRF-002, PRF-004, PRF-005, PRF-007, BCK-001, BCK-002, BCK-007, BCK-010, BCK-011, NFR-SEC-004, AC-013, A3, A9, A10)
- [X] T015 [US4] **02.20** · Write widget tests for validation, offline/conflict recovery, unconfirmed saves, account switch and responsive/accessible controls in `packages/milesoft_profile/test/profile_screen_test.dart`. Implement view/edit in `packages/milesoft_profile/lib/milesoft_profile_presentation.dart`. Run `flutter test --no-pub`. (PRF-002, PRF-005, UI-005, UI-007, UI-008, UI-009, A9, A10, SC-003)

## US5 — Confirm and delete an account

Reject stale sign-in, then accept a fresh request, inject interrupted cleanup, and verify completion and expiry.

- [X] T016 [US5] **02.21** · Write denied, stale, duplicate, pending-write and status receipt tests in `backend/firebase/functions/test/deletion_request.test.ts` and flow tests in `packages/milesoft_profile/test/account_deletion_test.dart`. Implement callable, adapter and confirmation in `backend/firebase/functions/src/deletion_request.ts`, `packages/milesoft_firebase/lib/src/firebase_deletion_repository.dart` and `packages/milesoft_profile/lib/src/presentation/account_deletion_screen.dart`. Apply [Deletion job.uid, Deletion job.accepted time and Completion receipt.digest](data-model.md#canonical-fields). Run backend emulator checks and `flutter test --no-pub`. (AUT-011, AUT-012, BCK-002, BCK-008, BCK-009, BCK-010, BCK-011, NFR-SEC-004, NFR-PRI-003, AC-012, A11, A12)
- [X] T017 [US5] **02.21** · Before writing the worker, test partial cleanup, lease expiry/overlap, rejection of old sessions after completion, a mutation paused across deletion, missing identity after cleanup, 24-hour retry target and 30-day expiry in `backend/firebase/functions/test/deletion_worker.test.ts`. Implement bounded scheduler and fenced, idempotent checkpoints in `backend/firebase/functions/src/deletion_worker.ts`. Apply [Deletion job.phase, Deletion job.handler checkpoint, Deletion job.attempts, Deletion job.next due time, Deletion job.lease token, Completion receipt.completion time and Completion receipt.expiry time](data-model.md#canonical-fields). Verify audit redaction and run the emulator suite. (AUT-011, BCK-004, BCK-008, BCK-014, BCK-015, BCK-016, NFR-SEC-007, NFR-SEC-008, NFR-PRI-002, NFR-PRI-006, NFR-REL-002, A12, SC-002)

## Cross-cutting verification and release

Run integrated tests and collect evidence independent of development fixtures.

- [X] T018 **02.22** · Write emulator denial tests for unauthenticated, unverified, cross-user, foreign-project and deletion-pending principals and malformed or privileged writes in `backend/firebase/functions/test/firestore_rules.test.ts` and `backend/firebase/functions/test/callable_security.test.ts`. Implement deny-by-default rules in `backend/firebase/firestore.rules` and validate callable checks, receipt abuse controls and App Check applicability independently. Run the quickstart emulator command, using synthetic seed and cleanup. (BCK-011, BCK-012, BCK-013, NFR-SEC-001, NFR-SEC-002, NFR-SEC-003, NFR-SEC-004, NFR-SEC-010, NFR-SEC-011, NFR-SEC-012, AC-010, AC-013)
- [X] T019 **02.23** · Write fake-default, emulator refusal, full journey, safe deep-link and catalogue regression tests in `apps/showcase/test/identity_showcase_test.dart`. Compose routes, adapters, localization and configurable legal links in `apps/showcase/lib/main.dart`, `apps/showcase/lib/identity/` and `apps/showcase/lib/l10n/app_en.arb`. Run `flutter gen-l10n`, `flutter test --no-pub` and both showcase builds. (SHW-001, SHW-002, SHW-003, SHW-006, SHW-007, SHW-008, SHW-009, NFR-PRI-001, A1, A3, A5, A6, A9, A12, SC-004)
- [ ] T020 **02.24** · Execute the [quickstart](quickstart.md) matrix. Record Android/web restart, real Google collision UID/provider bindings, live-only gaps, platform applicability, and representative accessibility measurements in `specs/003-identity-profiles/acceptance.md`. Cover visible keyboard focus, modal and error semantics, 200% scale, status cues, contrast and targets. Track regression defects and unexecuted checks explicitly. (AUT-005, AUT-007, AUT-013, NFR-PRI-007, NFR-PRI-008, NFR-ACC-001, NFR-ACC-002, NFR-ACC-003, NFR-ACC-004, NFR-ACC-005, NFR-ACC-006, AC-015, SC-001, SC-002, SC-003)
- [X] T021 **02.25** · Verify standalone Flutter consumption and Dart domain imports as in the quickstart. Document APIs, emulator configuration, rollback, examples and independently versioned private metadata in `packages/milesoft_auth/README.md`, `packages/milesoft_profile/README.md` and `packages/milesoft_firebase/README.md`. Run dependency and licence checks, applicable OnePub dry runs and clean registry-consumer verification. Publication requires separate authorization and the applicable ADR-002/013 review. (NFR-SEC-009, SC-004)
- [ ] T022 **02.26** · Consolidate requirement coverage, actual required CI, test coverage, controlled merge enforcement evidence, exclusions and owner GO/HOLD in `specs/003-identity-profiles/acceptance.md`. Record missing evidence as a blocker. Keep tag, publication and deployment decisions separate. (AC-018, SC-004)

- [X] T023 **02.24** · Extend `.github/workflows/quality.yml` before T020. Keep the configured required check name and existing coverage. Add PR analysis, package and showcase suites, backend lint/build and isolated Auth, Firestore and Functions tests with pinned toolchains. Use the quickstart commands and verify demo config and rules are version controlled. Review least privilege and credential-free emulator jobs. Run local command parity and workflow validation. Record actual required PR check and enforcement evidence in T022. (AC-018, DEV-001, DEV-002, DEV-003, DEV-004, DEV-007, DEV-009, SC-004)

## Dependencies and execution order

Use the prompt order below as the execution order. Task sections group related user outcomes. Stop after each prompt checkpoint. Within one prompt, follow listed order and explicit test-first steps. Auth ports precede use cases and fakes. Firebase auth precedes reference provider checks. Profile contracts precede use cases and Firestore adapters. Deletion guards and workers precede integrated security checks. UI and backend test authoring can be file-disjoint for each story after stable contracts are available, within the active prompt. The first end-to-end slice is registration, verification and recovery of one profile. It does not satisfy the internal release gate by itself.

| Prompt | Tasks |
| --- | --- |
| 02.07 | T001 |
| 02.08 | T002 |
| 02.09 | T005 |
| 02.10 | T010 |
| 02.11 | T003 |
| 02.12 | T004 |
| 02.13 | T006 |
| 02.14 | T007 |
| 02.15 | T011 |
| 02.16 | T008 |
| 02.17 | T012 |
| 02.18 | T009, T013 |
| 02.19 | T014 |
| 02.20 | T015 |
| 02.21 | T016, T017 |
| 02.22 | T018 |
| 02.23 | T019 |
| 02.24 | T023 → T020 |
| 02.25 | T021 |
| 02.26 | T022 |

## Acceptance matrix

The [specification](spec.md#scope-and-traceability) defines planned test types and approved deferrals. Task IDs here link each acceptance criterion and SRS ID to implementation, tests or explicit evidence.

| Acceptance | Task IDs |
| --- | --- |
| A1 | T005, T006, T008, T019 |
| A2 | T005, T007, T008 |
| A3 | T009, T014, T019 |
| A4 | T005, T006, T008, T010 |
| A5 | T010, T019 |
| A6 | T010, T018, T019 |
| A7 | T005, T007, T008 |
| A8 | T011, T020 |
| A9 | T012, T013, T014, T015, T019 |
| A10 | T012, T013, T014, T015, T017, T018 |
| A11 | T005, T008, T016 |
| A12 | T016, T017, T019 |
| SC-001 | T002, T011, T020 |
| SC-002 | T017, T020 |
| SC-003 | T008, T015, T020 |
| SC-004 | T001, T019, T021, T022, T023 |

| SRS requirement | Task IDs |
| --- | --- |
| AC-002 | T006, T009 |
| AC-003 | T010 |
| AC-010 | T010, T018 |
| AC-012 | T016 |
| AC-013 | T014, T018 |
| AC-015 | T013, T020 |
| AC-018 | T022, T023 |
| DEV-001 | T023 |
| DEV-002 | T023 |
| DEV-003 | T023 |
| DEV-004 | T022, T023 |
| DEV-007 | T023 |
| DEV-009 | T023 |
| AUT-001 | T005, T006 |
| AUT-002 | T005, T006 |
| AUT-003 | T005, T007 |
| AUT-004 | T005, T007 |
| AUT-005 | T006, T010, T020 |
| AUT-006 | T005, T006, T010 |
| AUT-007 | T011, T020 |
| AUT-008 | T011 |
| AUT-009 | T002, T003, T005, T010 |
| AUT-010 | T010 |
| AUT-011 | T016, T017 |
| AUT-012 | T005, T016 |
| AUT-013 | T011, T020 |
| AUT-014 | T011 |
| AUT-015 | T011 |
| BCK-001 | T014 |
| BCK-002 | T014, T016 |
| BCK-004 | T017 |
| BCK-007 | T014 |
| BCK-008 | T016, T017 |
| BCK-009 | T007, T016 |
| BCK-010 | T014, T016 |
| BCK-011 | T014, T016, T018 |
| BCK-012 | T004, T018 |
| BCK-013 | T004, T018 |
| BCK-014 | T017 |
| BCK-015 | T017 |
| BCK-016 | T017 |
| NFR-ACC-001 | T020 |
| NFR-ACC-002 | T020 |
| NFR-ACC-003 | T020 |
| NFR-ACC-004 | T020 |
| NFR-ACC-005 | T020 |
| NFR-ACC-006 | T020 |
| NFR-PRI-001 | T019 |
| NFR-PRI-002 | T017 |
| NFR-PRI-003 | T016 |
| NFR-PRI-006 | T017 |
| NFR-PRI-007 | T011, T020 |
| NFR-PRI-008 | T020 |
| NFR-REL-001 | T009 |
| NFR-REL-002 | T009, T013, T017 |
| NFR-REL-004 | T009 |
| NFR-REL-006 | T007 |
| NFR-SEC-001 | T004, T018 |
| NFR-SEC-002 | T004, T018 |
| NFR-SEC-003 | T018 |
| NFR-SEC-004 | T014, T016, T018 |
| NFR-SEC-007 | T017 |
| NFR-SEC-008 | T017 |
| NFR-SEC-009 | T021 |
| NFR-SEC-010 | T007, T018 |
| NFR-SEC-011 | T018 |
| NFR-SEC-012 | T004, T018 |
| PRF-001 | T009, T014 |
| PRF-002 | T012, T013, T014, T015 |
| PRF-003 | T012 |
| PRF-004 | T012, T014 |
| PRF-005 | T012, T013, T014, T015 |
| PRF-006 | T012 |
| PRF-007 | T012, T013, T014 |
| SHW-001 | T019 |
| SHW-002 | T019 |
| SHW-003 | T019 |
| SHW-006 | T019 |
| SHW-007 | T019 |
| SHW-008 | T003, T019 |
| SHW-009 | T019 |
| UI-001 | T008 |
| UI-002 | T008 |
| UI-003 | T008 |
| UI-004 | T008 |
| UI-005 | T008, T015 |
| UI-006 | T008 |
| UI-007 | T008, T015 |
| UI-008 | T008, T015 |
| UI-009 | T008, T015 |
