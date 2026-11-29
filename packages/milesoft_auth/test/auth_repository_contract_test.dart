import 'dart:async';

import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/testing.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:test/test.dart';

import 'support/auth_repository_contract.dart';

void main() {
  group('shared repository contract', () {
    authRepositoryContract(() async => _Fixture());
  });

  group('fake controls', () {
    late _Clock clock;
    late FakeAuthRepository repository;

    setUp(() {
      clock = _Clock();
      repository = FakeAuthRepository(clock: clock);
    });
    tearDown(() => repository.dispose());

    test('injected cancellation and failure are consumed once without changing state', () async {
      final google = await repository.signInWithProvider(
        AuthProvider.google,
      ) as Success<AuthIdentity>;
      repository.failNext(
        FakeAuthOperation.signInWithProvider,
        AuthFailureReason.cancelled,
      );
      expect(
        _reason(await repository.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.cancelled,
      );
      repository.failNext(FakeAuthOperation.signOut, AuthFailureReason.network);
      expect(_reason(await repository.signOut()), AuthFailureReason.network);
      expect(
        (await repository.reloadIdentity() as Success<AuthIdentity?>).value,
        google.value,
      );
      expect(await repository.signOut(), isA<Success<void>>());
    });

    test(
      'synthetic credentials, IDs and clock readings are deterministic',
      () async {
        expect(
          _reason(
            await repository.register(
              email: 'user@real.example',
              password: FakeAuthRepository.testPassword,
            ),
          ),
          AuthFailureReason.invalidCredentials,
        );
        expect(
          _reason(
            await repository.register(
              email: _Fixture.address,
              password: 'other',
            ),
          ),
          AuthFailureReason.invalidCredentials,
        );
        final registered = await repository.register(
          email: _Fixture.address,
          password: FakeAuthRepository.testPassword,
        ) as Success<AuthIdentity>;
        expect(registered.value.uid, 'fake-1');
        expect(repository.lastAuthenticatedAt, clock.nowUtc());
        clock.advance();
        expect(
          await repository.reauthenticateWithPassword(
            FakeAuthRepository.testPassword,
          ),
          isA<Success<void>>(),
        );
        expect(repository.lastAuthenticatedAt, clock.nowUtc());
        expect(
          _reason(
            await repository.register(
              email: _Fixture.address,
              password: FakeAuthRepository.testPassword,
            ),
          ),
          AuthFailureReason.accountCollision,
        );
      },
    );

    test(
      'independent observers are ordered and disposal closes active streams',
      () async {
        final first = StreamIterator(repository.observeSession());
        final second = StreamIterator(repository.observeSession());
        for (final observer in [first, second]) {
          expect(await observer.moveNext(), isTrue);
          expect(observer.current.phase, AuthSessionPhase.initializing);
          expect(await observer.moveNext(), isTrue);
          expect(observer.current.phase, AuthSessionPhase.signedOut);
        }
        await first.cancel();
        final remaining = second.moveNext();
        await repository.signInWithProvider(AuthProvider.google);
        expect(await remaining, isTrue);
        expect(second.current.phase, AuthSessionPhase.signedIn);
        final done = second.moveNext();
        await repository.dispose();
        expect(await done, isFalse);
      },
    );

    test(
      'simulation can publish a recoverable error and then refresh',
      () async {
        final updates = StreamIterator(repository.observeSession());
        await updates.moveNext();
        await updates.moveNext();
        final failed = updates.moveNext();
        repository.simulateSessionError(AuthFailureReason.network);
        expect(await failed, isTrue);
        expect(updates.current.phase, AuthSessionPhase.recoverableError);
        final refreshed = updates.moveNext();
        await repository.reloadIdentity();
        expect(await refreshed, isTrue);
        expect(updates.current.phase, AuthSessionPhase.signedOut);
        await updates.cancel();
      },
    );
  });
}

AuthFailureReason? _reason<T>(Result<T> result) =>
    AuthFailureReason.fromFailure((result as Failed<T>).failure);

final class _Fixture implements AuthContractFixture {
  static const address = 'account@example.test';

  @override
  final FakeAuthRepository repository = FakeAuthRepository(clock: _Clock());

  @override
  String get email => address;

  @override
  String get password => FakeAuthRepository.testPassword;

  @override
  Future<void> verifyEmail() async => repository.completeVerification(email);

  @override
  Future<void> dispose() => repository.dispose();
}

final class _Clock implements Clock {
  DateTime _now = DateTime.utc(2026);
  void advance() => _now = _now.add(const Duration(minutes: 1));

  @override
  DateTime nowUtc() => _now;
}
