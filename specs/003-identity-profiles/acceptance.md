# Phase 2 acceptance evidence

## 02.07 — Authentication package foundation

**Date** — 2026-11-27  
**Scope** — T001 · FR-001 foundation · SC-004 workspace verification  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| dart run tool/test/check_workspace_dependencies_test.dart | Before checker implementation, four new fixtures failed as expected and eight existing fixtures passed. After implementation, all 12 passed. |
| flutter pub get --offline --enforce-lockfile | Passed with the existing lockfile. |
| dart pub workspace list | Passed and listed milesoft_auth alongside the root, core, UI and showcase. |
| dart run tool/check_workspace_dependencies.dart | Passed against the resolved workspace and library sources. |
| dart format tool/check_workspace_dependencies.dart tool/test/check_workspace_dependencies_test.dart packages/milesoft_auth | Formatted four files, with one changed. |
| dart analyze --fatal-infos | Passed with no issues. |
| dart test in packages/milesoft_auth | Public library smoke test passed. |
| dart test -r compact in packages/milesoft_core | 42 tests passed. |
| flutter test --no-pub -r expanded in packages/milesoft_ui and apps/showcase | 33 UI and 17 showcase tests passed. |
| git diff --check | Passed. |

The private auth package has no runtime dependencies in this increment. Core integration and presentation will be added when their implementing tasks require them. Platform builds, remote CI and authentication behavior evidence were outside this checkpoint.

## 02.08 — Authentication domain models and contracts

**Date** — 2026-11-27  
**Scope** — T002 · AUT-009 · SC-001 contract evidence  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| dart test test/auth_contract_test.dart -r expanded, from packages/milesoft_auth | Failed to load before implementation because the domain types were absent. |
| dart format packages/milesoft_auth tool/check_workspace_dependencies.dart tool/test/check_workspace_dependencies_test.dart | Formatted nine files, one changed. |
| flutter pub get --offline --enforce-lockfile | Passed. No lockfile changes. |
| dart run tool/test/check_workspace_dependencies_test.dart | All 12 fixtures passed with core as the auth package's only allowed external runtime dependency. |
| dart run tool/check_workspace_dependencies.dart | Passed. |
| dart test -r expanded, from packages/milesoft_auth | All seven tests passed, including six domain contract tests and the public library smoke test. |
| dart analyze --fatal-infos, from packages/milesoft_auth | No issues found. |
| git diff --check | Passed. |

Session ordering and cancellation were exercised with a controlled stream. Adapter and platform observations remain scheduled for later increments.

## 02.09 — Authentication use cases

**Date** — 2026-11-27  
**Scope** — T005 · AUT-001, AUT-002, AUT-003, AUT-004, AUT-006, AUT-009, AUT-012 · A1, A2, A4, A7, A11  
**Environment** — Windows, Dart 3.14.0, local branch working tree based on 41a98cb. Repository and clock test fixtures used synthetic inputs.

| Command | Outcome |
| --- | --- |
| dart test test/auth_use_cases_test.dart -r expanded | Failed before implementation because AuthUseCases and operationInProgress were absent. |
| dart analyze --fatal-infos | The first implementation run found two style diagnostics. Both were corrected and the rerun passed. |
| dart test -r expanded --coverage=coverage | All 16 auth tests passed. Merged VM line hits measured 62/66 (93.9%) for the use cases and 96/100 (96.0%) for the auth package. |
| dart format --output=none --set-exit-if-changed lib test | Passed on nine files. |
| dart run tool/test/check_workspace_dependencies_test.dart | All 12 fixtures passed. |
| dart run tool/check_workspace_dependencies.dart | Passed against the resolved workspace. |
| git diff --check | Passed. |

The host supplies a positive resend interval and shares one use-case instance per repository scope. The cooldown starts at dispatch, including attempts that fail. Sign-out stays independent of credential operations. Stale results and session transitions are verified in 02.10, and provider-side abuse and enumeration controls are verified with the adapter.

## 02.10 — Authentication state management

**Date** — 2026-11-27  
**Scope** — T010 · AUT-005, AUT-006, AUT-009, AUT-010 · AC-003, AC-010 · A4–A6  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/session_cubit_test.dart -r expanded | Failed to compile before implementation because the presentation entry point and state types were absent. |
| flutter pub get and flutter pub get --offline --enforce-lockfile | Passed. The lockfile adds only Bloc 9.2.2. |
| dart format packages/milesoft_auth tool/check_workspace_dependencies.dart tool/test/check_workspace_dependencies_test.dart | Formatted 16 files, five changed. |
| flutter test --no-pub -r expanded, from packages/milesoft_auth | All 22 passed, including six state and navigation tests. |
| dart analyze --fatal-infos, from packages/milesoft_auth | Passed with no issues. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 12 fixtures and the resolved graph passed. |
| OSV Scanner 2.7.1 scan source --lockfile=pubspec.lock | 67 packages scanned and no issues reported. The cached Bloc 9.2.2 LICENSE identifies MIT and the Felix Angelov notice. Preserve the notice for covered redistribution. |
| git diff --check | Passed. |

The presentation test fixture verified local sign-out, stale results and route gating. Provider-side persistence after concurrent sign-out and platform restart remain adapter verification. Return destinations are exact allowlisted path-only values. Host routing and clearing host-owned data are verified during showcase integration.

## 02.11 — Fake authentication provider

**Date** — 2026-11-27  
**Scope** — T003 · AUT-009 · SHW-008  
**Environment** — Windows, Dart 3.14.0, local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| dart test test/auth_repository_contract_test.dart -r expanded | Failed to load before implementation because the fake entry point and types were absent. |
| dart test -r expanded | The first implementation run exposed an inferred test-fixture type. After correction, all 29 tests passed, including three shared repository contract cases and four fake-specific cases. This also passed after the lint correction. |
| dart analyze --fatal-infos | One initializing-formal lint was corrected. The rerun passed. |
| dart format --output=none --set-exit-if-changed lib test | Passed, zero changes. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 12 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |

The fake exercised synthetic credentials, deterministic IDs and time, verification refresh, one-shot failures and cancellation, and observer disposal. Firebase adapter and emulator runs remain pending. The shared suite in test/support/auth_repository_contract.dart accepts an adapter fixture with its own verification and cleanup hooks.

## 02.12 — Firebase adapter package

**Date** — 2026-11-27  
**Scope** — T004 · BCK-012, BCK-013, NFR-SEC-001, NFR-SEC-002, NFR-SEC-012  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Firebase CLI 15.35.0 and Node 22.22.3. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/emulator_config_test.dart -r expanded | Failed before implementation because the Firebase public entry point was absent. |
| flutter pub get and flutter pub get --offline --enforce-lockfile | Passed. Added Auth 7.1.0, Core 5.2.0 and their resolution dependencies. |
| dart pub workspace list | Listed the new private member. |
| flutter test --no-pub -r expanded, from packages/milesoft_firebase | First compile exposed an SDK/domain AuthProvider import collision. With the SDK type hidden from these imports, all five tests passed. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed | Passed for the targeted package and formatted checker files. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 13 fixtures and the resolved workspace check passed. |
| firebase emulators:exec --project demo-milesoft-app-kit --only auth "node auth-emulator-smoke.cjs" | Passed. The loopback Auth endpoint returned the demo project's config, and the CLI shut down the emulators. |
| flutter build apk --debug --no-pub and flutter build web --no-pub | Both passed in an ignored workspace probe importing the Firebase adapter. The original standalone path-only probe could not resolve private transitive packages. |
| flutter test --no-pub --platform chrome -r expanded | The test runner compiled the suite and then timed out with a stalled iframe after three minutes. Browser runtime checks remain pending. |
| OSV Scanner 2.7.1 scan source --lockfile=pubspec.lock | Scanned 77 packages and reported no issues. |
| git diff --check | Passed. |

