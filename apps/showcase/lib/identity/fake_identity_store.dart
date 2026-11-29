import 'package:milesoft_auth/testing.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

final class FakeIdentityStore
    implements ProfileRepository, AccountDeletionRepository {
  FakeIdentityStore(this._auth, this._scope);

  final FakeAuthRepository _auth;
  final ProfileSessionScope? Function() _scope;
  final _profiles = <String, Profile>{};
  final _receipts = <String, DeletionStatus>{};
  int _nextReceipt = 0;

  bool _active(ProfileSessionScope scope) => _scope() == scope;
  Failed<T> _stale<T>() =>
      Failed(ProfileFailureReason.staleSession.toFailure());

  @override
  Future<Result<Profile>> ensure(ProfileSessionScope scope) async {
    if (!_active(scope)) return _stale();
    return Success(
      _profiles.putIfAbsent(scope.uid, () {
        final time = DateTime.now().toUtc();
        return Profile(
          uid: scope.uid,
          displayName: '',
          theme: ProfileTheme.system,
          createdAt: time,
          updatedAt: time,
          revision: 0,
        );
      }),
    );
  }

  @override
  Future<Result<Profile?>> get(ProfileSessionScope scope) async =>
      _active(scope) ? Success(_profiles[scope.uid]) : _stale();

  @override
  Stream<Result<Profile?>> watch(ProfileSessionScope scope) =>
      Stream.fromFuture(get(scope));

  @override
  Future<Result<Profile>> save(
    ProfileSessionScope scope,
    ProfilePatch patch,
  ) async {
    if (!_active(scope)) return _stale();
    final current = _profiles[scope.uid];
    if (current == null || current.revision != patch.expectedRevision) {
      return Failed(ProfileFailureReason.conflict.toFailure());
    }
    final profile = Profile(
      uid: current.uid,
      displayName: patch.displayName ?? current.displayName,
      theme: patch.theme ?? current.theme,
      createdAt: current.createdAt,
      updatedAt: DateTime.now().toUtc(),
      revision: current.revision + 1,
    );
    _profiles[scope.uid] = profile;
    return Success(profile);
  }

  @override
  Future<Result<DeletionReceipt>> request(ProfileSessionScope scope) async {
    if (!_active(scope)) return _stale();
    final authenticated = _auth.lastAuthenticatedAt;
    if (authenticated == null ||
        DateTime.now().toUtc().difference(authenticated) >
            const Duration(minutes: 5)) {
      return Failed(Failure(FailureCode.authorization));
    }
    _profiles.remove(scope.uid);
    _auth.removeAccount(scope.uid);
    final receipt = DeletionReceipt('demo-${++_nextReceipt}');
    _receipts[receipt.value] = DeletionStatus.pending;
    return Success(receipt);
  }

  @override
  Future<Result<DeletionStatus>> status(DeletionReceipt receipt) async {
    if (!_receipts.containsKey(receipt.value)) {
      return Failed(Failure(FailureCode.authorization));
    }
    _receipts[receipt.value] = DeletionStatus.complete;
    return const Success(DeletionStatus.complete);
  }
}
