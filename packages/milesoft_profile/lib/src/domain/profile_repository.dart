import 'package:milesoft_core/milesoft_core.dart';

import 'package:milesoft_profile/src/domain/profile.dart';

/// Identifies one authenticated host scope, including a new login as the same
/// user. The service still derives ownership from authenticated credentials.
final class ProfileSessionScope {
  ProfileSessionScope({required this.uid, required this.generation}) {
    if (uid.trim().isEmpty || generation < 0) {
      throw ArgumentError('Invalid profile session scope.');
    }
  }

  final String uid;
  final int generation;

  @override
  bool operator ==(Object other) =>
      other is ProfileSessionScope &&
      uid == other.uid &&
      generation == other.generation;

  @override
  int get hashCode => Object.hash(uid, generation);
}

/// Owner-scoped profile operations with provider-neutral outcomes.
abstract interface class ProfileRepository {
  /// Returns the existing profile or provisions it once for the current user.
  Future<Result<Profile>> ensure(ProfileSessionScope scope);

  /// Returns null when the current user has no profile yet.
  Future<Result<Profile?>> get(ProfileSessionScope scope);

  /// Observes the current profile and later changes in order.
  /// Cancel when the owning session scope ends.
  Stream<Result<Profile?>> watch(ProfileSessionScope scope);

  /// Commits editable fields based on the expected revision. Reports conflicts
  /// as failures and returns the authoritative snapshot on a successful save.
  Future<Result<Profile>> save(ProfileSessionScope scope, ProfilePatch patch);
}
