import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';

const _project = 'demo-milesoft-app-kit';

void main() {
  test(
    'explicit Android and loopback hosts bind without automatic mapping',
    () async {
      for (final (platform, host) in [
        (FirebaseAuthEmulatorPlatform.androidAvd, '10.0.2.2'),
        (FirebaseAuthEmulatorPlatform.loopback, '127.0.0.1'),
      ]) {
        final auth = _Auth(_project);
        final connected = await connectFirebaseAuthEmulator(
          auth: auth,
          projectId: _project,
          platform: platform,
          host: host,
          port: 9099,
        );
        expect(connected, same(auth));
        expect(auth.connections, [(host, 9099, false)]);
      }
    },
  );

  test('invalid project and endpoint reject before touching the SDK', () async {
    for (final (configured, appProject, host, port)
        in <(String, String, String?, int?)>[
          ('production-example', 'production-example', '127.0.0.1', 9099),
          (_project, 'demo-other-project', '127.0.0.1', 9099),
          ('', _project, '127.0.0.1', 9099),
          (_project, _project, null, 9099),
          (_project, _project, '127.0.0.1', null),
          (_project, _project, 'https://127.0.0.1', 9099),
          (_project, _project, '10.0.2.2', 9099),
          (_project, _project, 'firebase.example.test', 9099),
          (_project, _project, '127.0.0.1', 65536),
        ]) {
      final auth = _Auth(appProject);
      await expectLater(
        connectFirebaseAuthEmulator(
          auth: auth,
          projectId: configured,
          platform: FirebaseAuthEmulatorPlatform.loopback,
          host: host,
          port: port,
        ),
        throwsArgumentError,
      );
      expect(auth.connections, isEmpty);
    }
  });

  test('SDK binding failure propagates without fallback', () async {
    final error = StateError('cannot bind');
    final auth = _Auth(_project, error: error);
    await expectLater(
      connectFirebaseAuthEmulator(
        auth: auth,
        projectId: _project,
        platform: FirebaseAuthEmulatorPlatform.loopback,
        host: '127.0.0.1',
        port: 9099,
      ),
      throwsA(same(error)),
    );
    expect(auth.connections, [('127.0.0.1', 9099, false)]);
  });

  test('maps Firebase user fields to a provider-neutral identity', () {
    final result = mapFirebaseAuthUser(_User(), provider: AuthProvider.google);
    expect(
      result,
      AuthIdentity(
        uid: 'uid-1',
        email: 'user@example.test',
        provider: AuthProvider.google,
        emailVerified: true,
      ),
    );
  });

  test('maps only recognized error codes and discards SDK details', () {
    final expected = {
      'invalid-credential': AuthFailureReason.invalidCredentials,
      'network-request-failed': AuthFailureReason.network,
      'too-many-requests': AuthFailureReason.rateLimited,
      'requires-recent-login': AuthFailureReason.recentLoginRequired,
      'popup-closed-by-user': AuthFailureReason.cancelled,
      'operation-not-allowed': AuthFailureReason.providerUnavailable,
      'email-already-in-use': AuthFailureReason.accountCollision,
    };
    for (final entry in expected.entries) {
      final failure = mapFirebaseAuthFailure(
        FirebaseAuthException(
          code: entry.key,
          message: 'private SDK text',
          email: 'private@example.test',
        ),
      );
      expect(failure, isNotNull);
      expect(AuthFailureReason.fromFailure(failure!), entry.value);
      expect(failure.fieldIssues.map((issue) => issue.code), [
        entry.value.code,
      ]);
    }
    expect(
      mapFirebaseAuthFailure(
        FirebaseAuthException(code: 'unknown-future-code'),
      ),
      isNull,
    );
    final validation = mapFirebaseAuthFailure(
      FirebaseAuthException(code: 'weak-password'),
    )!;
    expect(validation.code, FailureCode.validation);
    expect(validation.fieldIssues.single.fieldKey, 'password');
  });
}

final class _Auth implements FirebaseAuth {
  _Auth(String projectId, {this.error}) : app = _App(projectId);

  @override
  final FirebaseApp app;
  final Object? error;
  final connections = <(String, int, bool)>[];

  @override
  Future<void> useAuthEmulator(
    String host,
    int port, {
    bool automaticHostMapping = true,
  }) async {
    connections.add((host, port, automaticHostMapping));
    if (error case final failure?) throw failure;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _App implements FirebaseApp {
  _App(String projectId)
    : options = FirebaseOptions(
        apiKey: 'demo-key',
        appId: 'demo-app',
        messagingSenderId: '0',
        projectId: projectId,
      );

  @override
  final FirebaseOptions options;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _User implements User {
  @override
  String get uid => 'uid-1';

  @override
  String get email => 'user@example.test';

  @override
  bool get emailVerified => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
