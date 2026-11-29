import 'dart:async';

import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/milesoft_auth_presentation.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:test/test.dart';

void main() {
  late _Repository repository;
  late AuthSessionCubit session;
  late AuthFormCubit form;

  setUp(() {
    repository = _Repository();
    session = AuthSessionCubit(
      AuthUseCases(
        repository,
        clock: const SystemClock(),
        verificationCooldown: const Duration(seconds: 1),
      ),
    );
    form = AuthFormCubit(session);
  });

  tearDown(() async {
    if (!form.isClosed) await form.close();
    if (!session.isClosed) await session.close();
    await repository.dispose();
  });

  test(
    'restores sessions and advances scope only when the user changes',
    () async {
      expect(session.state.snapshot.phase, AuthSessionPhase.initializing);
      await _publish(repository, _signedIn('a'));
      final generation = session.state.generation;
      expect(session.state.snapshot.identity?.uid, 'a');
      await _publish(
        repository,
        AuthSession.authenticated(_identity('a', verified: false)),
      );
      expect(
        session.state.snapshot.phase,
        AuthSessionPhase.verificationRequired,
      );
      expect(session.state.generation, generation);
      await _publish(repository, _signedIn('b'));
      expect(session.state.snapshot.identity?.uid, 'b');
      expect(session.state.generation, greaterThan(generation));
    },
  );

  test('sign-out clears form state and discards late sign-in results and emissions', () async {
    await _publish(repository, _signedIn('a'));
    final credential = Completer<Result<AuthIdentity>>();
    final submitting = form.authenticate(() => credential.future);
    final signingOut = session.signOut();
    expect(session.state.snapshot.phase, AuthSessionPhase.signedOut);
    await Future<void>.delayed(Duration.zero);
    expect(form.state.phase, AuthFormPhase.idle);
    await _publish(repository, _signedIn('a'));
    repository.signOutResult.complete(const Success<void>(null));
    await signingOut;
    credential.complete(Success(_identity('a')));
    await submitting;
    await _publish(repository, _signedIn('a'));
    expect(session.state.snapshot.phase, AuthSessionPhase.signedOut);
    await Future<void>.delayed(Duration.zero);
    expect(form.state.phase, AuthFormPhase.idle);
    await form.authenticate(() async => Success(_identity('b')));
    expect(session.state.snapshot.identity?.uid, 'b');
  });

  test(
    'sign-out failure remains restricted and duplicate taps call once',
    () async {
      await _publish(repository, _signedIn('a'));
      final first = session.signOut();
      await session.signOut();
      expect(repository.signOutCalls, 1);
      repository.signOutResult.complete(
        Failed(AuthFailureReason.network.toFailure()),
      );
      await first;
      expect(session.state.snapshot.phase, AuthSessionPhase.recoverableError);
      await _publish(repository, _signedIn('a'));
      expect(session.state.snapshot.phase, AuthSessionPhase.recoverableError);
      repository.signOutResult = Completer<Result<void>>()
        ..complete(const Success<void>(null));
      await session.signOut();
      expect(session.state.snapshot.phase, AuthSessionPhase.signedOut);
    },
  );

  test(
    'form drops old results after user switch and suppresses duplicate taps',
    () async {
      await _publish(repository, _signedIn('a'));
      final pending = Completer<Result<void>>();
      final first = form.submit(() => pending.future);
      expect(form.state.phase, AuthFormPhase.submitting);
      await form.submit(() async => throw StateError('duplicate dispatched'));
      await _publish(repository, _signedIn('b'));
      expect(form.state.phase, AuthFormPhase.idle);
      pending.complete(Failed(AuthFailureReason.network.toFailure()));
      await first;
      expect(form.state.phase, AuthFormPhase.idle);
      await form.submit(
        () async => Failed(AuthFailureReason.cancelled.toFailure()),
      );
      expect(form.state.phase, AuthFormPhase.idle);
      await form.submit(
        () async => Failed(AuthFailureReason.network.toFailure()),
      );
      expect(form.state.phase, AuthFormPhase.failed);
      await form.submit(() async => const Success<void>(null));
      expect(form.state.phase, AuthFormPhase.succeeded);
    },
  );

  test(
    'close detaches the session observer and drops pending form completion',
    () async {
      await _publish(repository, const AuthSession.signedOut());
      final pending = Completer<Result<void>>();
      final work = form.submit(() => pending.future);
      await form.close();
      await session.close();
      pending.complete(const Success<void>(null));
      await work;
      expect(repository.sessions.hasListener, isFalse);
    },
  );

  test('protected route policy admits only verified sessions and safe return paths', () {
    final policy = AuthRoutePolicy({'/profile'});
    expect(
      policy.decision(const AuthSession.initializing()),
      AuthRouteDecision.wait,
    );
    expect(
      policy.decision(const AuthSession.signedOut()),
      AuthRouteDecision.signIn,
    );
    expect(
      policy.decision(
        AuthSession.authenticated(_identity('a', verified: false)),
      ),
      AuthRouteDecision.verifyEmail,
    );
    expect(
      policy.decision(
        AuthSession.recoverableError(AuthFailureReason.network.toFailure()),
      ),
      AuthRouteDecision.recoverSession,
    );
    expect(policy.decision(_signedIn('a')), AuthRouteDecision.allow);
    expect(policy.safeReturn('/profile'), '/profile');
    for (final invalid in [
      'https://site.test/profile',
      '//site.test/profile',
      '/profile?next=//site.test',
      '/profile#section',
      '/other',
      '/%70rofile',
      '/\\profile',
    ]) {
      expect(policy.safeReturn(invalid), isNull, reason: invalid);
    }
    expect(
      AuthRoutePolicy({'//site.test/profile'})
          .safeReturn('//site.test/profile'),
      isNull,
    );
  });
}

AuthIdentity _identity(String uid, {bool verified = true}) => AuthIdentity(
  uid: uid,
  provider: AuthProvider.emailPassword,
  email: 'user@example.test',
  emailVerified: verified,
);

AuthSession _signedIn(String uid) => AuthSession.authenticated(_identity(uid));

Future<void> _publish(_Repository repository, AuthSession snapshot) async {
  // Let the initial session emission be delivered before publishing updates.
  await Future<void>.delayed(Duration.zero);
  repository.sessions.add(snapshot);
  await Future<void>.delayed(Duration.zero);
}

final class _Repository implements AuthRepository {
  // Publishing and teardown must use the same stream observed by the Cubit.
  final sessions = StreamController<AuthSession>.broadcast();
  Future<void> dispose() async => sessions.close();
  var signOutResult = Completer<Result<void>>();
  var signOutCalls = 0;

  @override
  Stream<AuthSession> observeSession() =>
      AuthSession.observe(() => sessions.stream);

  @override
  Future<Result<void>> signOut() {
    signOutCalls++;
    return signOutResult.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
