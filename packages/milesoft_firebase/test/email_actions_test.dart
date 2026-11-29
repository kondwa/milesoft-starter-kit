import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';

void main() {
  test(
    'passes only host-configured HTTPS continue URLs to hosted actions',
    () async {
      final sdk = _Sdk()..currentUser = _User();
      final repository = FirebaseAuthRepository(
        sdk,
        verificationContinueUrl: Uri.parse(
          'https://account.example.test/verified',
        ),
        passwordResetContinueUrl: Uri.parse(
          'https://account.example.test/recovered',
        ),
      );
      expect(await repository.requestEmailVerification(), isA<Success<void>>());
      expect(
        sdk.currentUser!.verification!.url,
        'https://account.example.test/verified',
      );
      expect(sdk.currentUser!.verification!.handleCodeInApp, isFalse);
      expect(
        await repository.requestPasswordReset('synthetic@example.test'),
        isA<Success<void>>(),
      );
      expect(sdk.resetSettings!.url, 'https://account.example.test/recovered');
      expect(sdk.resetSettings!.handleCodeInApp, isFalse);
      for (final value in [
        'http://example.test',
        '//example.test/path',
        'https://user:pass@example.test',
      ]) {
        expect(
          () => FirebaseAuthRepository(
            sdk,
            verificationContinueUrl: Uri.parse(value),
          ),
          throwsArgumentError,
        );
      }
      await FirebaseAuthRepository(sdk)
          .requestPasswordReset('synthetic@example.test');
      expect(sdk.resetSettings, isNull);
    },
  );

  test(
    'reset hides unknown and disabled accounts and preserves offline failures',
    () async {
      final sdk = _Sdk();
      final repository = FirebaseAuthRepository(sdk);
      expect(
        await repository.requestPasswordReset('known@example.test'),
        isA<Success<void>>(),
      );
      for (final code in ['user-not-found', 'user-disabled']) {
        sdk.resetError = FirebaseAuthException(
          code: code,
          message: 'Private text',
        );
        expect(
          await repository.requestPasswordReset('unknown@example.test'),
          isA<Success<void>>(),
        );
      }
      sdk.resetError = FirebaseAuthException(code: 'network-request-failed');
      expect(
        _reason(await repository.requestPasswordReset('known@example.test')),
        AuthFailureReason.network,
      );
    },
  );

  test(
    'signed-out verification is rejected and resend obeys the host cooldown',
    () async {
      final sdk = _Sdk();
      final repository = FirebaseAuthRepository(sdk);
      expect(
        _reason(await repository.requestEmailVerification()),
        AuthFailureReason.recentLoginRequired,
      );
      final user = sdk.currentUser = _User();
      final clock = _Clock();
      final auth = AuthUseCases(
        repository,
        clock: clock,
        verificationCooldown: const Duration(seconds: 30),
      );
      expect(await auth.requestEmailVerification(), isA<Success<void>>());
      expect(
        _reason(await auth.requestEmailVerification()),
        AuthFailureReason.rateLimited,
      );
      expect(user.verificationCalls, 1);
      clock.now = clock.now.add(const Duration(seconds: 30));
      expect(await auth.requestEmailVerification(), isA<Success<void>>());
      expect(user.verificationCalls, 2);
    },
  );

  test(
    'reload reads the SDK identity and refreshes claims after verification',
    () async {
      final sdk = _Sdk()..currentUser = _User();
      final original = sdk.currentUser!;
      final verified = _User()..emailVerified = true;
      original.onReload = () async {
        sdk.currentUser = verified;
      };
      final repository = FirebaseAuthRepository(sdk);
      final result =
          await repository.reloadIdentity() as Success<AuthIdentity?>;
      expect(result.value?.emailVerified, isTrue);
      expect(verified.refreshCalls, 1);
      expect(await repository.reloadIdentity(), isA<Success<AuthIdentity?>>());
      expect(verified.refreshCalls, 2);
      sdk.currentUser = null;
      expect(
        (await repository.reloadIdentity() as Success<AuthIdentity?>).value,
        isNull,
      );
    },
  );

  test(
    'reload cannot expose an identity from a session that signed out',
    () async {
      final pending = Completer<void>();
      final sdk = _Sdk()
        ..currentUser = (_User()..onReload = () => pending.future);
      final repository = FirebaseAuthRepository(sdk);
      final result = repository.reloadIdentity();
      expect(await repository.signOut(), isA<Success<void>>());
      pending.complete();
      expect(_reason(await result), AuthFailureReason.cancelled);
    },
  );
}

AuthFailureReason? _reason<T>(Result<T> result) =>
    AuthFailureReason.fromFailure((result as Failed<T>).failure);

final class _Clock implements Clock {
  DateTime now = DateTime.utc(2026);

  @override
  DateTime nowUtc() => now;
}

final class _Sdk implements FirebaseAuth {
  @override
  _User? currentUser;
  ActionCodeSettings? resetSettings;
  FirebaseAuthException? resetError;

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    resetSettings = actionCodeSettings;
    if (resetError case final error?) throw error;
  }

  @override
  Future<void> signOut() async => currentUser = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _User implements User {
  @override
  String get uid => 'test-user';

  @override
  String get email => 'synthetic@example.test';

  @override
  bool emailVerified = false;
  ActionCodeSettings? verification;
  int verificationCalls = 0;
  int refreshCalls = 0;
  Future<void> Function()? onReload;

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    verification = actionCodeSettings;
    verificationCalls++;
  }

  @override
  Future<void> reload() async => onReload?.call();

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async {
    expect(forceRefresh, isTrue);
    refreshCalls++;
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