The added hosted packages have cached BSD-style licence files. Preserve Chromium Authors notices for FlutterFire packages, Dart project notices for http, and Flutter Authors notices for plugin_platform_interface. The added Flutter Web Plugins package comes from the pinned Flutter SDK. The smoke check verified the CLI and local endpoint. The mocked SDK tests and compile probes do not constitute Auth flow or persistence evidence. Standalone private-package consumption is tracked in 02.25.

## 02.13 — Email and password authentication

**Date** — 2026-11-27  
**Scope** — T006 · AUT-001, AUT-002, AUT-005, AUT-006 · AC-002 · A1, A4  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Firebase CLI 15.35.0, local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/firebase_auth_test.dart -r expanded | Failed to compile before implementation because FirebaseAuthRepository was absent. |
| flutter test --no-pub -r expanded, from packages/milesoft_firebase | All nine package tests passed. Injected SDK cases covered disabled users, wrong passwords, duplicates, network errors, observer failures and sign-out racing sign-in. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed lib test | Passed for the Firebase package. |
| dart run tool/check_workspace_dependencies.dart | Passed. |
| flutter build web --no-pub --no-web-resources-cdn --output build/auth-emulator-web-probe | Passed in the ignored Flutter workspace probe. |
| firebase emulators:exec --project demo-milesoft-app-kit --only auth "node ../../build/phase2-sdk-workspace/run-auth-probe.cjs" | Passed using the compiled FlutterFire adapter in a temporary Chrome profile. Verified registration, duplicate signup, incorrect password, sign-out, sign-in with the same UID and session observation from a new repository over the existing SDK instance. |
| git diff --check | Passed. |

The browser probe configured SDK LOCAL persistence and used a synthetic identity. It did not restart Chrome or run on Android. Cross-restart persistence remains scheduled for 02.24. The full shared contract adds verification and password recovery in the next increment.

## 02.14 — Verification and recovery

**Date** — 2026-11-27  
**Scope** — T007 · AUT-003, AUT-004, BCK-009, NFR-SEC-010, NFR-REL-006 · A2, A7  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Firebase CLI 15.35.0, local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/email_actions_test.dart -r expanded | Failed to compile before implementation because email action configuration was absent. |
| flutter test --no-pub -r expanded, from packages/milesoft_firebase | All 14 tests passed. Five new cases cover hosted URL configuration, recovery privacy, local resend cooldown, refreshing verified claims and a reload racing sign-out. |
| firebase emulators:exec --config ../../backend/firebase/firebase.json --project demo-milesoft-app-kit --only auth "flutter test --no-pub test/email_actions_test.dart -r expanded" | Auth-only command succeeded. These five tests use an injected SDK fixture. |
| flutter build web --no-pub --no-web-resources-cdn --output build/auth-emulator-web-probe | Passed in the ignored workspace. |
| firebase emulators:exec --project demo-milesoft-app-kit --only auth "node ../../build/phase2-sdk-workspace/run-auth-probe.cjs" | Passed with the compiled FlutterFire adapter in Chrome. Verified the resend guard suppressed a second code, verification and reset consumed emulator-issued codes, invalid and previously consumed codes were rejected, reload updated the email_verified token claim, and the new password restored access to the same UID. Known and unknown reset requests both returned success and only the known account received an emulator code. |
| dart analyze --fatal-infos, format check, workspace dependency check and git diff --check | Passed. |

The emulator run used synthetic accounts and Firebase-hosted action defaults. Time-based expiry and live email delivery were not exercised. No live email was sent. Optional continuation URLs require host configuration and Firebase-authorized domains. Service-side enforcement and negative verification tests remain assigned to the profile, deletion and rules increments.

## 02.15 — Social authentication

**Date** — 2026-11-27  
**Scope** — T011 · AUT-007, AUT-008, AUT-013, AUT-014, AUT-015, NFR-PRI-007 · A8, SC-001  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/google_auth_test.dart -r expanded | Failed before implementation because the Google flow API was absent. |
| flutter pub get and flutter pub get --offline --enforce-lockfile | Passed. The lockfile adds google_sign_in 7.2.0 and five dependencies. The six cached licence files contain BSD-style terms and Flutter Authors notices. |
| flutter test --no-pub -r expanded, from packages/milesoft_firebase | All 19 tests passed. Five Google tests exercise Android credential exchange, web popup, reauthentication, safe outcomes, Firebase-selected UID and token-derived session restoration. |
| dart analyze --fatal-infos, from packages/milesoft_firebase | Passed after one style diagnostic was corrected. |
| dart format --output=none --set-exit-if-changed lib test | Passed. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 13 fixtures and the resolved graph passed. |
| flutter build web --no-pub and flutter build apk --debug --no-pub | Passed in an ignored workspace compile probe with the new Google SDK packages. These were compile checks. |
| OSV Scanner 2.7.1 scan source --lockfile=pubspec.lock | Scanned 83 packages and reported no issues. |
| git diff --check | Passed. |

The adapters let the platform SDKs handle OAuth and defer linking or replacement to Firebase project policy. Live Android and web sign-in, cancellation and collision verification remain scheduled for T020 using the separate nonproduction project. No live OAuth was attempted. Apple and iOS remain owner-deferred for this internal milestone, with applicability preserved for later releases.

## 02.16 — Reusable authentication screens

**Date** — 2026-11-27  
**Scope** — T008 · UI-001 through UI-009 · A1, A2, A4, A7, A11 · SC-003  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter test --no-pub test/auth_screens_test.dart -r expanded | Failed before implementation because the screen types were absent. An initial assertion also used the wrong guideline matcher API. |
| flutter test --no-pub test/auth_screens_test.dart --plain-name "mounted forms clear typed input on sign-out" -r expanded | Failed before the lifecycle fix because the mounted email field retained user input. Passed in the final suite. |
| flutter pub get --offline --enforce-lockfile | Passed using the existing Flutter and Material UI resolution. |
| flutter test --no-pub -r expanded, from packages/milesoft_auth | All 42 passed, including 13 widget cases. Covered required-field errors, keyboard focus, autofill hints, password visibility, loading, cancellation, verification callbacks and credential clearing. |
| Widget accessibility matrix | Passed labeled tap-target, Android target-size and text-contrast guidelines at 320 and 1280 logical pixels, with 100% and 200% text scale in light and dark. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed lib test | Passed after correcting the initial analyzer diagnostics and test semantics assertions. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 13 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |

Automated widget semantics and keyboard checks cover the reusable screens. Integrated Android and Chrome profiles and spoken screen-reader verification remain assigned to T020. Host routing, localized showcase copy and real provider wiring remain integration work.

## 02.17 — Profile package foundation

**Date** — 2026-11-27  
**Scope** — T012 · PRF-002 through PRF-007 · A9, A10 domain foundation  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0. Local branch working tree based on 41a98cb.

| Command | Outcome |
| --- | --- |
| flutter pub get --offline --enforce-lockfile and dart pub workspace list | Passed and listed the private profile member. No new third-party resolution. |
| dart test test/profile_test.dart -r expanded | Failed before implementation because the profile entry point and model types were absent. |
| dart test -r expanded, from packages/milesoft_profile | All six tests passed. Covered provisioned snapshots, schema and timestamp decoding, editable payloads, the Unicode name boundary and session scope identity. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed lib test | Passed after correcting two analyzer style diagnostics. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 14 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |

The package depends inward on core and defines only the provider-neutral profile contracts. Provisioning recovery, concurrent updates and backend privileged-field enforcement remain assigned to their implementation increments. Avatar storage and product extensions follow the owner-approved deferral.

