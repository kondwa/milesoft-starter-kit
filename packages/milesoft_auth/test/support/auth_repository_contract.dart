import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:test/test.dart';

/// Adapter-neutral setup for the shared email and session contract.
abstract interface class AuthContractFixture {
  AuthRepository get repository;
  String get email;
  String get password;
  Future<void> verifyEmail();
  Future<void> dispose();
}

void authRepositoryContract(Future<AuthContractFixture> Function() create) {
  late AuthContractFixture fixture;
  AuthRepository repository() => fixture.repository;

  setUp(() async => fixture = await create());
  tearDown(() async => fixture.dispose());

  test(
    'starts with initialization and a current signed-out snapshot',
    () async {
      final phases = await repository()
          .observeSession()
          .take(2)
          .map((snapshot) => snapshot.phase)
          .toList();
      expect(phases, [
        AuthSessionPhase.initializing,
        AuthSessionPhase.signedOut,
      ]);
    },
  );

  test(
    'registers, refreshes verification, signs out and restores the same UID',
    () async {
      final initial = await repository().register(
        email: fixture.email,
        password: fixture.password,
      ) as Success<AuthIdentity>;
      expect(initial.value.emailVerified, isFalse);
      final restored = await repository().observeSession().skip(1).first;
      expect(restored.phase, AuthSessionPhase.verificationRequired);
      expect(restored.identity?.uid, initial.value.uid);
      expect(
        await repository().requestEmailVerification(),
        isA<Success<void>>(),
      );

      await fixture.verifyEmail();
      final verified =
          await repository().reloadIdentity() as Success<AuthIdentity?>;
      expect(verified.value?.emailVerified, isTrue);
      expect(
        (await repository().observeSession().skip(1).first).phase,
        AuthSessionPhase.signedIn,
      );
      expect(await repository().signOut(), isA<Success<void>>());
      expect(
        (await repository().reloadIdentity() as Success<AuthIdentity?>).value,
        isNull,
      );
      final again = await repository().signInWithPassword(
        email: fixture.email,
        password: fixture.password,
      ) as Success<AuthIdentity>;
      expect(again.value.uid, initial.value.uid);
      expect(
        await repository().reauthenticateWithPassword(fixture.password),
        isA<Success<void>>(),
      );
    },
  );

  test('password recovery gives equivalent public outcomes', () async {
    await repository().register(
      email: fixture.email,
      password: fixture.password,
    );
    final unknown = 'missing-${fixture.email}';
    expect(
      await repository().requestPasswordReset(fixture.email),
      isA<Success<void>>(),
    );
    expect(
      await repository().requestPasswordReset(unknown),
      isA<Success<void>>(),
    );
  });
}
