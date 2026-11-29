# MileSoft Auth

Private Dart workspace package for provider-neutral identity and authentication.
The public library defines identity snapshots, provider capabilities, session
states and the `AuthRepository` port. It uses core `Result` and `Failure` types
for outcomes. See the [example](example/README.md) for the import path and a
session observer. Use the in-memory adapter for tests or compose the Firebase adapter in the host.

Create one `AuthUseCases` instance per host repository scope and inject a clock
and a positive verification resend interval. Overlapping credential operations
return an in-progress failure. Sign-out stays available during credential work.
The resend interval governs local feedback. Provider or backend controls govern
abuse protection and enumeration-safe recovery.

Import `milesoft_auth_presentation.dart` for the session and form Cubits and
the protected-route policy. Create one session Cubit per host auth scope and
close forms before the session Cubit. Clear host-owned user data when the
session generation changes. Return destinations must match an allowlisted
internal path without parameters or fragments. Services enforce authorization
independently.

## In-memory test adapter

Import `package:milesoft_auth/testing.dart` for `FakeAuthRepository`.
Use a synthetic `.test` email and `FakeAuthRepository.testPassword`.
Inject a clock for deterministic authentication timestamps, call
`completeVerification` and reload to simulate verification, and use
`failNext` for recoverable failures and cancellation. Dispose the repository
to release observers and clear demo data.

The fake uses one fixed synthetic password and keeps accounts in memory.
Verification and reset send no email. It provides simulated Google sign-in,
without real OAuth, Firebase collision behavior, token persistence or any
production security guarantees.

## Reusable authentication screens

Import `milesoft_auth_presentation.dart` for
`AuthCredentialsScreen.signIn`, `registration`, `passwordReset`,
`reauthentication` and `AuthVerificationScreen`. Supply localized
`AuthScreenCopy` and credential field labels from the host's translations.
Map typed failures to safe display text and wire the supplied callbacks to
`AuthUseCases` or the host's flow policy.

Give each mounted flow a host-owned form Cubit and close it when the flow
ends. An optional cancellation callback owns navigation. Pass the optional
provider action only when the host enables that provider. The verification
screen accepts separate resend and refresh callbacks and success copy.
Credential fields support autofill, keyboard entry and password visibility.
The screen clears typed input when its authentication scope changes.

Use the existing MileSoft Material theme. The forms use shared buttons and
design tokens and Material text fields for autofill and password controls.


## Compatibility and migration

Requires Dart 3.14 or later within Dart 3 and a compatible Flutter SDK.
The reference toolchain uses Flutter 3.50. Declare the package in an
existing MileSoft workspace member and follow the [session example](example/README.md).
When adopting this package, map the existing provider's identity to its
stable UID and move credential state and route decisions into the host
auth scope. Keep user data keyed by the existing UID during rollout.
For rollback, restore the previous host adapter and compatible lockfile.

Version 0.1.0 is independently versioned and configured for the private OnePub registry.
Distribution and package licensing require owner approval under ADR-002
and ADR-013. See the [changelog](CHANGELOG.md).
