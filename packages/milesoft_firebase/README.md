# MileSoft Firebase

`FirebaseDeletionRepository` uses the host-configured Functions SDK and a
callback for the active verified profile scope. Status uses the receipt alone
and remains available after sign-out. Bind the SDK to the isolated demo
emulator before constructing adapters for local verification.

Private Flutter workspace package for Firebase implementations of MileSoft ports.

## Auth emulator bootstrap

Initialize a fresh Firebase app with host-supplied demo options. Create Auth
from that app and await `connectFirebaseAuthEmulator` before making Auth calls
or wiring a repository. Use `demo-milesoft-app-kit` for the showcase and CLI.
Supply platform and endpoint explicitly: use `loopback` with `127.0.0.1` for
web and host tests, or `androidAvd` with `10.0.2.2` for an Android virtual
device, both on port 9099. If binding fails, discard that instance. Keep emulator
traffic local and allow cleartext only in Android debug configuration.

The package maps Firebase users and recognized exception codes to MileSoft
types. The operation boundary must rethrow unknown exceptions. Domain and
presentation code consume the provider-neutral auth package.

Resolved with Firebase Auth 7.1.0 and Firebase Core 5.2.0. Retain applicable
BSD licence notices when redistributing dependencies.

## Email/password repository

Create a single `FirebaseAuthRepository` for each host-owned Auth instance.
The repository uses Firebase's session storage. On Android, retain the SDK's
native persistence. On web, the host may await `setPersistence(Persistence.LOCAL)`
after configuring the emulator and before constructing the repository.
Subscribe to `observeSession()` for initialization and the SDK's current user.

Sign-out suppresses pending credential results and clears the SDK session
after an in-flight credential operation settles. The presentation scope
can restrict access as soon as the user requests sign-out. The repository also supports verification, password recovery and optional Google sign-in.

## Verification and password reset

The adapter uses Firebase-hosted email actions. Hosts may supply
`verificationContinueUrl` and `passwordResetContinueUrl` as deployment
configuration. Use HTTPS URLs on Firebase-authorized domains and keep them
independent of incoming deep links and user input. With both unset the SDK
uses the project's default hosted handler.

Known, unknown and disabled email addresses receive the same public reset
success where Firebase reports a credential miss. Enable Firebase's email
enumeration protection in the selected project and rely on provider-side
abuse controls. The use-case resend interval provides local feedback and
suppresses extra dispatches. After verification, `reloadIdentity()` reloads
the user and refreshes the SDK token for a verified identity. Protected
services must independently check the verification claim.

See the Firebase documentation for [hosted email actions](https://firebase.google.com/docs/auth/flutter/passing-state-in-email-actions)
and the [Auth emulator](https://firebase.google.com/docs/emulator-suite/connect_auth).

## Google sign-in

Enable Google only in the host's approved Firebase project and supply the
appropriate flow when constructing the repository.

- Android uses the official Google Sign-In SDK. Register the Android
  application ID and its debug or release signing SHA-1 in the matching Firebase
  project. Initialize `GoogleSignIn.instance` once before passing it to
  `FirebaseGoogleSignIn.android`. Supply the project's web OAuth client ID as
  `serverClientId` when the Android configuration does not provide one.
- Web uses `FirebaseGoogleSignIn.web()`. Enable Google, configure the Firebase
  `authDomain`, authorize the deployed app domain, and verify the Firebase
  OAuth callback at `https://<authDomain>/__/auth/handler` in the provider
  configuration. Invoke the popup directly from a user action. Firebase and
  Google SDKs handle the OAuth exchange. The adapter exposes no redirect mode.
- Leave the Google option unset when the host cannot provide an approved
  platform setup. The reference Android Google flow requires a nonproduction
  project and a device with Google services for live checks.

Firebase resolves trusted-provider linking or replacement according to the
configured project. The adapter uses the returned UID and restores the
active provider from Firebase's token metadata. If Firebase rejects a collision,
the adapter returns a safe account-collision failure. Product profiles remain
UID-scoped. Explicit user-managed linking, Apple sign-in and iOS validation
are deferred for internal v0.3.0 under the owner decision.

See the official [Firebase federated sign-in guide](https://firebase.google.com/docs/auth/flutter/federated-auth),
[Google Sign-In Android setup](https://pub.dev/packages/google_sign_in_android),
and [Firebase account behavior](https://firebase.google.com/docs/auth/users).

## Profiles

Use Firestore and Functions instances from the same Firebase app. In demo
mode bind both with `connectFirebaseProfileEmulators` before constructing
`FirebaseProfileRepository`. Bind Auth separately before authentication.
Inject the host's current verified profile scope and stop subscriptions when
that scope ends.

Profile reads use the server. Watch observations report cached snapshots as
recoverable offline results, preserving the caller's draft. Provisioning and
edits go through `ensureProfile` and `updateProfile`. An edit carries only
the approved fields and expected revision. On a conflict, refresh and let the
user explicitly retry. The server derives the UID, checks the deletion guard
and live session, and owns timestamps and revisions. Avatar storage and
product extensions follow the approved v0.3.0 deferral.


For the Spark QA showcase, use `FirebaseProfileRepository.firestoreOnly`
with the dedicated Firestore rules. It creates missing profiles and
applies revision-checked edits through transactions with server
timestamps. Keep account cleanup administrative in that configuration.

## Integration and compatibility

Requires Dart 3.14 or later within Dart 3 and Flutter 3.50 or later.
Use the host's Firebase app and region for all adapters. Use the default
app on Android and a named app for the showcase on web. Confirm the
project before creating SDK instances. The Flutter package supplies client
adapters. Run or deploy Firestore rules and Functions separately for the
chosen project. See the [emulator example](example/README.md).

Before migrating, confirm existing provider UIDs and match the callable
region, payloads and rules to the client version. Validate changes in an
isolated project. For rollback, restore a compatible client, Functions
and rules revision together. Preserve in-flight deletion jobs, receipt
expiry and worker retry semantics. Product-specific cleanup belongs in
the backend deletion integration.

Version 0.1.0 is independently versioned and configured for the private OnePub registry.
Distribution and package licensing require owner approval under ADR-002
and ADR-013. See the [changelog](CHANGELOG.md).
