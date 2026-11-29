import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';

const _email = 'person@example.test';
const _password = 'synthetic-password';

void main() {
  test('session restoration rejects a revoked refresh token', () async {
    final user = _User()..rejectForcedRefresh = true;
    final sdk = _Sdk()..currentUser = user;
    final session = await FirebaseAuthRepository(sdk)
        .observeSession()
        .skip(1)
        .first;
    expect(session.phase, AuthSessionPhase.signedOut);
    expect(sdk.calls, ['signOut']);
  });

  test(
    'password reauthentication uses the current account credential',
    () async {
      final user = _User();
      final sdk = _Sdk()..currentUser = user;
      final repository = FirebaseAuthRepository(sdk);
      expect(
        await repository.reauthenticateWithPassword(_password),
        isA<Success<void>>(),
      );
      expect(user.reauthenticated, isTrue);
      sdk.currentUser = null;
      expect(
        _reason(await repository.reauthenticateWithPassword(_password)),
        AuthFailureReason.recentLoginRequired,
      );
    },
  );

  test(
    'registration and sign-in use the injected SDK and observe current state',
    () async {
      final sdk = _Sdk();
      final repository = FirebaseAuthRepository(sdk);
      expect(repository.capabilities.providers, {AuthProvider.emailPassword});
      expect(
        (await repository.observeSession().take(2).toList()).last.phase,
        AuthSessionPhase.signedOut,
      );
      final registered = await repository.register(
        email: _email,
        password: _password,
      ) as Success<AuthIdentity>;
      expect(registered.value.uid, 'fixture-user');
      final restored = await FirebaseAuthRepository(sdk)
          .observeSession()
          .skip(1)
          .first;
      expect(restored.phase, AuthSessionPhase.verificationRequired);
      expect(restored.identity, registered.value);
      expect(await repository.signOut(), isA<Success<void>>());
      expect(
        (await repository.observeSession().skip(1).first).phase,
        AuthSessionPhase.signedOut,
      );
      final signedIn = await repository.signInWithPassword(
        email: _email,
        password: _password,
      ) as Success<AuthIdentity>;
      expect(signedIn.value, registered.value);
      expect(sdk.calls, ['register', 'signOut', 'signIn']);
    },
  );

  test(
    'maps duplicates, disabled accounts, wrong passwords and network errors',
    () async {
      final sdk = _Sdk();
      final repository = FirebaseAuthRepository(sdk);
      for (final (code, reason) in [
        ('email-already-in-use', AuthFailureReason.accountCollision),
        ('user-disabled', AuthFailureReason.invalidCredentials),
        ('wrong-password', AuthFailureReason.invalidCredentials),
        ('network-request-failed', AuthFailureReason.network),
      ]) {
        sdk.error = FirebaseAuthException(
          code: code,
          message: 'private detail',
        );
        final result = code == 'email-already-in-use'
            ? await repository.register(email: _email, password: _password)
            : await repository.signInWithPassword(
                email: _email,
                password: _password,
              );
        expect(_reason(result), reason);
      }
      final unknown = FirebaseAuthException(code: 'future-error');
      sdk.error = unknown;
      await expectLater(repository.signOut(), throwsA(same(unknown)));
      sdk.error = null;
      expect(await repository.signOut(), isA<Success<void>>());
    },
  );

  test(
    'sign-out supersedes pending credentials and clears the SDK session',
    () async {
      final sdk = _Sdk();
      final pending = Completer<UserCredential>();
      sdk.pending = pending;
      final repository = FirebaseAuthRepository(sdk);
      final signIn = repository.signInWithPassword(
        email: _email,
        password: _password,
      );
      final signOut = repository.signOut();
      expect(sdk.calls, ['signIn']);
      expect(
        _reason(await repository.register(email: _email, password: _password)),
        AuthFailureReason.operationInProgress,
      );
      sdk.currentUser = _User();
      pending.complete(_Credential(sdk.currentUser!));
      expect(_reason(await signIn), AuthFailureReason.cancelled);
      expect(await signOut, isA<Success<void>>());
      expect(sdk.currentUser, isNull);
      expect(sdk.calls, ['signIn', 'signOut']);
    },
  );

  test(
    'known observer failure is a snapshot and unknown errors propagate',
    () async {
      final sdk = _Sdk();
      final repository = FirebaseAuthRepository(sdk);
      sdk.observerError = FirebaseAuthException(code: 'network-request-failed');
      final events = await repository.observeSession().toList();
      expect(events.map((event) => event.phase), [
        AuthSessionPhase.initializing,
        AuthSessionPhase.recoverableError,
      ]);
      expect(
        AuthFailureReason.fromFailure(events.last.failure!),
        AuthFailureReason.network,
      );
      final unknown = FirebaseAuthException(code: 'future-observer-error');
      sdk.observerError = unknown;
      await expectLater(
        repository.observeSession(),
        emitsInOrder([
          isA<AuthSession>(),
          emitsError(same(unknown)),
          emitsDone,
        ]),
      );
    },
  );
}

AuthFailureReason? _reason<T>(Result<T> result) =>
    AuthFailureReason.fromFailure((result as Failed<T>).failure);

final class _Sdk implements FirebaseAuth {
  @override
  User? currentUser;
  FirebaseAuthException? error;
  FirebaseAuthException? observerError;
  Completer<UserCredential>? pending;
  final calls = <String>[];

  @override
  Stream<User?> userChanges() => observerError == null
      ? Stream.value(currentUser)
      : Stream.error(observerError!);

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) => _authenticate('register', email, password);

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _authenticate('signIn', email, password);

  Future<UserCredential> _authenticate(
    String operation,
    String email,
    String password,
  ) async {
    expect(email, _email);
    expect(password, _password);
    calls.add(operation);
    if (error case final failure?) throw failure;
    if (pending case final waiting?) return waiting.future;
    return _Credential(currentUser = _User());
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    if (error case final failure?) throw failure;
    currentUser = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Credential implements UserCredential {
  _Credential(this.user);

  @override
  final User user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _User implements User {
  bool reauthenticated = false;
  bool rejectForcedRefresh = false;

  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    expect(credential.providerId, 'password');
    reauthenticated = true;
    return _Credential(this);
  }

  @override
  String get uid => 'fixture-user';

  @override
  String get email => _email;

  @override
  bool get emailVerified => false;

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    if (forceRefresh && rejectForcedRefresh) {
      throw FirebaseAuthException(code: 'user-token-expired');
    }
    return _PasswordToken();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _PasswordToken implements IdTokenResult {
  @override
  String get signInProvider => 'password';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
