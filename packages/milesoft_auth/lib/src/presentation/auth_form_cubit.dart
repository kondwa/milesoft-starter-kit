import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/src/presentation/session_cubit.dart';
import 'package:milesoft_core/milesoft_core.dart';

enum AuthFormPhase { idle, submitting, succeeded, failed }

/// Transient feedback for one form. Credentials stay out of the state.
final class AuthFormState {
  const AuthFormState._(this.phase, [this.failure]);

  final AuthFormPhase phase;
  final Failure? failure;
}

final class AuthFormCubit extends Cubit<AuthFormState> {
  AuthFormCubit(this._session) : super(_idle) {
    _generation = _session.state.generation;
    _subscription = _session.stream.listen(_sessionChanged);
  }

  static const _idle = AuthFormState._(AuthFormPhase.idle);
  final AuthSessionCubit _session;
  late final StreamSubscription<AuthSessionState> _subscription;
  late int _generation;
  bool _closing = false;

  /// Generation of the user scope that owns this form.
  int get scopeGeneration => _session.state.generation;

  /// Scope changes let mounted views clear caller-invisible text inputs.
  Stream<int> get scopeChanges =>
      _session.stream.map((state) => state.generation).distinct();

  void _sessionChanged(AuthSessionState session) {
    if (_closing || session.generation == _generation) return;
    _generation = session.generation;
    emit(_idle);
  }

  Future<void> authenticate(
    Future<Result<AuthIdentity>> Function() operation,
  ) => submit(
    () async => (await _session.authenticate(operation)).map<void>((_) {}),
  );

  Future<void> submit(Future<Result<void>> Function() operation) async {
    if (_closing || _session.isClosed) return;
    _sessionChanged(_session.state);
    if (state.phase == AuthFormPhase.submitting) return;

    final generation = _generation;
    emit(const AuthFormState._(AuthFormPhase.submitting));
    try {
      final result = await operation();
      if (!_isCurrent(generation)) return;
      emit(switch (result) {
        Success<void>() => const AuthFormState._(AuthFormPhase.succeeded),
        Failed<void>(:final failure) =>
          AuthFailureReason.fromFailure(failure) == AuthFailureReason.cancelled
              ? _idle
              : AuthFormState._(AuthFormPhase.failed, failure),
      });
    } catch (_) {
      if (_isCurrent(generation)) emit(_idle);
      rethrow;
    }
  }

  bool _isCurrent(int generation) =>
      !_closing &&
      !_session.isClosed &&
      _session.state.generation == generation;

  @override
  Future<void> close() async {
    _closing = true;
    await _subscription.cancel();
    await super.close();
  }
}
