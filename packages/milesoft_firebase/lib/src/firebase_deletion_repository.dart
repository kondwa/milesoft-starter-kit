import 'package:cloud_functions/cloud_functions.dart' hide Result;
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';

final class FirebaseDeletionRepository implements AccountDeletionRepository {
  FirebaseDeletionRepository(this._functions, this._currentScope);

  final FirebaseFunctions _functions;
  final ProfileSessionScope? Function() _currentScope;

  @override
  Future<Result<DeletionReceipt>> request(ProfileSessionScope scope) async {
    if (_currentScope() != scope) return _stale();
    final result = await _call('requestAccountDeletion', const {}, (data) {
      if (data case {'receipt': final String value, 'status': 'pending'}
          when RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(value)) {
        return DeletionReceipt(value);
      }
      throw const FormatException();
    });
    return _currentScope() == scope ? result : _stale();
  }

  @override
  Future<Result<DeletionStatus>> status(DeletionReceipt receipt) => _call(
    'deletionStatus',
    {'receipt': receipt.value},
    (data) => switch (data) {
      {'status': 'pending'} => DeletionStatus.pending,
      {'status': 'complete'} => DeletionStatus.complete,
      _ => throw const FormatException(),
    },
  );

  Failed<T> _stale<T>() =>
      Failed(ProfileFailureReason.staleSession.toFailure());

  Future<Result<T>> _call<T>(
    String name,
    Map<String, Object> payload,
    T Function(Object?) decode,
  ) async {
    try {
      final response = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return Success(decode(response.data));
    } on FirebaseFunctionsException catch (error) {
      final details = error.details;
      final reason = details is Map ? details['reason'] : null;
      final code = switch (error.code) {
        'unauthenticated' ||
        'permission-denied' ||
        'not-found' ||
        'failed-precondition' => FailureCode.authorization,
        'invalid-argument' => FailureCode.validation,
        _ => FailureCode.transient,
      };
      return Failed(
        Failure(
          code,
          fieldIssues: [
            if (reason == 'recent_login')
              const ValidationIssue(fieldKey: 'deletion', code: 'recent_login'),
          ],
        ),
      );
    } on FormatException {
      return Failed(Failure(FailureCode.transient));
    }
  }
}