## 02.18 — Profile management use cases

**Date** — 2026-11-27  
**Scope** — T009 and T013 · PRF-001, PRF-002, PRF-005, PRF-007 · A3, A9, A10  
**Environment** — Windows, Dart 3.14.0, local branch working tree based on 41a98cb. Repository tests used provider-neutral fixtures.

| Command | Outcome |
| --- | --- |
| dart test test/ensure_profile_test.dart test/update_profile_test.dart -r expanded | Failed before implementation because the workflow, draft and failure types were absent. |
| dart test -r expanded --coverage=coverage | All 13 profile tests passed. Merged VM line hits measured 102/113 (90.3%) for use cases and 175/189 (92.6%) for the profile package. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed lib test | Passed. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 14 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |

Use-case evidence covers coalesced provisioning and retry, missing data, foreign-owner rejection, observation cancellation, stale results, validated edits, offline and conflict recovery, and explicit retry after refresh. Service-level idempotency and concurrency remain assigned to the Firestore and emulator increments. The host must close the user-scoped use cases on sign-out, account switch or accepted deletion.

## 02.19 — Firestore profile repository

**Date** — 2026-11-28  
**Scope** — T014 · PRF-001, PRF-002, PRF-004, PRF-005, PRF-007 · A3, A9, A10  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Node 22.22.3, Firebase CLI 15.35.0. Local branch working tree based on 41a98cb.

| Check | Outcome |
| --- | --- |
| flutter test --no-pub test/firebase_profile_test.dart -r expanded | Failed before implementation because FirebaseProfileRepository was absent. |
| flutter pub get --offline --enforce-lockfile, dart analyze --fatal-infos, flutter test --no-pub -r expanded | Passed. All 25 Firebase tests passed, including six profile adapter cases. |
| dart run tool/test/check_workspace_dependencies_test.dart and dart run tool/check_workspace_dependencies.dart | All 14 fixtures and the resolved workspace check passed. |
| npm ci --offline --ignore-scripts --no-audit, npm run lint, npm run build | Passed with the generated lockfile. Initial registry requests timed out and were retried. |
| firebase emulators:exec --project demo-milesoft-app-kit --only auth,firestore,functions | The standard Windows Functions workers discovered both handlers but stalled on invocation. That attempt was stopped. |
| firebase emulators:exec --inspect-functions 9229 --project demo-milesoft-app-kit --only auth,firestore,functions "npm --prefix functions run test:emulator" | All five emulator tests passed. The direct handler test ran parallel Firestore transactions despite serialized callable transport in debug mode. Covered owner reads, denied writes and foreign reads, verified identities, deletion guard ordering, removed/disabled/revoked accounts, timestamp and revision handling, and competing edits. |
| OSV Scanner 2.7.1 for pubspec.lock and package-lock.json | First scan flagged uuid 9.0.1. After pinning the transitive override to 11.1.1, the scan reported no issues across 89 Dart and 333 npm entries. |
| git diff --check | Passed. |

All emulator requests used the local demo project. The CLI detected ambient Application Default Credentials. The suite used only the loopback Auth, Firestore and Functions emulators. Standard Windows worker concurrency and deployed behavior remain unverified. Avatar storage and product extensions remain owner-deferred.

## 02.20 — Profile management screens

**Date** — 2026-11-28  
**Scope** — T015 · PRF-002, PRF-005, UI-005, UI-007, UI-008, UI-009 · A9, A10, SC-003  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0. Widget tests used a provider-neutral fixture.

| Check | Outcome |
| --- | --- |
| flutter pub get --offline --enforce-lockfile | Passed using existing dependency resolutions. |
| flutter test --no-pub test/profile_screen_test.dart | Failed before implementation because the profile presentation entry point was absent. |
| dart tool/test/check_workspace_dependencies_test.dart and dart tool/check_workspace_dependencies.dart | All 14 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |
| flutter test --no-pub -r expanded | All 27 tests passed, including 14 widget cases. |
| dart analyze --fatal-infos and dart format --output=none --set-exit-if-changed lib test | Passed. |

The screen exposes display name and theme, with host-supplied localization and discard confirmation. Widget coverage exercises missing-profile recovery, keyboard focus, validation, draft recovery, unconfirmed saves, unsaved changes and user switches. The layout matrix covers light and dark themes at 100% and 200% text scale at 320 and 1280 logical pixels, including Flutter accessibility guidelines for labels, targets and contrast. Showcase routing is assigned to 02.23. Spoken screen reader output and platform accessibility checks remain open for 02.24. Avatar controls follow the owner-approved deferral.

## 02.21 — Account lifecycle and deletion

**Date** — 2026-11-28  
**Scope** — T016 and T017 · A11, A12, SC-002 · [requirement trace](tasks.md)  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Node 22, Firebase CLI 15.35.0. Synthetic data in `demo-milesoft-app-kit`.

| Check | Outcome |
| --- | --- |
| Initial TypeScript build and targeted Flutter deletion and password reauthentication tests | Failed before implementation because the deletion modules and password reauthentication behavior were absent. |
| flutter test --no-pub -r expanded and dart analyze --fatal-infos | Profile passed 29 tests and Firebase passed 27. Both analyzers reported no issues. |
| npm --prefix functions run lint and npm --prefix functions run build | Passed. |
| dart tool/test/check_workspace_dependencies_test.dart, dart tool/check_workspace_dependencies.dart and git diff --check | All 14 fixtures, resolved workspace checks and whitespace checks passed. |
| firebase emulators:exec --inspect-functions 9229 --project demo-milesoft-app-kit --only auth,firestore,functions with npm --prefix functions run test:emulator | All nine tests passed. Verified callable authorization, staleness, duplicate acceptance, blocked writes, overlapping cleanup leases, partial failure recovery within the simulated 24-hour target, Auth deletion, old session rejection and 30-day receipt expiry. The tests invoked the worker directly. The emulator skipped the scheduled trigger without Pub/Sub. |

Callers use SDK reauthentication with the current account. The callable verifies the session and the five-minute window, and atomically creates the deletion job, profile write guard and digest-keyed pending receipt. The anonymous status endpoint returns only status and uses a per-instance request cap. The accepted receipt lives in client memory. A lost response can be retried while the verified identity and job remain active. Losing the receipt after identity removal prevents further status lookups.

The reference scheduler runs every five minutes. It claims up to 20 due jobs per batch with five-minute leases, records completed cleanup handler IDs and retries failures with capped backoff. Product handlers must use stable IDs and be idempotent across overlapping invocations. Keep product write guards active through identity removal. The reference demo stores profile and identity data. Products must supply applicable file, device and product cleanup handlers under their approved retention policy. Worker audit messages carry event names only. Deployed scheduling and throughput remain unverified. Showcase composition remains assigned to 02.23.

## 02.22 — Firebase rules and emulator security

**Date** — 2026-11-28  
**Scope** — T018 · [requirement trace](tasks.md)  
**Environment** — Windows, Node 22, Firebase CLI 15.35.0, loopback Auth, Firestore and Functions with synthetic data in `demo-milesoft-app-kit`.

| Check | Outcome |
| --- | --- |
| Rules regression against the baseline | Failed as expected. Firestore returned 200 for a profile whose stored UID disagreed with its document key. |
| Type-check before extracting receipt throttle | Failed as expected because the throttle helper did not exist. |
| npm --prefix functions run lint and npm --prefix functions run build | Passed. |
| git diff --check | Passed. |
| firebase emulators:exec --inspect-functions 9229 --project demo-milesoft-app-kit --only auth,firestore,functions with npm --prefix functions run test:emulator | All 13 tests passed. Covered verified owner reads and missing profiles, denied direct access, malformed and privileged payloads, stale authentication, duplicate deletion, pending-deletion access, and receipt admission and expiration. |

