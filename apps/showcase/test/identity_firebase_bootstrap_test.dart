import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showcase/identity/identity_services.dart';

void main() {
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
