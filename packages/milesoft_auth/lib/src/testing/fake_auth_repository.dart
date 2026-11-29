import 'dart:async';

import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';

/// Operations with a one-shot failure injection point.
enum FakeAuthOperation {
  register,
  signInWithPassword,
  signInWithProvider,
  signOut,
  requestEmailVerification,
  requestPasswordReset,
  reloadIdentity,
  reauthenticateWithPassword,
  reauthenticateWithProvider,
}

/// Deterministic, in-memory adapter for tests and demonstrations.
final class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({required this._clock});

  static const testPassword = 'milesoft-demo-only';

  final Clock _clock;
  final _accounts = <String, AuthIdentity>{};
  final _failures = <FakeAuthOperation, AuthFailureReason>{};
  final _changes = StreamController<AuthSession>.broadcast();
  var _nextId = 1;
  AuthIdentity? _current;
  DateTime? _lastAuthenticatedAt;
  AuthSession _snapshot = const AuthSession.signedOut();

  @override
  final capabilities = AuthCapabilities([
    AuthProvider.emailPassword,
    AuthProvider.google,
  ]);

  DateTime? get lastAuthenticatedAt => _lastAuthenticatedAt;

  /// Sets the result for the next invocation of this operation.
  void failNext(FakeAuthOperation operation, AuthFailureReason reason) {
    _ensureOpen();
    _failures[operation] = reason;
  }

  /// Simulates a verification action. Reload the identity to observe it.
  void completeVerification(String email) {
    _ensureOpen();
    final address = _address(email);
    final account = _accounts[address];
    if (account == null) throw StateError('Unknown fake account.');
    _accounts[address] = AuthIdentity(
      uid: account.uid,
      email: account.email,
      provider: account.provider,
      emailVerified: true,
    );
  }

  void simulateSessionError(AuthFailureReason reason) {
    _ensureOpen();
    _publish(AuthSession.recoverableError(reason.toFailure()));
  }

  /// Erases synthetic credentials before the showcase clears its session.
  void removeAccount(String uid) {
    _ensureOpen();
    _accounts.removeWhere((_, identity) => identity.uid == uid);
  }

  @override
  Stream<AuthSession> observeSession() {
    _ensureOpen();
    return AuthSession.observe(
      () => Stream.multi((observer) async {
        if (_changes.isClosed) {
          await observer.close();
          return;
        }
        observer.add(_snapshot);
        final subscription = _changes.stream.listen(
          observer.add,
          onDone: observer.close,
        );
        observer.onCancel = subscription.cancel;
      }),
    );
  }

  @override
  Future<Result<AuthIdentity>> register({
    required String email,
    required String password,
  }) => _perform(FakeAuthOperation.register, () {
    final address = _address(email);
    if (!_isSynthetic(address) || password != testPassword) {
      return _failed(AuthFailureReason.invalidCredentials);
    }
    if (_accounts.containsKey(address)) {
      return _failed(AuthFailureReason.accountCollision);
    }
    return _authenticate(_createAccount(address, AuthProvider.emailPassword));
  });

  @override
  Future<Result<AuthIdentity>> signInWithPassword({
    required String email,
    required String password,
  }) => _perform(FakeAuthOperation.signInWithPassword, () {
    final account = _accounts[_address(email)];
    if (account == null ||
        account.provider != AuthProvider.emailPassword ||
        password != testPassword) {
      return _failed(AuthFailureReason.invalidCredentials);
    }
    return _authenticate(account);
  });

  @override
  Future<Result<AuthIdentity>> signInWithProvider(AuthProvider provider) =>
      _perform(FakeAuthOperation.signInWithProvider, () {
        if (provider != AuthProvider.google) {
          return _failed(AuthFailureReason.providerUnavailable);
        }
        const address = 'google@example.test';
        final account = _accounts[address];
        if (account != null && account.provider != provider) {
          return _failed(AuthFailureReason.accountCollision);
        }
        return _authenticate(
          account ?? _createAccount(address, provider, verified: true),
        );
      });

  @override
  Future<Result<void>> signOut() => _perform(FakeAuthOperation.signOut, () {
    _current = null;
    _lastAuthenticatedAt = null;
    _publish(const AuthSession.signedOut());
    return const Success<void>(null);
  });

  @override
  Future<Result<void>> requestEmailVerification() =>
      _perform(FakeAuthOperation.requestEmailVerification, () {
        if (_current == null) {
          return _failed(AuthFailureReason.recentLoginRequired);
        }
        return const Success<void>(null);
      });

  @override
  Future<Result<void>> requestPasswordReset(String email) =>
      _perform(FakeAuthOperation.requestPasswordReset, () {
        if (!_isSynthetic(_address(email))) {
          return _failed(AuthFailureReason.invalidCredentials);
        }
        return const Success<void>(null);
      });

  @override
  Future<Result<AuthIdentity?>> reloadIdentity() =>
      _perform(FakeAuthOperation.reloadIdentity, () {
        final account = _accounts[_current?.email];
        _current = account;
        _publish(
          account == null
              ? const AuthSession.signedOut()
              : AuthSession.authenticated(account),
        );
        return Success(account);
      });

  @override
  Future<Result<void>> reauthenticateWithPassword(String password) =>
      _perform(FakeAuthOperation.reauthenticateWithPassword, () {
        if (password != testPassword) {
          return _failed(AuthFailureReason.invalidCredentials);
        }
        return _reauthenticate(AuthProvider.emailPassword);
      });

  @override
  Future<Result<void>> reauthenticateWithProvider(AuthProvider provider) =>
      _perform(FakeAuthOperation.reauthenticateWithProvider, () {
        if (provider != AuthProvider.google) {
          return _failed(AuthFailureReason.providerUnavailable);
        }
        return _reauthenticate(provider);
      });

  /// Releases observers and discards demo data.
  Future<void> dispose() async {
    _accounts.clear();
    _failures.clear();
    _current = null;
    _lastAuthenticatedAt = null;
    _snapshot = const AuthSession.signedOut();
    await _changes.close();
  }

  AuthIdentity _createAccount(
    String email,
    AuthProvider provider, {
    bool verified = false,
  }) => _accounts[email] = AuthIdentity(
    uid: 'fake-${_nextId++}',
    email: email,
    provider: provider,
    emailVerified: verified,
  );

  Result<AuthIdentity> _authenticate(AuthIdentity account) {
    _current = account;
    _lastAuthenticatedAt = _clock.nowUtc();
    _publish(AuthSession.authenticated(account));
    return Success(account);
  }

  Result<void> _reauthenticate(AuthProvider provider) {
    if (_current?.provider != provider) {
      return _failed(AuthFailureReason.recentLoginRequired);
    }
    _lastAuthenticatedAt = _clock.nowUtc();
    return const Success<void>(null);
  }

  void _publish(AuthSession snapshot) {
    _snapshot = snapshot;
    _changes.add(snapshot);
  }

  Future<Result<T>> _perform<T>(
    FakeAuthOperation operation,
    Result<T> Function() run,
  ) async {
    _ensureOpen();
    final failure = _failures.remove(operation);
    return failure == null ? run() : _failed(failure);
  }

  void _ensureOpen() {
    if (_changes.isClosed) throw StateError('Fake auth repository is closed.');
  }

  static String _address(String email) => email.trim().toLowerCase();

  static final _syntheticAddress = RegExp(r'^[^\s@]+@[^\s@]+\.test$');

  static bool _isSynthetic(String email) => _syntheticAddress.hasMatch(email);

  static Failed<T> _failed<T>(AuthFailureReason reason) =>
      Failed(reason.toFailure());
}
