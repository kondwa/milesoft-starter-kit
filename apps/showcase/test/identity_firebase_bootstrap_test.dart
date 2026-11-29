import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showcase/identity/identity_environment.dart';
import 'package:showcase/identity/identity_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'dotenv loads the bundled default and optional local override',
    () async {
      const codec = StringCodec();
      var includeOverride = false;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        return switch (codec.decodeMessage(message)) {
          'config/default.env' => codec.encodeMessage(
            'MILESOFT_IDENTITY_MODE=fake',
          ),
          'config/showcase.env' when includeOverride => codec.encodeMessage(
            'MILESOFT_IDENTITY_MODE=emulator\n'
            'MILESOFT_FIREBASE_PROJECT_ID=demo-milesoft-app-kit',
          ),
          _ => null,
        };
      });
      addTearDown(() {
        rootBundle.evict('config/default.env');
        rootBundle.evict('config/showcase.env');
        messenger.setMockMessageHandler('flutter/assets', null);
      });
      expect((await IdentityEnvironment.load()).isFake, isTrue);
      includeOverride = true;
      rootBundle.evict('config/showcase.env');
      expect((await IdentityEnvironment.load()).isEmulator, isTrue);
    },
  );

  test('dotenv settings select QA and preserve Firebase client values', () {
    final environment = IdentityEnvironment.fromValues({
      'MILESOFT_IDENTITY_MODE': 'qa',
      'MILESOFT_FIREBASE_PROJECT_ID': 'milesoft-appkit-qa',
      'MILESOFT_QA_WEB_APP_ID': 'fixture-app-id',
      'MILESOFT_PRIVACY_URL': 'https://example.test/privacy',
    });
    expect(environment.isQa, isTrue);
    expect(environment.value('MILESOFT_QA_WEB_APP_ID'), 'fixture-app-id');
    expect(environment.privacy?.host, 'example.test');
    expect(IdentityEnvironment.fromValues({}).isFake, isTrue);
  });

  test('QA mode accepts only the dedicated project', () {
    expect(
      IdentityEnvironment.parse(mode: 'qa', project: 'milesoft-appkit-qa').isQa,
      isTrue,
    );
    for (final project in ['', 'demo-milesoft-app-kit', 'some-other-project']) {
      expect(
        () => IdentityEnvironment.parse(mode: 'qa', project: project),
        throwsArgumentError,
      );
    }
  });

  for (final isWeb in [false, true]) {
    test('QA Firebase selects the correct app for isWeb=$isWeb', () async {
      const options = FirebaseOptions(
        apiKey: 'fixture',
        appId: 'fixture',
        messagingSenderId: 'fixture',
        projectId: 'milesoft-appkit-qa',
        authDomain: 'milesoft-appkit-qa.firebaseapp.com',
      );
      await initializeQaFirebase(
        isWeb: isWeb,
        options: options,
        initialize: ({String? name, required FirebaseOptions options}) async {
          expect(name, isWeb ? 'milesoft-showcase-qa' : null);
          return _App(options);
        },
      );
    });
  }

  test('QA rejects foreign options before initializing an SDK', () async {
    await expectLater(
      initializeQaFirebase(
        isWeb: true,
        options: const FirebaseOptions(
          apiKey: 'fixture',
          appId: 'fixture',
          messagingSenderId: 'fixture',
          projectId: 'another-project',
        ),
        initialize: ({String? name, required FirebaseOptions options}) async =>
            throw AssertionError('SDK initialization must not run'),
      ),
      throwsStateError,
    );
  });

  for (final (isWeb, expectedName) in [
    (false, null),
    (true, 'milesoft-showcase-emulator'),
  ]) {
    test('selects the Firebase app for isWeb=$isWeb', () async {
      final app = await initializeDemoFirebase(
        isWeb: isWeb,
        initialize: ({String? name, required FirebaseOptions options}) async {
          expect(name, expectedName);
          expect(options.projectId, 'demo-milesoft-app-kit');
          if (!isWeb) {
            expect(options.apiKey, matches(RegExp(r'^A[\w-]{38}$')));
          }
          return _App(options);
        },
      );
      expect(app.options.projectId, 'demo-milesoft-app-kit');
    });
  }

  test('rejects an initialized app for a different project', () async {
    await expectLater(
      initializeDemoFirebase(
        isWeb: false,
        initialize: ({String? name, required FirebaseOptions options}) async =>
            _App(
              const FirebaseOptions(
                apiKey: 'fixture',
                appId: 'fixture',
                messagingSenderId: 'fixture',
                projectId: 'demo-other',
              ),
            ),
      ),
      throwsStateError,
    );
  });
}

final class _App implements FirebaseApp {
  _App(this.options);

  @override
  final FirebaseOptions options;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
