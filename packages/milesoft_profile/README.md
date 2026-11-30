# MileSoft Profile

Private Dart workspace package for profile snapshots, edits and repository
contracts. Import `package:milesoft_profile/milesoft_profile.dart`.

Use `Profile` for authoritative read snapshots. Its serialized form contains a
schema version, opaque owner UID, UTC timestamps and a revision. Read adapters
convert service-specific types to the provider-neutral format and can ignore
additional fields in the current schema version.

Use `ProfilePatch` to submit a trimmed display name or a Light, Dark or System
theme choice with the revision from the last confirmed profile. The write
payload contains only the editable values and expected revision. The host
supplies the active UID and session generation through `ProfileSessionScope`.
The service derives ownership from authenticated credentials.

The domain entry point uses `milesoft_core` for `Result`. The separate
presentation entry point uses Flutter and `milesoft_ui`.

## Profile workflows

Create a `ProfileUseCases` instance for the active user and session generation.
Call `ensure()` after registration or to recover a missing profile. Overlapping
ensure requests share the same operation. Call `get()` for a single snapshot or
`watch()` for updates.

Stage edits against the last confirmed snapshot, then call `saveDraft()`.
After a recoverable save failure, `refreshDraft()` loads the latest revision
and retains the staged values for an explicit retry. Call `close()` when the
user signs out, switches accounts or accepts deletion. It clears drafts, releases
observers and invalidates late results. The service owns canonical data,
authorization and cross-client idempotency.

## Profile screen

Import `package:milesoft_profile/milesoft_profile_presentation.dart` and give
`ProfileScreen` a `ProfileCubit` for the active verified session, localized
`ProfileScreenCopy`, and a discard-confirmation callback. Replace the Cubit
when the verified session changes and close both the retired Cubit and its
`ProfileUseCases`. The screen edits display name and theme and displays the
saved status after the repository confirms the update.

## Account deletion

Use `AccountDeletionScreen` with an `AccountDeletionCubit` scoped to the
verified session. Supply localized confirmation, consequences and any
applicable store subscription cancellation guidance. The authentication
callback can use the existing MileSoft password or linked-provider
reauthentication flow. Return a failed result on cancellation.

On acceptance, close the profile scope, clear sensitive app state and sign
out. Keep the accepted deletion Cubit available for status on the signed-out
screen. It holds the receipt in memory until disposal. If the request response
is lost, the service can return the same receipt after reauthentication while
the job is active and the identity still exists. If that receipt is lost after
identity removal, this client cannot recover it. Keep receipt values out of
logs, routes and persistent client storage.

## Compatibility and migration

Requires Dart 3.14 or later within Dart 3 and a compatible Flutter SDK.
The reference toolchain uses Flutter 3.50. See the
[session-scoped example](example/README.md). Preserve owner UIDs and
server revisions when migrating existing records to schema version 1.
Verify the transformation on isolated data before switching the host.
For rollback, restore compatible client and server versions together.
Preserve accepted deletion jobs and receipts across a rollback.

Version 0.1.0 is independently versioned and configured for the private OnePub registry.
Distribution and package licensing require owner approval under ADR-002
and ADR-013. See the [changelog](CHANGELOG.md).
