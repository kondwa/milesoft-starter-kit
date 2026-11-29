import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

/// Firebase profile access scoped to the host's current verified session.
final class FirebaseProfileRepository implements ProfileRepository {
  FirebaseProfileRepository({
    required FirebaseFirestore firestore,
    required FirebaseFunctions functions,
    required this._currentScope,
  }) : _firestore = firestore,
       _functions = functions {
    if (firestore.app.name != functions.app.name ||
        firestore.app.options.projectId != functions.app.options.projectId) {
      throw ArgumentError('Profile SDKs must use the same Firebase app.');
    }
  }

  final FirebaseFirestore _firestore;
  final FirebaseFunctions _functions;
  final ProfileSessionScope? Function() _currentScope;

  @override
  Future<Result<Profile>> ensure(ProfileSessionScope scope) =>
      _call(scope, 'ensureProfile', const {});

  @override
  Future<Result<Profile>> save(ProfileSessionScope scope, ProfilePatch patch) =>
      _call(scope, 'updateProfile', patch.toJson());

  @override
  Future<Result<Profile?>> get(ProfileSessionScope scope) =>
      _run(scope, () async {
        final snapshot = await _document(scope)
            .get(const GetOptions(source: Source.server));
        return _readSnapshot(snapshot);
      });

  @override
  Stream<Result<Profile?>> watch(ProfileSessionScope scope) async* {
    if (!_isCurrent(scope)) {
      yield _failure(ProfileFailureReason.staleSession);
      return;
    }
    try {
      await for (final snapshot in _document(
        scope,
      ).snapshots(includeMetadataChanges: true)) {
        if (!_isCurrent(scope)) {
          yield _failure(ProfileFailureReason.staleSession);
          return;
        }
        if (snapshot.metadata.isFromCache) {
          yield Failed(Failure(FailureCode.transient));
          continue;
        }
        final result = await _run(scope, () async => _readSnapshot(snapshot));
        if (!_isCurrent(scope)) {
          yield _failure(ProfileFailureReason.staleSession);
          return;
        }
        yield result;
      }
    } on FirebaseException catch (error) {
      if (!_isCurrent(scope)) {
        yield _failure(ProfileFailureReason.staleSession);
      } else {
        final failure = _mapError(error);
        if (failure == null) rethrow;
        yield Failed(failure);
      }
    }
  }

  DocumentReference<Map<String, dynamic>> _document(
    ProfileSessionScope scope,
  ) => _firestore.doc('profiles/${scope.uid}');

  Future<Result<Profile>> _call(
    ProfileSessionScope scope,
    String name,
    Map<String, Object> payload,
  ) => _run(scope, () async {
    final response = await _functions
        .httpsCallable(name)
        .call<Object?>(payload);
    final data = response.data;
    if (data is! Map || data.keys.any((key) => key is! String)) {
      throw const FormatException('Invalid profile response.');
    }
    return _decode(Map<String, Object?>.from(data));
  });

  Future<Result<T>> _run<T extends Profile?>(
    ProfileSessionScope scope,
    Future<T> Function() operation,
  ) async {
    if (!_isCurrent(scope)) return _failure(ProfileFailureReason.staleSession);
    try {
      final profile = await operation();
      if (!_isCurrent(scope)) {
        return _failure(ProfileFailureReason.staleSession);
      }
      if (profile != null && profile.uid != scope.uid) {
        return _failure(ProfileFailureReason.ownerMismatch);
      }
      return Success(profile);
    } on FirebaseException catch (error) {
      if (!_isCurrent(scope)) {
        return _failure(ProfileFailureReason.staleSession);
      }
      final failure = _mapError(error);
      if (failure == null) rethrow;
      return Failed(failure);
    } on FormatException {
      return _failure(
        _isCurrent(scope)
            ? ProfileFailureReason.notConfirmed
            : ProfileFailureReason.staleSession,
      );
    }
  }

  bool _isCurrent(ProfileSessionScope scope) =>
      !scope.uid.contains('/') && _currentScope() == scope;

  static Profile? _readSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    return data == null ? null : _decode(data);
  }

  static Profile _decode(Map<String, Object?> data) => Profile.fromJson({
    ...data,
    if (data['createdAt'] case final Timestamp stamp)
      'createdAt': stamp.toDate().toUtc().toIso8601String(),
    if (data['updatedAt'] case final Timestamp stamp)
      'updatedAt': stamp.toDate().toUtc().toIso8601String(),
  });

  static Failed<T> _failure<T>(ProfileFailureReason reason) =>
      Failed(reason.toFailure());

  static Failure? _mapError(FirebaseException error) {
    if (error case FirebaseFunctionsException(
      details: final Map<dynamic, dynamic> details,
    )) {
      if (error.code == 'aborted' && details['reason'] == 'conflict') {
        return ProfileFailureReason.conflict.toFailure();
      }
      if (error.code == 'failed-precondition' &&
          details['reason'] == 'pending_deletion') {
        return Failure(
          FailureCode.authorization,
          fieldIssues: [
            const ValidationIssue(
              fieldKey: 'profile',
              code: 'pending_deletion',
            ),
          ],
        );
      }
    }
    return switch (error.code) {
      'unauthenticated' ||
      'permission-denied' => Failure(FailureCode.authorization),
      'invalid-argument' => ProfileFailureReason.invalidEdit.toFailure(),
      'not-found' => ProfileFailureReason.missingProfile.toFailure(),
      'aborted' ||
      'unavailable' ||
      'deadline-exceeded' ||
      'resource-exhausted' => Failure(FailureCode.transient),
      _ => null,
    };
  }
}
