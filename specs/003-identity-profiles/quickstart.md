# Validation guide — Identity and Profiles

These are planned commands and results. The Phase 2 packages, config and scripts will be added by subsequent increments.

## Workspace and backend

1. Run `flutter pub get --enforce-lockfile`, `dart pub workspace list`, `dart analyze --fatal-infos packages apps/showcase/lib apps/showcase/test tool`, and the workspace boundary checker and fixture suite. Format tracked Dart sources and run core/auth/profile domain tests and Flutter widget/Cubit suites.
2. In 02.12, validate Auth-only startup from backend/firebase with `firebase emulators:exec --project demo-milesoft-app-kit --only auth "node auth-emulator-smoke.cjs"`. For 02.13–02.14, from packages/milesoft_firebase run `firebase emulators:exec --config ../../backend/firebase/firebase.json --project demo-milesoft-app-kit --only auth "flutter test --no-pub test/firebase_auth_test.dart"`. Substitute `test/email_actions_test.dart` for 02.14. Both host suites use loopback Auth on port 9099. In 02.19 and later, from backend/firebase/functions run `npm ci`, `npm run lint` and `npm run build`. From backend/firebase run `firebase emulators:exec --project demo-milesoft-app-kit --only auth,firestore,functions "npm --prefix functions run test:emulator"` once scripts exist. On Windows, use `--inspect-functions 9229` if standard Functions workers fail to load. The suite also runs handler transactions directly and in parallel against Firestore, including when callable transport is serialized in debug mode. Use web host 127.0.0.1 or Android AVD host 10.0.2.2, Auth 9099, Firestore 8080 and Functions 5001. Set the same project ID across app, CLI and Admin SDK, bind all enabled services before use and scope cleartext to debug.
3. From apps/showcase run `flutter test --no-pub`, `flutter build apk --debug --no-pub`, and `flutter build web --no-pub`. Launch on both targets. Default fake mode must work without Firebase access. Validate emulator mode with the [showcase demo .env setup](#showcase-identity). Reject missing or mismatched configuration.
4. Test independent host consumption with a temporary app outside the workspace and explicit local package paths, no dependency overrides. Prove SDK-free domain imports with a Dart compilation check using Flutter workspace resolution. The packages include Flutter presentation dependencies, so verify full package consumption from a standalone Flutter host. Verify public entry points and no private imports. Report publication dry runs inapplicable while packages use publish_to: none. Check dependency licences, notices, vulnerability scans and actual required remote CI.

## Verification matrix

| Evidence | Criteria | Expected result |
| --- | --- | --- |
| Fake and auth emulator, Android and web | A1–A7 | Register, verify, restore across restart, recover, protect routes and sign out. Inject offline, duplicate, invalid-code and delayed-session cases. |
| Real Google, dedicated nonproduction project | A8 | Android and web success, cancellation and documented collision cases with observed UID, provider bindings, verification and profile ownership. Record automatic and rejected outcomes separately. |
| Functions and Firestore emulators | A3, A6, A9–A12 | Concurrent provisioning, conflict recovery, verified-owner access, negative rules and callable tests, time bounds and retention. Inject partial cleanup, worker overlap, stale leases and failure after identity removal. Assert old sessions and mutations paused across deletion cannot recreate a profile. |
| Android phone/expanded and Chrome 320/1280 | SC-003 | Light/dark, default/200% text, reachable controls, names/states, visible forward and reverse keyboard focus on web, contrast and target sizes. Record representative manual and automated checks. |
| CI, builds and consumer | SC-004 | Retain existing tests and catalogue, validate private package metadata, record exact commands, revisions, outputs and uncovered checks. |

Record Apple and iOS as owner-deferred for this internal release. Local tests exercise worker scheduling logic through explicit invocations and do not certify live Cloud Scheduler delivery.

## Showcase identity

Open **Identity and profile** from the existing showcase. Fake mode is the
default and keeps all data in memory. Register with a synthetic `.test`
email and the on-screen demo password. Use **Simulate email verification**
to provision and open the profile. If provisioning fails, use **Retry**. Fake mode
simulates Google sign-in and email delivery. It completes deletion on the
first status refresh.

Start the loopback Firebase emulators from `backend/firebase` with
`firebase emulators:start --project demo-milesoft-app-kit --only auth,firestore,functions`.
From `apps/showcase`, copy `.env.example` to `config/showcase.env`, then
run `flutter run`. For a debug APK, run `flutter build apk --debug --no-pub`.
The showcase uses flutter_dotenv to load the Git-ignored override asset.
If the override is absent, the bundled default selects fake mode.
Only put public client settings in the override because Flutter bundles it.
Build release artifacts without the local override to retain fake mode.
Stop and rerun Flutter after adding or replacing the override.
Use Chrome on the emulator host or an Android debug AVD. The app binds the web
SDKs to `127.0.0.1` and the Android SDKs to `10.0.2.2`.
Use the verification link printed by the Auth emulator. The emulator mode
uses email/password only. Real Google validation uses the separately approved
nonproduction project. For local end-to-end deletion, run the worker against
the demo emulators. The status screen retains the receipt in memory while
the identity view remains open.

Use optional `MILESOFT_PRIVACY_URL` and `MILESOFT_TERMS_URL` Dart defines to
display HTTPS legal links. Unconfigured links are omitted.

## Firebase security verification

The local suite checks Firestore with client Auth tokens and tests callable
authorization separately because Firebase Admin bypasses rules. Profile
documents are readable only by their verified owner while deletion is inactive.
Queries, client writes, nested documents and private lifecycle records are
denied. The Auth SDK checks the token's Firebase project. The emulator suite
does not certify deployed cross-project IAM or production token enforcement.

Cloud Storage is outside this increment because the owner deferred avatar
uploads and the demo has no bucket or client files. A product that enables
Storage must provide and test its own deny-by-default rules.

The loopback demo uses synthetic identities and no App Check attestation.
For a deployed product, configure attestation with the host's Android and web
providers. Enable Firestore enforcement in the Firebase console and set
`enforceAppCheck: true` on applicable callable registrations. Verify valid,
missing and invalid attestations in a dedicated nonproduction project before
release. Use the same owner, verified-session and freshness
checks with or without attestation. The receipt status endpoint must remain
usable after sign-out while returning status alone. Keep app attestation,
Firebase Auth and receipt possession independent.
[Firestore App Check enforcement](https://firebase.google.com/docs/app-check/enable-enforcement) ·
[Callable App Check enforcement](https://firebase.google.com/docs/app-check/cloud-functions)

## Standalone package resolution

For the 02.25 check, create a Flutter host outside the repository and
declare explicit local paths to the five MileSoft packages (Core, UI,
Auth, Profile and Firebase). Run `flutter pub get` without dependency
overrides. Pub currently rejects this setup because the package
manifests declare versioned hosted dependencies for their private
transitive MileSoft packages. Workspace resolution satisfies those
dependencies inside this repository.

A local source export can exercise the libraries from a separate host
by giving the exported manifests explicit paths to each other. The
original workspace manifests remain the inputs for the distribution
readiness check. An approved distribution channel with all transitive
versions resolvable remains subject to ADR-002 and ADR-013.

## Live Google verification in the showcase

Use the dedicated nonproduction project `milesoft-appkit-qa`. Enable
Google and Email/Password in Firebase Authentication. Register Android
as `africa.milesoft.showcase`, register the signing SHA-1, and authorize
the hostname used for web testing. Use a Google Play AVD and synthetic
accounts.

Generate Android and web client options from `apps/showcase`:

```powershell
flutterfire configure --project=milesoft-appkit-qa --platforms=android,web
```

Copy `.env.qa.example` to `.env.qa` if you do not already have one.
Populate the platform API keys and app IDs, messaging sender ID, and
web auth domain from the generated FlutterFire options.
For Android, set `MILESOFT_QA_GOOGLE_CLIENT_ID` to the **Web application**
OAuth client ID from the same project, typically available as a
client type 3 entry after Google sign-in is configured. Use the public
client ID only. The generated files and `.env.qa` are Git-ignored.
The app initializes Firebase explicitly from these bundled client values.
FlutterFire may re-add the Google Services Gradle plugin when run again.
Remove those generated plugin lines so standard builds stay independent
of the QA files.

```powershell
Copy-Item .env.qa config/showcase.env
flutter run -d chrome --web-port=8085
flutter run -d <android-device-id>
```

If the web origin uses localhost, authorize localhost in the test
project. The QA client uses Auth and direct Firestore transactions. Create the
default Cloud Firestore database in the QA project and deploy the
QA rules from `backend/firebase` after reviewing any existing rules
for that project:

```powershell
firebase deploy --config firebase.spark.json --only firestore:rules --project milesoft-appkit-qa
```

The QA rules allow verified owners to create and edit their own profile
with server timestamps and revision checks. QA hides self-service
deletion. To clean up a synthetic account, record its UID, create a
`deletionJobs/{uid}` marker as an administrator to block access, delete
the Auth identity and then delete `profiles/{uid}`. Leave the marker
until any previously issued ID token has expired. Use the Firebase
console or an authorized administrative tool for this cleanup.

For local regression of the Spark rules, build the existing test
fixtures and use the Spark config with the demo project:

```powershell
npm --prefix functions run build
firebase emulators:exec --config firebase.spark.json --project demo-milesoft-app-kit --only auth,firestore "node --test spark-rules-smoke.cjs"
```

The existing default Firebase configuration continues to exercise the
callable-backed lifecycle. Scheduled deletion and receipts are deferred
for the live Spark showcase, and the original internal v0.3.0 acceptance
criteria continue to govern that release.
