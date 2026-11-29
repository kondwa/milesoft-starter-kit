import 'package:milesoft_auth/src/domain/auth_failure.dart';
import 'package:milesoft_auth/src/domain/auth_identity.dart';
import 'package:milesoft_auth/src/domain/auth_repository.dart';
import 'package:milesoft_auth/src/domain/auth_session.dart';
import 'package:milesoft_core/milesoft_core.dart';

enum _Operation { credentials, verification, recovery, signOut, reload }

/// Application operations for a single host-owned authentication scope.
///
/// Create one instance per repository scope so forms share duplicate guards
/// and the verification cooldown. The cooldown is local feedback. The provider
/// or backend remains responsible for abuse controls.
final class AuthUseCases {
  AuthUseCases(
    this._repository, {
    required this._clock,
    required Duration verificationCooldown,
  }) : _verificationCooldown = verificationCooldown {
    if (verificationCooldown <= Duration.zero) {
      throw ArgumentError('Verification cooldown must be positive.');
    }
  }

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+$');
  static const _passwordRequired = ValidationIssue(
    fieldKey: 'password',
    code: 'required',
  );

  final AuthRepository _repository;
  final Clock _clock;
  final Duration _verificationCooldown;
  final _activeOperations = <_Operation>{};
  DateTime? _lastVerificationAttempt;

  AuthCapabilities get capabilities => _repository.capabilities;

  Stream<AuthSession> observeSession() => _repository.observeSession();

  Future<Result<AuthIdentity>> register({
    required String email,
    required String password,
  }) => _submitPassword(email, password, _repository.register);

  Future<Result<AuthIdentity>> signInWithPassword({
    required String email,
    required String password,
  }) => _submitPassword(email, password, _repository.signInWithPassword);

  Future<Result<AuthIdentity>> signInWithProvider(AuthProvider provider) =>
      _submitProvider(provider, _repository.signInWithProvider);

  /// Sign-out can run while credential work is pending. The presentation
  /// scope owns stale-result invalidation and session transition handling.
  Future<Result<void>> signOut() =>
      _run(_Operation.signOut, _repository.signOut);

  Future<Result<AuthIdentity?>> reloadIdentity() =>
      _run(_Operation.reload, _repository.reloadIdentity);

  /// Apply the host-supplied cooldown from dispatch, even if delivery fails.
  Future<Result<void>> requestEmailVerification() =>
      _run(_Operation.verification, () async {
        final now = _clock.nowUtc();
        final last = _lastVerificationAttempt;
        if (last != null && now.difference(last) < _verificationCooldown) {
          return Failed(AuthFailureReason.rateLimited.toFailure());
        }
        _lastVerificationAttempt = now;
        return _repository.requestEmailVerification();
      });

  Future<Result<void>> requestPasswordReset(String email) async {
    final address = email.trim();
    final issue = _emailIssue(address);
    if (issue != null) return _invalid([issue]);
    if (!capabilities.supports(AuthProvider.emailPassword)) {
      return Failed(AuthFailureReason.providerUnavailable.toFailure());
    }
    return _run(_Operation.recovery, () async {
      final result = await _repository.requestPasswordReset(address);
      // Normalize a credential miss if an adapter reports one. The repository
      // still owns enumeration-safe behavior at the provider boundary.
      if (result case Failed<void>(:final failure)
          when AuthFailureReason.fromFailure(failure) ==
              AuthFailureReason.invalidCredentials) {
        return const Success<void>(null);
      }
      return result;
    });
  }

  Future<Result<void>> reauthenticateWithPassword(String password) async {
    if (password.isEmpty) return _invalid([_passwordRequired]);
    if (!capabilities.supports(AuthProvider.emailPassword)) {
      return Failed(AuthFailureReason.providerUnavailable.toFailure());
    }
    return _run(
      _Operation.credentials,
      () => _repository.reauthenticateWithPassword(password),
    );
  }

  Future<Result<void>> reauthenticateWithProvider(AuthProvider provider) =>
      _submitProvider(provider, _repository.reauthenticateWithProvider);

  Future<Result<AuthIdentity>> _submitPassword(
    String email,
    String password,
    Future<Result<AuthIdentity>> Function({
      required String email,
      required String password,
    })
    submit,
  ) async {
    final address = email.trim();
    final issue = _emailIssue(address);
    final issues = [?issue, if (password.isEmpty) _passwordRequired];
    if (issues.isNotEmpty) return _invalid(issues);
    if (!capabilities.supports(AuthProvider.emailPassword)) {
      return Failed(AuthFailureReason.providerUnavailable.toFailure());
    }
    return _run(
      _Operation.credentials,
      () => submit(email: address, password: password),
    );
  }

  Future<Result<T>> _submitProvider<T>(
    AuthProvider provider,
    Future<Result<T>> Function(AuthProvider) submit,
  ) async {
    if (provider == AuthProvider.emailPassword ||
        !capabilities.supports(provider)) {
      return Failed(AuthFailureReason.providerUnavailable.toFailure());
    }
    return _run(_Operation.credentials, () => submit(provider));
  }

  Future<Result<T>> _run<T>(
    _Operation operation,
    Future<Result<T>> Function() submit,
  ) async {
    if (!_activeOperations.add(operation)) {
      return Failed(AuthFailureReason.operationInProgress.toFailure());
    }
    try {
      return await submit();
    } finally {
      _activeOperations.remove(operation);
    }
  }

  static ValidationIssue? _emailIssue(String email) {
    if (email.isEmpty) {
      return const ValidationIssue(fieldKey: 'email', code: 'required');
    }
    if (!_emailPattern.hasMatch(email)) {
      return const ValidationIssue(fieldKey: 'email', code: 'invalid_format');
    }
    return null;
  }

  static Failed<T> _invalid<T>(Iterable<ValidationIssue> issues) =>
      Failed(Failure(FailureCode.validation, fieldIssues: issues));
}
