import 'dart:async';

import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:test/test.dart';

void main() {
  AuthIdentity identity({bool verified = false}) => AuthIdentity(
    uid: 'account-1',
    email: 'user@example.test',
    provider: AuthProvider.emailPassword,
    emailVerified: verified,
  );

  test('identity equality includes verification state', () {
    expect(identity(), identity());
    expect(identity().hashCode, identity().hashCode);
    expect(identity(), isNot(identity(verified: true)));
  });

  test('identity requires a UID and a verified identity requires an email', () {
    expect(
      () => AuthIdentity(uid: ' ', provider: AuthProvider.google),
      throwsArgumentError,
    );
    expect(
      () => AuthIdentity(
        uid: 'account-1',
        provider: AuthProvider.google,
        emailVerified: true,
      ),
      throwsArgumentError,
    );
  });

  test('provider capabilities snapshot their supported methods', () {
    final providers = {AuthProvider.emailPassword};
    final capabilities = AuthCapabilities(providers);
    providers.add(AuthProvider.google);
    expect(capabilities.supports(AuthProvider.emailPassword), isTrue);
    expect(capabilities.supports(AuthProvider.google), isFalse);
    expect(
      () => capabilities.providers.add(AuthProvider.apple),
      throwsUnsupportedError,
    );
  });

  test('session constructors enforce identity and failure invariants', () {
    expect(
      const AuthSession.initializing().phase,
      AuthSessionPhase.initializing,
    );
    expect(const AuthSession.signedOut().identity, isNull);
    expect(
      AuthSession.authenticated(identity()).phase,
      AuthSessionPhase.verificationRequired,
    );
    final signedIn = AuthSession.authenticated(identity(verified: true));
    expect(signedIn.phase, AuthSessionPhase.signedIn);
    expect(signedIn.identity, identity(verified: true));
    final failure = AuthFailureReason.network.toFailure();
    final failed = AuthSession.recoverableError(failure);
    expect(failed.phase, AuthSessionPhase.recoverableError);
    expect(failed.identity, isNull);
    expect(failed.failure, same(failure));
  });

  test(
    'observation emits initialization before current state and stops on cancel',
    () async {
      final cancelled = Completer<void>();
      final source = StreamController<AuthSession>(
        onListen: () {},
        onCancel: () => cancelled.complete(),
      );
      final events = StreamIterator(AuthSession.observe(() => source.stream));
      expect(await events.moveNext(), isTrue);
      expect(events.current.phase, AuthSessionPhase.initializing);
      source.add(const AuthSession.signedOut());
      source.add(AuthSession.authenticated(identity()));
      expect(await events.moveNext(), isTrue);
      expect(events.current.phase, AuthSessionPhase.signedOut);
      expect(await events.moveNext(), isTrue);
      expect(events.current.phase, AuthSessionPhase.verificationRequired);
      await events.cancel();
      await cancelled.future;
      await source.close();
    },
  );

  test('safe reason codes map to core failure categories', () {
    final expected = {
      AuthFailureReason.cancelled: FailureCode.transient,
      AuthFailureReason.invalidCredentials: FailureCode.authorization,
      AuthFailureReason.network: FailureCode.transient,
      AuthFailureReason.rateLimited: FailureCode.transient,
      AuthFailureReason.recentLoginRequired: FailureCode.authorization,
      AuthFailureReason.providerUnavailable: FailureCode.transient,
      AuthFailureReason.accountCollision: FailureCode.authorization,
      AuthFailureReason.operationInProgress: FailureCode.transient,
    };
    expect(expected.keys, unorderedEquals(AuthFailureReason.values));
    for (final entry in expected.entries) {
      final failure = entry.key.toFailure();
      expect(failure.code, entry.value);
      expect(AuthFailureReason.fromFailure(failure), entry.key);
    }
    expect(
      AuthFailureReason.fromFailure(Failure(FailureCode.transient)),
      isNull,
    );
  });
}