The rule permits an individual verified-owner read while deletion is inactive. A missing profile remains recoverable. Profiles with mismatched stored ownership, collection listings, nested records, direct writes and private lifecycle records are denied. The callable checks run independently of rules. The Auth SDK rejects an emulator-issued token when verified under another project configuration. The receipt test checks a fixed per-instance budget and reset boundary without logging caller or receipt identifiers.

Storage is inapplicable to the demo because avatar uploads are owner-deferred. The loopback tests verify owner checks without App Check attestation. Deployed App Check, cross-project IAM, and production token enforcement remain live-only checks. See the [verification guide](quickstart.md#firebase-security-verification).

## 02.23 — Showcase integration

**Date** — 2026-11-28  
**Scope** — T019 · [requirement trace](tasks.md)  
**Environment** — Windows, Flutter 3.50.0 and Dart 3.14.0.

| Check | Outcome |
| --- | --- |
| flutter test --no-pub test/identity_showcase_test.dart before implementation | Failed because the identity environment and protected routes were absent. |
| flutter gen-l10n | Passed. Identity and legal-link copy use the existing showcase localization setup. |
| flutter test --no-pub -r expanded and dart analyze --fatal-infos in apps/showcase | All 20 tests passed. Covered fake-default journey, account switch, deletion, unsafe route refusal, emulator config refusal, and Phase 1 catalogue regressions. Final analysis reported no issues. |
| flutter build apk --debug --no-pub | Passed. Produced build/app/outputs/flutter-apk/app-debug.apk. |
| flutter build web --no-pub and final rebuild with --no-wasm-dry-run | Passed. Produced build/web. The first build also passed the Wasm dry run. |
| dart tool/test/check_workspace_dependencies_test.dart and dart tool/check_workspace_dependencies.dart | All 14 fixtures and the resolved workspace check passed. |
| git diff --check | Passed. |
| flutter test --no-pub -r expanded --timeout 20s in packages/milesoft_auth | Initial smoke run found six existing session fixture failures. Reusing the observed stream in the fixture restored all 42 tests. |

The showcase composes fake SDK ports by default. Emulator mode requires the exact approved demo project and binds Auth, Firestore and Functions to platform-local endpoints. The Android emulator option is restricted to debug builds. The demo uses email/password with the Firebase emulator and simulates Google only in fake mode. Configured HTTPS legal links are displayed in the identity flow. The real-product Google journey, device launches, restart persistence and platform accessibility matrix remain for 02.24. See the [showcase run guide](quickstart.md#showcase-identity).

## 02.24 — Security, accessibility and integration verification

**Date** — 2026-11-28  
**Scope** — T023 and T020 · [requirement trace](tasks.md)  
**Environment** — Windows, Flutter 3.50.0, Dart 3.14.0, Node 22.22.3, Firebase CLI 15.35.0, Java 21, Chrome 148 and isolated demo Firebase services.

| Check | Status | Evidence |
| --- | --- | --- |
| Workflow syntax and security | PASS | actionlint 1.7.7 exited 0. The existing Phase 0 quality job retains its name, read-only contents permission, unpersisted checkout credentials, SDKs, scans and builds. It adds the identity suites, locked Functions install, lint/build and the demo-only emulator suite without Firebase credentials. |
| Workspace parity | PASS | Offline lockfile enforced. Localization generated. Format check passed for 102 tracked and pending Dart sources after formatting the dependency checker. Scoped analysis reported no issues and all 14 dependency fixtures passed. The initial local root analysis included an old ignored build probe and was replaced with source-directory analysis. |
| Phase 0/1 and Phase 2 test parity | PASS | Core 42, UI 33, Auth 42, Profile 29, Firebase 27 and showcase 20 passed. Covered fake registration and reset, switching, protected routes, profile save and deletion. |
| Locked dependency scans | PASS | OSV Scanner 2.7.1 reported no issues in 98 Dart or 333 npm entries. |
| Android and web builds | PASS | Both explicit emulator variants built with the approved demo project. The fake builds also passed in 02.23. |
| Backend lint/build and first emulator attempt | FAIL | npm ci, ESLint and TypeScript passed. Auth smoke passed. The first Windows Functions run hit an occupied inspector port and two callable cases timed out. |
| Backend emulator retry | PASS | The Auth smoke and all 13 backend tests passed on inspector port 9244 in `demo-milesoft-app-kit`. Covered cross-user denial, stale sessions, protected writes, duplicate deletion, partial failures, retry leases and receipt expiry. |
| Chrome responsive and keyboard check | PASS | In fake mode the browser exposed labeled actions at 320 and 1280 CSS px. The Reset password semantic target measured 125 by 32 CSS px. Tab and Shift+Tab traversed Back, Create account and Back. A screenshot showed the focus treatment and sampled Sign in text contrast was 7.65:1. Invalid submission exposed an actionable email error in the accessibility tree. |
| Chrome discard dialog and restart | PASS | The browser exposed the `alertdialog` role and both actions. Keep editing preserved the focused draft value. In emulator mode a synthetic verified user signed in, saved a profile, reloaded the page, recovered the same profile field value and signed out. The initial AX read needed to focus the text field to expose its value. |
| Android emulator runtime | NOT VERIFIED | The demo APK installed on the phone and expanded AVDs. The phone run stopped on ADB authorization. The independent expanded retry launched the showcase activity, but Android displayed a System UI not responding dialog and the test could not reach the identity entry. Native restart and 200 percent font-scale observations remain open. |
| Automated 200 percent text and contrast | PASS | Auth, Profile and Phase 1 widget matrices passed in light/dark and narrow/wide layouts. Profile text contrast and representative Android target checks passed. Widget findings are distinct from runtime device evidence. |
| Real Google and live platform checks | NOT VERIFIED | No approved nonproduction Google-enabled Firebase app registration and synthetic collision fixtures were available in the workspace. Apple/iOS remains owner-deferred. Deployment, App Check and Cloud Scheduler delivery remain unverified. |
| Spoken screen reader | NOT VERIFIED | The Chrome accessibility tree and widget semantics were exercised. Spoken announcements require a screen reader session. |
| Repository and remote workflow | NOT VERIFIED | The demo config and Firestore rules exist in the working tree and are eligible for Git tracking. They are untracked in this checkout. The GitHub PR check and merge-enforcement evidence remains T022. |

Local browser captures are `apps/showcase/build/phase-2-chrome-focus.png` and
`apps/showcase/build/phase-2-chrome-validation.png`. The expanded Android
environment failure is captured in `apps/showcase/build/phase-2-android-expanded.png`.
These files are local build evidence. T020 remains open for the missing
device, Google and spoken accessibility evidence. T023 remains open for
Git tracking of the Firebase configuration and rules.

### 02.24 retry — 2026-11-28

ADB recognized the `MileSoft_Resizable` AVD at 1080 × 2400 and density 420.
The activity service was present, but the boot animation kept running and
`sys.boot_completed` remained unset during the retry and after a reboot
without wiping data. The Android identity and font-scaling checks remain
unverified. The demo config and rules were still untracked, and
`gh pr view` found no pull request for the Phase 2 branch.

### Android retry after the AVD finished booting — 2026-11-28

ADB reported boot complete on `emulator-5554`, and the showcase home screen
rendered. The first integration attempt timed out during Functions discovery
and received an empty Android UI hierarchy. The retry allowed more time for
discovery and retried empty hierarchy reads. Firestore exited during that run.
Subsequent checks found local Auth and Firestore already running. The
Functions-only launch loaded the profile and deletion callables with the
approved demo project.

Android rejected the available test APK with
`INSTALL_FAILED_UPDATE_INCOMPATIBLE` because the installed showcase used a
different signing key. The installed copy opened the identity route but
showed the setup-failure screen before sign-in. The existing installation was
preserved. Native session restoration and 200 percent text remain unverified.
The setup-failure capture is
`apps/showcase/build/phase-2-android-5554-identity.png`.

### Android retry after approved reinstall — 2026-11-28

The previously identified showcase installation was uninstalled with owner
approval. The replacement APK installed and opened the sign-in screen.
The device exposed its fake-mode hint, so this APK could not provide Firebase
session restoration evidence. A subsequent debug build with
`MILESOFT_IDENTITY_MODE=emulator` and
`MILESOFT_FIREBASE_PROJECT_ID=demo-milesoft-app-kit` built and installed
successfully. Auth, Firestore and the profile callables started locally.
The native identity route displayed “Identity setup failed. Check the demo
mode and project configuration.” before the email field appeared. Android
session restoration and 200 percent text remain unverified. The signing
conflict is cleared and the explicit demo APK is installed.

The Android Dart debugger confirmed `[core/no-app]` for `[DEFAULT]`.
The showcase initializes only a named Firebase app. The native FlutterFire
Firestore delegate resolves the default app while binding the Firestore
emulator, so initialization fails before the sign-in form appears.

### Android default Firebase app fix — 2026-11-28

The showcase now initializes the default Firebase app on Android before
binding the local SDKs and verifies the returned project ID. Web uses the
named app and the showcase still defaults to fake mode without demo config.
The demo settings are available in `apps/showcase/.env.example`. Flutter
reads the ignored local `.env` with `--dart-define-from-file=.env`.

The showcase suite passed all 23 tests, including Android and web app-name
selection and mismatched-project rejection. The explicit Android debug
APK built successfully from `.env`. Git confirmed that the local `.env`
is ignored. `dart analyze --fatal-infos lib test` reported no issues.

On `emulator-5554` the new APK opened the sign-in form and a verified
synthetic account reached the protected missing-profile screen. The first
two native runs did not open the editor after tapping Recover profile.

The local demo callables created and updated a synthetic profile for the
restart run. Android displayed its confirmed name, then restored the verified
session and the same name after force-stop and relaunch. At Android system
font scale 2.0, the name field measured `[63,557][1017,751]` physical pixels
and the sign-out control remained usable. The harness restored the prior font
scale. The local capture is `apps/showcase/build/phase-2-android-profile-200.png`.

Native submission from the profile editor remains unverified. Separate
attempts reached the editor and changed the name, but did not observe the
save confirmation. The showcase widget test passed the edit and save flow.

### Android profile save investigation — 2026-11-29

The Android check now reads the synthetic owner's document from the local
Firestore emulator before and after the Save action. It verifies the edited
name and exactly one revision increment before checking the inline message.
On the prior APK, Firestore remained at revision 0 with the original name.
A debugger trace reached the screen and Cubit save methods. Android logged
`firebase_functions/unknown` with a native API-key validation error before
the callable request reached the emulator.

The bootstrap regression failed with the old Android demo key. The updated
Android-only synthetic key satisfies the SDK's format check while continuing
to bind the client to the local demo endpoints.
[Firebase Installations Android options](https://github.com/firebase/firebase-android-sdk/blob/main/firebase-installations/REQUIRED_FIREBASE_OPTIONS_ANDROID.md)

**Result** — The rebuilt demo APK passed the native save and restart journey
on `emulator-5554`. Firestore stored the edited name and advanced from
revision 0 to 1. Android displayed the inline **Profile saved** message.
The session and saved name survived force-stop and relaunch. At system
font scale 2.0, the display-name field measured `[63,557][1017,751]`
physical pixels and sign-out completed. The prior font scale was restored.

All 23 showcase tests passed, analysis reported no issues, and the Android
debug APK built with `--dart-define-from-file=.env`. The native run log is
`apps/showcase/build/phase-2-android-native-save-fixed.log`. The native
run used a seeded profile to isolate saving. Missing-profile recovery,
the wider Android reference matrix, real Google sign-in and spoken
screen-reader checks remain separate verification items.

### Android missing-profile recovery — 2026-11-29

**PASS (T020).** The demo APK on the phone AVD (emulator-5554) signed in
with a fresh verified synthetic account. Firestore returned HTTP 404 for
the account's profile before recovery. Tapping **Recover profile** sent
an authenticated request to the local ensureProfile callable. The
editor opened, and Firestore returned a profile with the signed-in UID
and revision 0. The harness removed the disposable fixtures and exited 0.

Ran Firebase emulators:exec from backend/firebase with project
demo-milesoft-app-kit, Auth, Firestore and Functions, and inspector port
9244. It ran apps/showcase/build/phase-2-android-recovery-check.ps1
with -Device emulator-5554 -AuthOnly -UseInstalled. The first run opened
the editor but the harness timed out looking for a Display name label
in the Android UI dump. The successful retry used the editor's exposed
Save profile action as its readiness check.

The emulator configuration, Firestore rules and showcase .env.example
are staged and confirmed in the Git index. The workflow and its backend
test inputs remain working-tree changes. T020 remains open for the wider
Android reference matrix, real Google collision and spoken screen-reader
checks. Required remote PR enforcement remains T022 (02.26).

## 02.25 — Documentation and publication readiness

**Date** — 2026-11-29
**Scope** — T021, NFR-SEC-009 and SC-004
**Baseline** — HEAD 41a98cb with the Phase 2 working tree. No release artifact
or immutable consumer version was evaluated.

| Check | Status | Evidence |
| --- | --- | --- |
| Package documentation and metadata | PASS | Auth, Profile and Firebase each have a README, integration example and 0.1.0 changelog. The READMEs cover compatibility, migration, rollback and internal package status. Existing independent version metadata and publish_to: none were verified. Local package document links resolved. |
| SDK-free public imports | PASS | Compiled and ran the ignored build probe with dart compile exe using the workspace package configuration. It imported the Auth and Profile public domain libraries and printed the session-phase count and System theme value. dart tool/check_workspace_dependencies.dart passed. |
| Public runtime dependency resolution | PASS | In a new Flutter host outside the workspace, flutter pub get resolved all seven direct third-party runtime dependencies and their closure, including 40 hosted packages. The host declared neither MileSoft packages nor dependency overrides. |
| Unmodified standalone package resolution | BLOCKED | Both flutter pub get --offline and flutter pub get failed in a new Flutter host outside the workspace with explicit paths to all five MileSoft packages. Pub requires the same source for a dependency throughout the graph. milesoft_firebase declares a hosted constraint on milesoft_profile, while the test host declares it by path. No dependency overrides were used. |
| Disposable source export | PASS | Copied the five packages outside the workspace, removed workspace resolution and used explicit relative paths for the copy's first-party dependency edges. flutter pub get --offline and flutter test --no-pub passed. The test linked all six public Auth, Profile and Firebase libraries. The original manifests stayed intact. |
| Vulnerability scans | PASS | OSV-Scanner 2.7.1 scanned 98 Dart and 333 npm lockfile packages with zero issues reported. Separate scan source invocations with one --lockfile each passed after a combined invocation failed to select an extractor. |
| Licence findings | REVIEW | The 40 hosted Flutter runtime dependencies each provided a cached LICENSE file. Direct notices for bloc were MIT, and material_ui, FlutterFire and google_sign_in used BSD 3-Clause terms. Functions declares firebase-admin (Apache-2.0) and firebase-functions (MIT). The npm runtime lock entries report permissive licences. The sole entry without licence metadata, limiter, has an MIT notice in LICENSE.txt. Preserve applicable notices. The version-bound internal disposition remains for owner review and distribution licensing remains subject to ADR-013. |
| Publication dry run and name availability | INAPPLICABLE / NOT VERIFIED | All three packages use publish_to: none. No dry run, name-availability check or publication was performed. External distribution remains subject to ADR-002 and ADR-013. |

T021 remains open for unmodified standalone resolution through an approved
distribution method. Documentation and local findings are ready for review.

## 02.26 — Final acceptance and internal release readiness

**Date** — 2026-11-29  
**Recommendation** — **HOLD for internal v0.3.0.** Owner decision pending.  
**Reviewed source** — codex/phase-2-identity-profiles at HEAD
41a98cba9b46ae88bf9bc76d9976efba30eb4bfb plus staged, modified and
untracked Phase 2 files. HEAD matches current GitHub main. The Phase 2
working tree has no immutable candidate SHA.

The Phase 1 baseline 8f9e1b7 is an ancestor. Phase 0 completion
697147f is outside this ancestry. Its approved equivalent evidence is
recorded in the [internal release review](../../docs/development/Internal_Release_Review.md)
and [Phase 0 acceptance](../001-project-foundation/acceptance.md).
Reviewed tracked and staged changes with git diff --check HEAD and
inventoried pending additions separately. The baseline approval covers
the recorded Phase 0 and Phase 1 revisions.

| Gate | Status | Evidence and disposition |
| --- | --- | --- |
| SC-001, A1–A8 | HOLD | 02.09–02.16 and 02.23 cover registration, verification, credential errors, reset, route gates, sign-out and switching. 02.24 verifies valid session restart on the Android phone AVD and Chrome. The approved Android/web reference applicability and revoked-session restart matrix lack complete native evidence. Real Google sign-in remains unverified on both platforms. |
| SC-002, A3 and A9–A12 | Local evidence | 02.17–02.22 exercise provisioning, theme and profile edits, revisions, protected-field and ownership denial, reauthentication and deletion. The controlled emulator worker test exercised partial failure, retry within the simulated 24-hour target and 30-day receipt expiry. Android recovery from HTTP 404 and native save/restart passed in 02.24. |
| SC-003, AC-015 | HOLD | 02.20 and 02.24 record widget evidence, Chrome viewport and keyboard checks, and native phone profile/sign-out at 200%. The expanded Android attempt stopped at an OS dialog. Representative Android layout, navigation, controls and states across the approved profiles still need evidence. The internal quality ADR assigns spoken screen-reader checks and exhaustive accessibility measurements to future work. |
| SC-004, AC-018, DEV-001–004/007/009 | HOLD | Fake mode, demo project rejection, isolated local authorization and lifecycle checks, and workspace package metadata have evidence in 02.23–02.25. Demo config and rules are indexed. The workflow and required test inputs still need inclusion in the candidate, a passing required PR run, and traceable enforcement and owner evidence. |
| NFR-SEC-009 and licence | HOLD on owner disposition | 02.25 scanned 98 Dart and 333 npm locked entries without reported issues and recorded dependency notices. Owner review of internal licence and notice obligations remains pending against a version-bound candidate. |

### Requirement trace and exclusions

The [requirement-to-task mapping](tasks.md#acceptance-matrix)
identifies the implementing tasks. The evidence below reconciles their
verification and applicability for this review.

| Scope | Evidence and remaining verification |
| --- | --- |
| AUT-001–004, AUT-006, AUT-009–010 · AC-002/003/010 | 02.08–02.14, 02.16 and 02.23 record credential, verification/reset, delayed event and session transition, protected route and fake/showcase widget evidence. 02.22 exercises server authorization. Remaining end-to-end reference coverage is recorded under SC-001. |
| AUT-005 · NFR-PRI-007/008 | 02.13, 02.19 and 02.24 record session/token behavior, disabled or revoked credential denial and valid Android/Chrome restart. Complete applicable runtime revoked-session and privacy checks on the reference profiles before GO. |
| AUT-007/013 | 02.15 covers provider error mapping and mocked adapter behavior. Verify real Android and web Google use in an approved nonproduction project with synthetic identities, including Firebase-managed collision outcomes and the resulting UID/provider bindings. Explicit user-managed linking stays deferred. |
| AUT-008/014/015 | Owner-deferred for internal v0.3.0. Apple/iOS applicability must be revisited for any release that requires it. MFA and alternative production adapters remain deferred. |
| AUT-011/012 · AC-012 | 02.21–02.23 cover reauthentication, deletion acceptance, duplicate submission, progress, deliberate failures and worker recovery with emulator and widget evidence. |
| PRF-001/002/004/005/007 · AC-013 | 02.17–02.20 cover contracts, authoritative timestamps, revisions, theme and draft behavior. 02.22 verifies protected write denial. 02.24 confirms native recovery and save. |
| PRF-003/006 | Avatar storage and product-specific profile fields are owner-deferred. 02.19/02.22 cover rejection of unsupported or privileged fields. |
| BCK-001/002/007–013 · NFR-SEC-001–004/010–012 · NFR-PRI-001–003 | ADR-003/004 and 02.19, 02.21–02.24 cover demo isolation, callable authentication, ownership, schema validation, idempotency, safe failures and rules. Live deployment, genuine App Check enforcement and cross-product live isolation remain unverified. |
| BCK-004/014–016 · NFR-SEC-007/008 · NFR-PRI-006 | 02.21 and 02.22 record bounded retry and lease behavior, event-only audit output, receipt expiry and throttling. Cloud Scheduler delivery, deployed throughput and product-specific cleanup/retention require deployment evidence when applicable. |
| NFR-REL-001/002/004/006 · NFR-ACC-001–006 | 02.11, 02.13, 02.18 and 02.21 exercise scoped state, safe failure and retry. 02.16, 02.20 and 02.24 cover focus, semantics, text scale and contrast with the SC-003 runtime gap above. |

External distribution stays deferred under ADR-002 and ADR-013. The
02.25 source export passed and the unmodified standalone dependency
chain remains blocked. SC-004's internal package check is private
workspace metadata. Phase 3 shell work, Phase 4 billing, export,
analytics and production operations remain outside this assessment.

### Local regression and coverage rerun

Windows, Flutter 3.50.0 (ab2912035e), Dart 3.14.0 and Node 22.22.3.
The offline enforced Flutter lockfile resolved. Source-only Dart
analysis with fatal infos passed. The Dart format check covered
103 tracked and pending files with zero changes. The dependency
boundary check and all 14 direct Dart fixtures passed. Running the
fixture script with dart test initially returned no tests because it
is a direct executable.

| Suite | Passing tests | LCOV line hits |
| --- | ---: | --- |
| Core | 42 | 121/125 (96.8%) in reported Core files |
| UI | 33 | Coverage collected |
| Auth | 42 | 96/100 (96.0%) in reported domain and application files |
| Profile | 29 | 182/194 (93.8%) in reported domain and application files |
| Firebase | 27 | 280/332 (84.3%) in reported adapter files |
| Showcase | 23 | Coverage collected |

Each suite used flutter test --no-pub --coverage --reporter compact.
Coverage describes reported lines and does not measure omitted files
or deployed backend code. ESLint, TypeScript build and actionlint
1.7.7 passed in this rerun. The builds, backend emulator integration,
manual device journeys and lockfile scans rely on the recorded
02.24–02.25 runs.

### GitHub and owner decision

GitHub returned an empty all-states PR list for the Phase 2 branch.
The current baseline [Quality run](https://github.com/kondwa/milesoft-starter-kit/actions/runs/46015672749)
passed on push. Classic protection requires Phase 0 quality from GitHub
Actions app 15368 with strict base freshness. The branch rules query
returned no additional required status-check rule. The historical
[controlled red/green PR](https://github.com/kondwa/milesoft-starter-kit/pull/3)
establishes prior enforcement of the same named check. Candidate PR CI
and candidate enforcement reconciliation remain open.

T020, T021, T022 and T023 retain their open status. Owner review should
record HOLD or GO against the candidate SHA after required evidence is
available. Tagging, publication and deployment require separate decisions.

### 02.26 rerun after Phase 2 merge — 2026-11-29

**Recommendation: HOLD for internal v0.3.0.** Reviewed clean PR head
ae10d085ba0d97d208bf1577c3ea813f5168afd1. GitHub reports
[PR #8](https://github.com/kondwa/milesoft-starter-kit/pull/8) merged to
main as 392514539a7bcd74cbe186dc37602908466ba36a.

- **Required CI passed.** The [Phase 0 quality job](https://github.com/kondwa/milesoft-starter-kit/actions/runs/46264706918/job/141351976058)
  passed formatting, analysis, dependency boundaries, all Flutter suites,
  both lockfile scans, backend lint/build and isolated emulator tests,
  both Java setup steps, and Android and web builds. This verifies the
  Temurin pin fix on the runner and reruns the baseline regression suites.
  GitGuardian also passed on the PR head.
- **T023 verified.** The workflow, its backend inputs, emulator config,
  Firestore rules and example settings are committed. GitHub still
  requires Phase 0 quality from app 15368 with strict base freshness.
  PR #8 provides a passing check and a successful merge. The prior
  controlled red/green PR #3 demonstrates historical enforcement of
  the same check. No new controlled red run was performed for Phase 2.
- **SC-001 and SC-003 remain open.** No new evidence closes real Google
  sign-in and collision checks on Android and web, revoked-session
  restart coverage or the representative Android accessibility matrix.
  Spoken screen-reader checks remain future work for this release class.
- **SC-004 remains open.** ADR-013 now approves MIT for the five Dart and
  Flutter packages and each includes a licence. Version-bound review of
  dependency notices and an owner release decision are still pending.
  The package manifests now target OnePub, superseding the previous
  publish_to: none observations. Reconcile that change with the approved
  SC-004 wording and ADR-002. A clean external registry consumer remains
  unverified under T021.
- The baseline comparison flags existing Markdown hard-break spaces in
  the acceptance log. The rerun edits pass git diff --check.

T020, T021 and T022 remain open. This review records evidence and a
recommendation for owner disposition. Publication, tags and deployment
require separate authorization.

### Showcase QA Google bootstrap — 2026-11-29

The showcase accepts QA mode only with milesoft-appkit-qa. Android uses
the Firebase default app and the Google Sign-In SDK with an explicit Web
OAuth client ID. Chrome uses a named Firebase app and the Firebase popup
flow. The Android application ID is africa.milesoft.showcase. The
generated FlutterFire files and local .env.qa are ignored. Explicit Dart
options keep the Google Services Gradle plugin out of standard builds.

The four QA regressions failed before implementation because the new
mode and initializer did not exist. The corrected implementation passed
all 27 showcase tests, scoped Dart analysis and the workspace dependency
checker. The initial full-suite run caught a mis-scoped reauthentication
label, corrected before the passing rerun.

The generated Android JSON matches the project and package ID but
contains no OAuth client entry. The local Android run needs the QA Web
OAuth client ID and matching signing registration. Real Google sign-in,
collision, and revoked-session outcomes remain unverified. Profile and
deletion integration require the QA Firestore rules and callable
deployment. No cloud deployment was performed.

With all three generated QA files temporarily set aside, the default web
build, Android debug emulator build using .env.example, and QA web build
using .env.qa passed. The files were restored afterward. The initial
build attempts hit a concurrent Flutter SDK cache lock and the same
label compile error found by the test suite. The sequential rerun
completed successfully.

### Dotenv configuration and automatic profile provisioning — 2026-11-29

The showcase loads config/default.env and an optional, ignored
config/showcase.env through flutter_dotenv 6.0.2. The configuration is
limited to public client settings because Flutter bundles the asset.
Fake mode is the clean-checkout default. The package dependency has
an MIT notice and the updated OSV scan reported zero issues across
99 Dart lockfile entries.

A fresh account now opens an editor automatically after email
verification if the verified user's profile is missing. Provisioning
uses the existing idempotent repository operation. Retry rechecks
the profile and provisions again if needed. The shared presentation
keeps its explicit recovery flow by default.

The showcase registration test first failed on the old Recover profile
screen. After implementation, all 29 showcase and 30 profile tests
passed, including optional dotenv overrides and provisioning retry.
Scoped Dart analysis, locked offline resolution, workspace boundaries
and git diff --check passed.

The unauthenticated QA ensureProfile probe returned HTTP 404 and the
Firebase CLI could not list deployed functions for milesoft-appkit-qa.
The live failure was not reproduced with a signed-in test account.
The QA Firestore rules and us-central1 callable deployment must be
confirmed before live provisioning or recovery can be verified.

### Spark-only QA profiles — 2026-11-29

The live showcase in milesoft-appkit-qa uses Firebase Auth and Firestore
without a Functions instance. It provisions and edits profiles using
Firestore transactions, revision checks and server timestamps.
The dedicated Spark rules enforce verified ownership and the profile
schema, and a manual-cleanup marker blocks access. Live QA omits
self-service deletion. Administrative cleanup is documented in the
quickstart. This QA scope does not waive the original internal release
criteria for coordinated account deletion.

The Spark rules regression first failed against the callable-only
rules at the verified owner create assertion (HTTP 403). It passed
against firebase.spark.json using only the local Auth and Firestore
emulators. The matrix covered verified-owner creation and edit,
cross-user and unverified access, forbidden fields, forged timestamps,
stale revisions, client deletion, and manual-cleanup access blocking.
The Quality workflow now runs this isolated matrix.

The QA rules have not been deployed. Live profile provisioning and
Google collision verification still require the QA database and the
Spark rules deployment.

All 28 Firebase adapter and 29 showcase tests passed. Scoped Dart
analysis, Dart formatting, actionlint and git diff --check passed.

### Live Spark QA verification — 2026-11-29

The default Firestore database exists in milesoft-appkit-qa. The
Firebase Rules API, using the signed-in CLI account, returned a deployed
ruleset matching firestore.spark.rules. An initial Application Default
Credentials query failed on quota-project authorization.

A disposable verified password account passed against live Firebase APIs.
Firestore returned 404 for the missing profile, accepted creation and
an edit at revision 1, returned the saved owner/name/revision, and
rejected a stale revision with HTTP 403. After Admin revocation,
the Secure Token endpoint rejected the refresh token as TOKEN_EXPIRED.
The verification removed the test profile and Auth account.

The current QA Android debug APK built and started on emulator-5554
under africa.milesoft.showcase. Continue with Google opened the native
Google sign-in activity. Cancelling returned to showcase sign-in,
confirmed by a fresh Android accessibility snapshot after the first
snapshot failed. The local Flutter QA web server returned HTTP 200.
Browser control timed out before the web auth flow could be exercised.

Real Google success, same-email collision and provider/UID/profile
continuity on Android and web remain open. The live revocation result
covers the backend refresh token, and restart behavior in the Android
and web clients remains unverified. No release status changed.

### Android Google collision verification — 2026-11-29

A verified password-only QA user with an existing Firestore profile
signed in through Continue with Google on Android. The user supplied a
screenshot of the restored editor. The Firebase Admin lookup found
one matching user with the original UID and both google.com and
password providers. Firestore confirmed the original profile owner
and revision. This verifies the Android same-email linking case.
Web Google sign-in, an independent web collision, and revoked-session
restart remain open.

### Live QA revoked-session restart — 2026-11-29

The user reported successful web sign-in and supplied a screenshot of
the saved profile. This used the fixture already linked on Android.
An independent web collision remains open.

Firebase Admin confirmed revocation of the dedicated QA user's refresh
tokens. The initial update response omitted validSince, so the timestamp
was confirmed by reading the user back. After force-stopping and
relaunching Android and opening Identity and profile, a fresh UI dump
still showed Profile and Sign out. The immediate revoked-session restart
check failed to require fresh sign-in. The web reload remains unverified.

The user supplied follow-up captures after revocation. Web showed the
sign-in screen after reload. The original Android build still showed the
profile after a second restart. The Firebase adapter now forces a token
refresh before publishing a restored identity. A revoked-token fixture
first reproduced the defect, then exercises clearing the SDK session.

The patched QA APK installed in place without clearing Android app
data. A fresh UI dump after relaunch showed Sign in and Continue with
Google, with no protected profile. This verifies the revoked-session
restart fix on the phone AVD. Scoped Dart analysis and all 29 Firebase
adapter tests passed. The web sign-in screen was observed on the build
available when the user reloaded it.

### Web Google collision verification — 2026-11-29

The dedicated QA fixture was recreated as a verified password-only
Firebase user with an existing profile at revision 1. The user then
signed in with Google on the Chrome showcase at localhost:8085.
The screenshot showed the saved profile. A Firebase Admin lookup
confirmed one matching account, the same UID, and both google.com
and password providers. Firestore returned the original profile
with the same owner and revision. The web same-email linking case
passes independently of the Android case. This covers Firebase-managed
linking. Rejected collision and provider failure coverage remains
subject to the applicable verification matrix.

### Showcase sign-in and profile presentation — 2026-11-29

Create account and Reset password now sit below the sign-in and
provider actions inside the scrollable form. A narrow 320 logical pixel
widget test verifies that both links follow Sign in and remain reachable
at 200% text size. The order assertion failed before the change.

The verified showcase profile opens as a read-only summary card with
an initials avatar and a labelled pencil action. Editing uses the
presentation ThemeMode, and a confirmed save returns to the card and
applies that theme to the app. The provider-neutral stored values remain
compatible. The showcase journey verifies editing, return to the card,
theme application and reset after sign-out. The native phone and expanded
accessibility matrix remains open.

### Android profile accessibility spot check — 2026-11-29

ADB listed the resizable AVD online and the other three AVDs offline.
A fresh fake-mode APK build stalled in Gradle and was stopped. The local
QA override was restored and checked against its backup. The native
checks used the installed QA showcase and its existing profile session.

| Android layout | Text size | Edit pencil | Profile editor |
| --- | --- | --- | --- |
| Phone, 411 by 914 dp, light | Default | Labeled, enabled, 48 by 48 dp | Pencil opened the editor. Save measured 363 by 48 dp. Back returned to the card. |
| Expanded, 731 by 549 dp, dark | 200% | Labeled, enabled, 48 by 48 dp | Pencil opened the editor. Save measured 480 by 48 dp. Back returned to the card. |

Save was disabled for the untouched profile in both runs. Screenshots
were captured under the ignored showcase build directory. The harness
restored display size, font scale and night mode. The native sign-in,
validation, focus and dialog checks were not run in this spot check.
The representative Android accessibility matrix and T020 remain open.

### 02.26 release follow-up — 2026-11-30

**Recommendation — HOLD for internal v0.3.0.** Follow-up changes are on
codex/02-26-release-followup. The reviewed main commit is
79ae4dea6ecf259c8dcd6e52f3701d0235a22be2. Its tree matches PR #9 head
8600cdd0bef18ef589f370b9a5e1f258a4af9a68.

| Area | Verified evidence and disposition |
| --- | --- |
| Required CI and merge control | [PR #9](https://github.com/kondwa/milesoft-starter-kit/pull/9) merged after the required [Phase 0 quality job](https://github.com/kondwa/milesoft-starter-kit/actions/runs/46318729516/job/141521609360) passed all steps, including both rules suites and both builds. Main requires the same check from app 15368 with strict freshness. Prior PR #3 supplies the historical controlled red/green evidence. The uncommitted follow-up has no new PR run. |
| Android representative accessibility | A fresh fake-mode APK built and ran on the resizable AVD. Phone at 411 by 914 dp and expanded at 731 by 549 dp passed at default/light and 200%/dark. Sign in, Create account, Reset password, Edit profile, Save and Keep editing exposed 48 dp-high targets. The pencil was 48 by 48 dp. Required-email feedback was exposed, and Keep editing returned to the editor with Save enabled. Hardware Tab focused a sign-in input. The expanded 200% run passed after correcting the harness coordinates and output decoding. Display size, font scale and night mode were restored. |
| Android contrast | Representative rendered sign-in content colors sampled from captures were 16.31:1 for dark text on light and 14.42:1 for light text on dark. Secondary-action colors against the page were 6.14:1 and 10.93:1. Sampled field-outline colors against the page were 4.28:1 and 5.85:1. These samples cover representative controls rather than an exhaustive audit. |
| Approved scope | The owner approved administrative cleanup for live Spark QA, retained coordinated deletion verification in the emulator and kept OnePub distribution and clean registry-consumer evidence in scope. SC-002 and SC-004 now reflect that decision. |
| OnePub | ADR-002 records the target. Every first-party dependency edge uses the same private hosted source. Offline enforced workspace resolution, dependency boundaries and root Flutter analysis passed. All five OnePub dry runs passed with zero warnings in a disposable clean copy. A fresh external consumer with an empty cache failed because the configured registry could not resolve milesoft_firebase 0.1.0. T021 remains open. |
| Dependency notices and independent review | The lockfile delta from PR #8 adds only flutter_dotenv 6.0.2, whose cached MIT notice was inspected in the dotenv verification. The earlier dependency findings and ADR-013 remain applicable. The owner has approved scope. No independent review of the changed access controls, credential handling and distribution policy was supplied, and GitHub lists zero submitted reviews on PR #9. The solo-maintainer ADR requires that review, plus a decision bound to the final revision. |
| Local QA artifacts | The follow-up removes the tracked local QA environment file and three screenshots from Git's index and ignores those paths. The local copies were preserved. The earlier merged commit still contains them. |

T022 remains open for the OnePub consumer, independent review, final
candidate CI and the version-bound owner decision. No package upload,
release tag or deployment was performed.

### Published OnePub consumer verification — 2026-11-30

T021 passed after the owner published the packages. A new Flutter host
outside the workspace started with an empty Pub cache and explicitly
resolved all five MileSoft packages at 0.1.0 from the private OnePub
registry. The lockfile recorded hosted sources and archive hashes.
No dependency overrides were used. The standalone public-import smoke
test passed. All five downloaded packages included LICENSE files, and
their library source matched the current follow-up source after newline
normalization.

T022 remains open for independent review of access controls, credential
handling and distribution, required CI on the follow-up candidate, and
an owner decision bound to that exact source revision.

### Internal owner self-review amendment — 2026-11-30

The owner removed the independent-review requirement for internal
development releases. Phase 2 can use the owner's version-bound
self-review under the [amended governance](../../docs/adr/solo-maintainer-release-governance.md#internal-self-review).
The post-merge reviewer comments remain supporting evidence.

PR #10 passed the required Quality and GitGuardian checks. Its tested
tree matches merge commit 5d348987a82ede66d247204095e015be38179696.
The OnePub consumer verification remains complete. T022 still requires
disposition of the historical QA API-key finding, the owner's documented
review, and explicit release authorization for the exact candidate SHA.
