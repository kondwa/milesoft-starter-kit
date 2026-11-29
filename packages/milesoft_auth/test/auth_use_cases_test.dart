import 'dart:async';

import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:test/test.dart';

void main() {
  late _Repository repository;
  late _Clock clock;
  late AuthUseCases auth;

  setUp(() {
    repository = _Repository();
    clock = _Clock();
    auth = AuthUseCases(
      repository,
      clock: clock,
      verificationCooldown: const Duration(seconds: 30),
    );
  });

  test(
    'validates email and empty passwords before calling the repository',
    () async {
      final registration = await auth.register(
        email: 'bad address',
        password: '',
      );
      expect(
        (registration as Failed<AuthIdentity>).failure.fieldIssues.map(
          (issue) => issue.fieldKey,
        ),
        ['email', 'password'],
      );
      expect(
        await auth.signInWithPassword(email: '@host', password: 'value'),
        isA<Failed<AuthIdentity>>(),
      );
      expect(await auth.requestPasswordReset('a@b@c'), isA<Failed<void>>());
      expect(await auth.reauthenticateWithPassword(''), isA<Failed<void>>());
      expect(repository.calls, isEmpty);
    },
  );

  test('forwards valid credentials without changing the password', () async {
    expect(
      await auth.register(
        email: '  Person@example.test ',
        password: ' secret ',
      ),
      isA<Success<AuthIdentity>>(),
    );
    expect(
      await auth.signInWithPassword(
        email: ' Person@example.test ',
        password: ' secret ',
      ),
      isA<Success<AuthIdentity>>(),
    );
    expect(
      await auth.reauthenticateWithPassword(' secret '),
      isA<Success<void>>(),
    );
    expect(repository.calls, [
      'register:Person@example.test: secret ',
      'password:Person@example.test: secret ',
      'reauthenticate: secret ',
    ]);
  });

  test('exposes session snapshots, identity refresh and sign-out', () async {
    expect(await auth.observeSession().map((event) => event.phase).toList(), [
      AuthSessionPhase.initializing,
      AuthSessionPhase.signedOut,
    ]);
    expect(
      (await auth.reloadIdentity() as Success<AuthIdentity?>).value,
      repository.identity,
    );
    expect(await auth.signOut(), isA<Success<void>>());
    expect(repository.calls, ['reload', 'signOut']);
  });

  test(
    'checks provider availability and preserves the cancellation outcome',
    () async {
      expect(
        _reason(await auth.signInWithProvider(AuthProvider.apple)),
        AuthFailureReason.providerUnavailable,
      );
      expect(
        _reason(
          await auth.reauthenticateWithProvider(AuthProvider.emailPassword),
        ),
        AuthFailureReason.providerUnavailable,
      );
      expect(repository.calls, isEmpty);
      expect(
        _reason(await auth.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.cancelled,
      );
      expect(
        await auth.reauthenticateWithProvider(AuthProvider.google),
        isA<Success<void>>(),
      );
      expect(repository.calls, [
        'provider:google',
        'reauthenticateProvider:google',
      ]);
    },
  );

  test(
    'reset outcomes conceal credential misses and propagate network failures',
    () async {
      expect(
        await auth.requestPasswordReset(' known@example.test '),
        isA<Success<void>>(),
      );
      repository.resetResult = Failed(
        AuthFailureReason.invalidCredentials.toFailure(),
      );
      expect(
        await auth.requestPasswordReset('unknown@example.test'),
        isA<Success<void>>(),
      );
      final offline = Failed<void>(AuthFailureReason.network.toFailure());
      repository.resetResult = offline;
      expect(
        await auth.requestPasswordReset('known@example.test'),
        same(offline),
      );
      expect(repository.calls, [
        'reset:known@example.test',
        'reset:unknown@example.test',
        'reset:known@example.test',
      ]);
    },
  );

  test('rejects overlapping credential changes but allows sign-out', () async {
    final pending = Completer<Result<AuthIdentity>>();
    repository.registration = pending.future;
    final first = auth.register(email: 'u@example.test', password: 'secret');
    expect(
      _reason(await auth.register(email: 'u@example.test', password: 'other')),
      AuthFailureReason.operationInProgress,
    );
    expect(
      _reason(await auth.signInWithProvider(AuthProvider.google)),
      AuthFailureReason.operationInProgress,
    );
    expect(await auth.signOut(), isA<Success<void>>());
    pending.complete(Failed(AuthFailureReason.cancelled.toFailure()));
    expect(_reason(await first), AuthFailureReason.cancelled);
    expect(
      await auth.signInWithPassword(
        email: 'u@example.test',
        password: 'secret',
      ),
      isA<Success<AuthIdentity>>(),
    );
    expect(repository.calls, [
      'register:u@example.test:secret',
      'signOut',
      'password:u@example.test:secret',
    ]);
  });

  test('unexpected errors propagate and release the operation guard', () async {
    final pending = Completer<Result<AuthIdentity>>();
    repository.registration = pending.future;
    final error = StateError('unexpected');
    final first = auth.register(email: 'u@example.test', password: 'secret');
    final check = expectLater(first, throwsA(same(error)));
    pending.completeError(error);
    await check;
    repository.registration = null;
    expect(
      await auth.register(email: 'u@example.test', password: 'secret'),
      isA<Success<AuthIdentity>>(),
    );
  });

  test(
    'verification resend has a deterministic cooldown and single flight',
    () async {
      final pending = Completer<Result<void>>();
      repository.verification = pending.future;
      final first = auth.requestEmailVerification();
      clock.advance(const Duration(seconds: 30));
      expect(
        _reason(await auth.requestEmailVerification()),
        AuthFailureReason.operationInProgress,
      );
      pending.complete(Failed(AuthFailureReason.network.toFailure()));
      expect(_reason(await first), AuthFailureReason.network);
      repository.verification = null;
      expect(await auth.requestEmailVerification(), isA<Success<void>>());
      clock.advance(const Duration(seconds: 29));
      expect(
        _reason(await auth.requestEmailVerification()),
        AuthFailureReason.rateLimited,
      );
      clock.advance(const Duration(seconds: 1));
      expect(await auth.requestEmailVerification(), isA<Success<void>>());
      expect(repository.calls, ['verify', 'verify', 'verify']);
    },
  );

  test('reset suppresses overlapping submissions until completion', () async {
    final pending = Completer<Result<void>>();
    repository.reset = pending.future;
    final first = auth.requestPasswordReset('first@example.test');
    expect(
      _reason(await auth.requestPasswordReset('second@example.test')),
      AuthFailureReason.operationInProgress,
    );
    pending.complete(const Success<void>(null));
    expect(await first, isA<Success<void>>());
    repository.reset = null;
    expect(
      await auth.requestPasswordReset('second@example.test'),
      isA<Success<void>>(),
    );
    expect(repository.calls, [
      'reset:first@example.test',
      'reset:second@example.test',
    ]);
  });
}

AuthFailureReason? _reason<T>(Result<T> result) =>
    AuthFailureReason.fromFailure((result as Failed<T>).failure);

final class _Clock implements Clock {
  DateTime _now = DateTime.utc(2026);

  void advance(Duration duration) => _now = _now.add(duration);

  @override
  DateTime nowUtc() => _now;
}

final class _Repository implements AuthRepository {
  final identity = AuthIdentity(
    uid: 'user',
    provider: AuthProvider.emailPassword,
  );
  final calls = <String>[];
  Future<Result<AuthIdentity>>? registration;
  Future<Result<void>>? verification;
  Future<Result<void>>? reset;
  Result<void> resetResult = const Success(null);

  @override
  final capabilities = AuthCapabilities([
    AuthProvider.emailPassword,
    AuthProvider.google,
  ]);

  @override
  Stream<AuthSession> observeSession() =>
      AuthSession.observe(() => Stream.value(const AuthSession.signedOut()));

  @override
  Future<Result<AuthIdentity>> register({
    required String email,
    required String password,
  }) async {
    calls.add('register:$email:$password');
    return registration ?? Success(identity);
  }

  @override
  Future<Result<AuthIdentity>> signInWithPassword({
    required String email,
    required String password,
  }) async {
    calls.add('password:$email:$password');
    return Success(identity);
  }

  @override
  Future<Result<AuthIdentity>> signInWithProvider(AuthProvider provider) async {
    calls.add('provider:${provider.name}');
    return Failed(AuthFailureReason.cancelled.toFailure());
  }

  @override
  Future<Result<void>> signOut() async {
    calls.add('signOut');
    return const Success(null);
  }

  @override
  Future<Result<void>> requestEmailVerification() async {
    calls.add('verify');
    return verification ?? const Success(null);
  }

  @override
  Future<Result<void>> requestPasswordReset(String email) async {
    calls.add('reset:$email');
    return reset ?? resetResult;
  }

  @override
  Future<Result<AuthIdentity?>> reloadIdentity() async {
    calls.add('reload');
    return Success(identity);
  }

  @override
  Future<Result<void>> reauthenticateWithPassword(String password) async {
    calls.add('reauthenticate:$password');
    return const Success(null);
  }

  @override
  Future<Result<void>> reauthenticateWithProvider(AuthProvider provider) async {
    calls.add('reauthenticateProvider:${provider.name}');
    return const Success(null);
  }
}
