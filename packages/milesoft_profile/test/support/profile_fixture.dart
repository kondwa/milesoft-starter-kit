import 'dart:async';

import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

Profile snapshot({String uid = 'owner', int revision = 0}) => Profile(
  uid: uid,
  displayName: '',
  theme: ProfileTheme.system,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026).add(Duration(seconds: revision)),
  revision: revision,
);

final class ProfileFixture implements ProfileRepository {
  final updates = StreamController<Result<Profile?>>.broadcast();
  Future<void> close() async => updates.close();
  final patches = <ProfilePatch>[];
  int ensureCalls = 0;
  int readCalls = 0;
  Future<Result<Profile>> Function()? provision;
  Future<Result<Profile?>> Function()? read;
  Future<Result<Profile>> Function(ProfilePatch)? update;

  @override
  Future<Result<Profile>> ensure(ProfileSessionScope scope) {
    ensureCalls++;
    return provision?.call() ?? Future.value(Success(snapshot()));
  }

  @override
  Future<Result<Profile?>> get(ProfileSessionScope scope) {
    readCalls++;
    return read?.call() ?? Future.value(Success(snapshot()));
  }

  @override
  Stream<Result<Profile?>> watch(ProfileSessionScope scope) => updates.stream;

  @override
  Future<Result<Profile>> save(ProfileSessionScope scope, ProfilePatch patch) {
    patches.add(patch);
    return update?.call(patch) ??
        Future.value(Success(snapshot(revision: patch.expectedRevision + 1)));
  }
}
