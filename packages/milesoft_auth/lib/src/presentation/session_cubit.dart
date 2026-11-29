import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';

/// Session state and the lifetime of associated user-scoped UI data.
final class AuthSessionState {
  const AuthSessionState(this.snapshot, this.generation);

  final AuthSession snapshot;
  final int generation;
}

final class AuthSessionCubit extends Cubit<AuthSessionState> {
  AuthSessionCubit(this._auth)
    : super(const AuthSessionState(AuthSession.initializing(), 0)) {
    _subscription = _auth.observeSession().listen(
      _observe,
      onError: _observationError,
      onDone: _observationEnded,
    );
  }

  final AuthUseCases _auth;
  late final StreamSubscription<AuthSession> _subscription;
  bool _signingOut = false;
  bool _requireExplicitAuthentication = false;
  bool _closing = false;

  void _observe(AuthSession snapshot) {
    if (_closing || _requireExplicitAuthentication) return;
    _replace(snapshot);
  }

  void _observationError(Object error, StackTrace stack) {
    _observationEnded();
    if (!_closing) addError(error, stack);
  }

  void _observationEnded() {
    if (_closing || _requireExplicitAuthentication) return;
    _replace(
      AuthSession.recoverableError(AuthFailureReason.network.toFailure()),
    );
  }

  void _replace(AuthSession snapshot, {bool invalidateScope = false}) {
    if (identical(state.snapshot, snapshot) && !invalidateScope) return;
    final scopeChanged =
        invalidateScope ||
        state.snapshot.identity?.uid != snapshot.identity?.uid;
    emit(AuthSessionState(snapshot, state.generation + (scopeChanged ? 1 : 0)));
  }

  /// Immediately invalidates the active scope and blocks stale provider events.
  Future<void> signOut() async {
    if (_closing || _signingOut) return;
    _signingOut = true;
    _requireExplicitAuthentication = true;
    _replace(const AuthSession.signedOut(), invalidateScope: true);
    try {
      final result = await _auth.signOut();
      if (result case Failed<void>(:final failure) when !_closing) {
        _replace(AuthSession.recoverableError(failure));
      }
    } finally {
      _signingOut = false;
    }
  }

  /// Coordinates an explicit registration or sign-in from the active scope.
  ///
  /// The observer normally owns identity updates. After an explicit sign-out,
  /// only a successful new authentication can restore access.
  Future<Result<AuthIdentity>> authenticate(
    Future<Result<AuthIdentity>> Function() submit,
  ) async {
    if (_closing || _signingOut) {
      return Failed(AuthFailureReason.operationInProgress.toFailure());
    }
    final generation = state.generation;
    final result = await submit();
    if (!_closing &&
        _requireExplicitAuthentication &&
        state.generation == generation &&
        result is Success<AuthIdentity>) {
      _requireExplicitAuthentication = false;
      _replace(AuthSession.authenticated(result.value));
    }
    return result;
  }

  @override
  Future<void> close() async {
    _closing = true;
    await _subscription.cancel();
    await super.close();
  }
}
