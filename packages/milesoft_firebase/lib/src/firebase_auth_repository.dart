import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';

import 'package:milesoft_firebase/src/auth_mapping.dart';
import 'package:milesoft_firebase/src/google_auth.dart';

/// Email/password authentication backed by a host-configured Firebase instance.
///
/// Firebase owns session persistence. Configure emulator binding and any web
/// persistence override before constructing the repository.
final class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(
    this._auth, {
    FirebaseGoogleSignIn? googleSignIn,
    Uri? verificationContinueUrl,
    Uri? passwordResetContinueUrl,
  }) : _googleSignIn = googleSignIn,
       capabilities = AuthCapabilities([
         AuthProvider.emailPassword,
         if (googleSignIn != null) AuthProvider.google,
       ]),
       _verificationSettings = _hostedAction(verificationContinueUrl),
       _passwordResetSettings = _hostedAction(passwordResetContinueUrl);

  final FirebaseAuth _auth;
  final FirebaseGoogleSignIn? _googleSignIn;
  final ActionCodeSettings? _verificationSettings;
  final ActionCodeSettings? _passwordResetSettings;
  int _identityRevision = 0;
  Completer<void>? _pendingCredentials;
  bool _signingOut = false;

  @override
  final AuthCapabilities capabilities;

  @override
  Stream<AuthSession> observeSession() => AuthSession.observe(() {
    var restoring = true;
    return _auth
        .userChanges()
        .asyncMap((user) {
          final refresh = restoring;
          restoring = false;
          return _sessionSnapshot(user, refresh: refresh);
        })
        .where((snapshot) => snapshot != null)
        .cast<AuthSession>()
        .transform(
          StreamTransformer.fromHandlers(
            handleError: (error, stack, sink) {
              final failure = _knownFailure(error);
              if (failure == null) {
                sink.addError(error, stack);
              } else {
                sink.add(AuthSession.recoverableError(failure));
              }
            },
          ),
        );
  });

  Future<AuthSession?> _sessionSnapshot(
    User? user, {
    required bool refresh,
  }) async {
    if (user == null) return const AuthSession.signedOut();
    if (_signingOut) return null;
    final revision = _identityRevision;
    final identity = await _restoredIdentity(user, refresh: refresh);
    if (revision != _identityRevision || _auth.currentUser?.uid != user.uid) {
      return null;
    }
    if (identity case Failed<AuthIdentity>(:final failure)
        when refresh &&
            AuthFailureReason.fromFailure(failure) ==
                AuthFailureReason.invalidCredentials) {
      return switch (await signOut()) {
        Success<void>() => const AuthSession.signedOut(),
        Failed<void>(:final failure) => AuthSession.recoverableError(failure),
      };
    }
    return switch (identity) {
      Success<AuthIdentity>(:final value) => AuthSession.authenticated(value),
      Failed<AuthIdentity>(:final failure) => AuthSession.recoverableError(
        failure,
      ),
    };
  }

  @override
  Future<Result<AuthIdentity>> register({
    required String email,
    required String password,
  }) => _authenticate(
    AuthProvider.emailPassword,
    () =>
        _auth.createUserWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<Result<AuthIdentity>> signInWithPassword({
    required String email,
    required String password,
  }) => _authenticate(
    AuthProvider.emailPassword,
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<Result<void>> signOut() async {
    if (_signingOut) return _failure(AuthFailureReason.operationInProgress);
    _signingOut = true;
    _identityRevision++;
    try {
      // A late credential operation can write the SDK session. Clear it after
      // that operation settles so a subsequent restart stays signed out.
      await _pendingCredentials?.future;
      return await _mapResult(_auth.signOut);
    } finally {
      _signingOut = false;
    }
  }

  Future<Result<AuthIdentity>> _authenticate(
    AuthProvider provider,
    Future<UserCredential?> Function() authenticate,
  ) => _runCredential(() async {
    return switch (await _mapResult(authenticate)) {
      Failed<UserCredential?>(:final failure) => Failed(failure),
      Success<UserCredential?>(value: null) => _failure(
        AuthFailureReason.providerUnavailable,
      ),
      Success<UserCredential?>(value: final credential?) => Success(
        mapFirebaseAuthUser(_requireUser(credential), provider: provider),
      ),
    };
  });

  Future<Result<T>> _runCredential<T>(
    Future<Result<T>> Function() operation,
  ) async {
    if (_signingOut || _pendingCredentials != null) {
      return _failure(AuthFailureReason.operationInProgress);
    }
    final pending = _pendingCredentials = Completer<void>();
    _identityRevision++;
    try {
      final result = await operation();
      return _signingOut ? _failure(AuthFailureReason.cancelled) : result;
    } finally {
      _pendingCredentials = null;
      pending.complete();
    }
  }

  static User _requireUser(UserCredential credential) =>
      credential.user ??
      (throw StateError('Firebase authentication completed without a user.'));

  static Future<Result<AuthIdentity>> _restoredIdentity(
    User user, {
    bool refresh = false,
  }) async {
    final token = await _mapResult(() => user.getIdTokenResult(refresh));
    if (token case Failed<IdTokenResult>(:final failure)) {
      return Failed(failure);
    }
    final provider =
        switch ((token as Success<IdTokenResult>).value.signInProvider) {
          'password' => AuthProvider.emailPassword,
          'google.com' => AuthProvider.google,
          _ => null,
        };
    return provider == null
        ? _failure(AuthFailureReason.providerUnavailable)
        : Success(mapFirebaseAuthUser(user, provider: provider));
  }

  static Future<Result<T>> _mapResult<T>(Future<T> Function() operation) async {
    try {
      return Success(await operation());
    } catch (error) {
      final failure = _knownFailure(error);
      if (failure == null) rethrow;
      return Failed(failure);
    }
  }

  static Failure? _knownFailure(Object error) => error is FirebaseAuthException
      ? mapFirebaseAuthFailure(error)
      : googleSignInFailure(error)?.toFailure();

  static Failed<T> _failure<T>(AuthFailureReason reason) =>
      Failed(reason.toFailure());

  @override
  Future<Result<AuthIdentity>> signInWithProvider(AuthProvider provider) async {
    final google = _googleSignIn;
    if (provider != AuthProvider.google || google == null) {
      return _failure(AuthFailureReason.providerUnavailable);
    }
    return _authenticate(provider, () => google.signIn(_auth));
  }

  @override
  Future<Result<void>> requestEmailVerification() async {
    if (_signingOut || _pendingCredentials != null) {
      return _failure(AuthFailureReason.operationInProgress);
    }
    final user = _auth.currentUser;
    if (user == null) {
      return _failure(AuthFailureReason.recentLoginRequired);
    }
    return _mapResult(() => user.sendEmailVerification(_verificationSettings));
  }

  @override
  Future<Result<void>> requestPasswordReset(
    String email,
  ) => _mapResult(() async {
    try {
      await _auth.sendPasswordResetEmail(
        email: email,
        actionCodeSettings: _passwordResetSettings,
      );
    } on FirebaseAuthException catch (error) {
      // Give the same public outcome for existing, unknown and disabled users.
      if (error.code != 'user-not-found' && error.code != 'user-disabled') {
        rethrow;
      }
    }
  });

  @override
  Future<Result<AuthIdentity?>> reloadIdentity() async {
    if (_signingOut || _pendingCredentials != null) {
      return _failure(AuthFailureReason.operationInProgress);
    }
    final original = _auth.currentUser;
    if (original == null) return const Success(null);
    final revision = _identityRevision;
    final reload = await _mapResult(original.reload);
    if (revision != _identityRevision) {
      return _failure(AuthFailureReason.cancelled);
    }
    if (reload case Failed<void>(:final failure)) return Failed(failure);

    final refreshed = _auth.currentUser;
    if (refreshed == null) return const Success(null);
    if (refreshed.uid != original.uid) {
      return _failure(AuthFailureReason.cancelled);
    }
    // Force-refresh verified claims for protected backend operations.
    final identity = await _restoredIdentity(
      refreshed,
      refresh: refreshed.emailVerified,
    );
    if (revision != _identityRevision ||
        _auth.currentUser?.uid != refreshed.uid) {
      return _failure(AuthFailureReason.cancelled);
    }
    return identity.map<AuthIdentity?>((value) => value);
  }

  static ActionCodeSettings? _hostedAction(Uri? url) {
    if (url == null) return null;
    if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty) {
      throw ArgumentError('Email action continuation requires an HTTPS URL.');
    }
    return ActionCodeSettings(url: url.toString());
  }

  @override
  Future<Result<void>> reauthenticateWithPassword(String password) =>
      _reauthenticate((user) async {
        final email = user.email;
        if (email == null || email.isEmpty) return null;
        return user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      });

  @override
  Future<Result<void>> reauthenticateWithProvider(AuthProvider provider) async {
    final google = _googleSignIn;
    if (provider != AuthProvider.google || google == null) {
      return _failure(AuthFailureReason.providerUnavailable);
    }
    return _reauthenticate(google.reauthenticate);
  }

  Future<Result<void>> _reauthenticate(
    Future<UserCredential?> Function(User) authenticate,
  ) => _runCredential(() async {
    final user = _auth.currentUser;
    if (user == null) return _failure(AuthFailureReason.recentLoginRequired);
    return switch (await _mapResult(() => authenticate(user))) {
      Failed<UserCredential?>(:final failure) => Failed(failure),
      Success<UserCredential?>(value: null) => _failure(
        AuthFailureReason.providerUnavailable,
      ),
      Success<UserCredential?>(value: final credential?)
          when credential.user?.uid == user.uid &&
              _auth.currentUser?.uid == user.uid =>
        const Success<void>(null),
      Success<UserCredential?>() => _failure(
        AuthFailureReason.invalidCredentials,
      ),
    };
  });
}
