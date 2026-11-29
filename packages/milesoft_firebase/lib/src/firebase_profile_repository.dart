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

  /// Uses direct client transactions with the dedicated Spark Firestore rules.
  FirebaseProfileRepository.firestoreOnly({
    required this._firestore,
    required this._currentScope,
  }) : _functions = null;

  final FirebaseFirestore _firestore;
  final FirebaseFunctions? _functions;
  final ProfileSessionScope? Function() _currentScope;

  @override
  Future<Result<Profile>> ensure(ProfileSessionScope scope) =>
      _functions == null
      ? _writeProfile(scope)
      : _call(scope, 'ensureProfile', const {});

  @override
  Future<Result<Profile>> save(ProfileSessionScope scope, ProfilePatch patch) =>
      _functions == null
      ? _writeProfile(scope, patch: patch)
      : _call(scope, 'updateProfile', patch.toJson());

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
        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) {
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
    final response = await _functions!
        .httpsCallable(name)
        .call<Object?>(payload);
    final data = response.data;
    if (data is! Map || data.keys.any((key) => key is! String)) {
      throw const FormatException('Invalid profile response.');
    }
    return _decode(Map<String, Object?>.from(data));
  });

  Future<Result<Profile>> _writeProfile(
    ProfileSessionScope scope, {
    ProfilePatch? patch,
  }) => _run(scope, () async {
    final document = _document(scope);
    final write = await _firestore.runTransaction<Result<Profile?>>((
      transaction,
    ) async {
      if (!_isCurrent(scope)) {
        return _failure<Profile?>(ProfileFailureReason.staleSession);
      }
      final profile = _readSnapshot(await transaction.get(document));
      if (!_isCurrent(scope)) {
        return _failure<Profile?>(ProfileFailureReason.staleSession);
      }
      if (profile != null && profile.uid != scope.uid) {
        return _failure<Profile?>(ProfileFailureReason.ownerMismatch);
      }
      if (patch == null) {
        if (profile != null) return Success(profile);
        transaction.set(document, {
          'uid': scope.uid,
          'schemaVersion': Profile.currentSchemaVersion,
          'displayName': '',
          'theme': ProfileTheme.system.name,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'revision': 0,
        });
      } else {
        if (profile == null) {
          return _failure<Profile?>(ProfileFailureReason.missingProfile);
        }
        if (profile.revision != patch.expectedRevision) {
          return _failure<Profile?>(ProfileFailureReason.conflict);
        }
        transaction.update(document, {
          if (patch.displayName case final String name) 'displayName': name,
          if (patch.theme case final ProfileTheme theme) 'theme': theme.name,
          'updatedAt': FieldValue.serverTimestamp(),
          'revision': patch.expectedRevision + 1,
        });
      }
      return const Success(null);
    });
    if (write case Failed<Profile?>(:final failure)) {
      throw _ProfileWriteFailure(ProfileFailureReason.fromFailure(failure)!);
    }
    if (write case Success<Profile?>(value: final Profile existing)) {
      return existing;
    }
    if (!_isCurrent(scope)) {
      throw const _ProfileWriteFailure(ProfileFailureReason.staleSession);
    }
    final snapshot = await document.get(
      const GetOptions(source: Source.server),
    );
    final confirmed = _readSnapshot(snapshot);
    if (confirmed == null || snapshot.metadata.hasPendingWrites) {
      throw const _ProfileWriteFailure(ProfileFailureReason.notConfirmed);
    }
    return confirmed;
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
    } on _ProfileWriteFailure catch (error) {
      return _failure(
        _isCurrent(scope) ? error.reason : ProfileFailureReason.staleSession,
      );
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

final class _ProfileWriteFailure implements Exception {
  const _ProfileWriteFailure(this.reason);

  final ProfileFailureReason reason;
}
