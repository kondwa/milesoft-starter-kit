import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/milesoft_auth_presentation.dart';
import 'package:milesoft_auth/testing.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:showcase/identity/fake_identity_store.dart';
import 'package:showcase/identity/identity_environment.dart';

Future<FirebaseApp> initializeDemoFirebase({
  required bool isWeb,
  required Future<FirebaseApp> Function({
    String? name,
    required FirebaseOptions options,
  })
  initialize,
}) async {
  // The native Firestore delegate resolves the default Firebase app.
  final app = await initialize(
    name: isWeb ? 'milesoft-showcase-emulator' : null,
    options: FirebaseOptions(
      // Native Firebase validates the key format even for local callables.
      apiKey: isWeb
          ? 'demo-api-key'
          : 'A00000000000000000000000000000000000000',
      appId: '1:1234567890:${isWeb ? 'web' : 'android'}:milesoftshowcase',
      messagingSenderId: '1234567890',
      projectId: IdentityEnvironment.projectId,
    ),
  );
  if (app.options.projectId != IdentityEnvironment.projectId) {
    throw StateError('The Firebase app must use the showcase demo project.');
  }
  return app;
}

Future<FirebaseApp> initializeQaFirebase({
  required bool isWeb,
  required FirebaseOptions options,
  required Future<FirebaseApp> Function({
    String? name,
    required FirebaseOptions options,
  })
  initialize,
}) async {
  if (options.projectId != IdentityEnvironment.qaProjectId ||
      options.apiKey.isEmpty ||
      options.appId.isEmpty ||
      options.messagingSenderId.isEmpty ||
      (isWeb && (options.authDomain?.isEmpty ?? true))) {
    throw StateError('Provide Firebase options for the dedicated QA project.');
  }
  final app = await initialize(
    name: isWeb ? 'milesoft-showcase-qa' : null,
    options: options,
  );
  if (app.options.projectId != IdentityEnvironment.qaProjectId) {
    throw StateError('The initialized Firebase app must use the QA project.');
  }
  return app;
}

FirebaseOptions _qaOptions(IdentityEnvironment environment) => FirebaseOptions(
  apiKey: kIsWeb
      ? environment.value('MILESOFT_QA_WEB_API_KEY')
      : environment.value('MILESOFT_QA_ANDROID_API_KEY'),
  appId: kIsWeb
      ? environment.value('MILESOFT_QA_WEB_APP_ID')
      : environment.value('MILESOFT_QA_ANDROID_APP_ID'),
  messagingSenderId: environment.value('MILESOFT_QA_SENDER_ID'),
  projectId: IdentityEnvironment.qaProjectId,
  authDomain: kIsWeb ? environment.value('MILESOFT_QA_AUTH_DOMAIN') : null,
);

Future<FirebaseGoogleSignIn> _qaGoogleSignIn(
  IdentityEnvironment environment,
) async {
  if (kIsWeb) return const FirebaseGoogleSignIn.web();
  final serverClientId = environment.value('MILESOFT_QA_GOOGLE_CLIENT_ID');
  if (serverClientId.isEmpty) {
    throw StateError('Provide the QA web OAuth client ID for Android.');
  }
  final google = GoogleSignIn.instance;
  await google.initialize(serverClientId: serverClientId);
  return FirebaseGoogleSignIn.android(google);
}

final class IdentityServices {
  IdentityServices._(this.environment, AuthRepository repository)
    : auth = AuthUseCases(
        repository,
        clock: const SystemClock(),
        verificationCooldown: const Duration(seconds: 60),
      );

  final IdentityEnvironment environment;
  final AuthUseCases auth;
  late final session = AuthSessionCubit(auth);
  late final ProfileRepository profiles;
  AccountDeletionRepository? deletion;
  FakeAuthRepository? fake;
  FirebaseApp? _app;

  ProfileSessionScope? get scope {
    final current = session.state;
    if (current.snapshot.phase != AuthSessionPhase.signedIn) return null;
    return ProfileSessionScope(
      uid: current.snapshot.identity!.uid,
      generation: current.generation,
    );
  }

  static Future<IdentityServices> open(IdentityEnvironment environment) async {
    if (environment.isFake) {
      final repository = FakeAuthRepository(clock: const SystemClock());
      final services = IdentityServices._(environment, repository)
        ..fake = repository;
      final store = FakeIdentityStore(repository, () => services.scope);
      return services
        ..profiles = store
        ..deletion = store;
    }

    if (!kIsWeb &&
        (defaultTargetPlatform != TargetPlatform.android || !kDebugMode)) {
      throw StateError('Use Chrome or an Android debug emulator.');
    }
    const platform = kIsWeb
        ? FirebaseAuthEmulatorPlatform.loopback
        : FirebaseAuthEmulatorPlatform.androidAvd;
    const project = IdentityEnvironment.projectId;
    final app = environment.isQa
        ? await initializeQaFirebase(
            isWeb: kIsWeb,
            options: _qaOptions(environment),
            initialize: Firebase.initializeApp,
          )
        : await initializeDemoFirebase(
            isWeb: kIsWeb,
            initialize: Firebase.initializeApp,
          );
    try {
      final auth = firebase_auth.FirebaseAuth.instanceFor(app: app);
      final firestore = FirebaseFirestore.instanceFor(app: app);
      final services = IdentityServices._(
        environment,
        FirebaseAuthRepository(
          auth,
          googleSignIn: environment.isQa
              ? await _qaGoogleSignIn(environment)
              : null,
        ),
      ).._app = app;
      if (environment.isQa) {
        return services
          ..profiles = FirebaseProfileRepository.firestoreOnly(
            firestore: firestore,
            currentScope: () => services.scope,
          );
      }
      final functions = FirebaseFunctions.instanceFor(
        app: app,
        region: 'us-central1',
      );

      await connectFirebaseAuthEmulator(
        auth: auth,
        projectId: project,
        platform: platform,
        host: platform.host,
        port: 9099,
      );
      connectFirebaseProfileEmulators(
        firestore: firestore,
        functions: functions,
        projectId: project,
        platform: platform,
        host: platform.host,
        firestorePort: 8080,
        functionsPort: 5001,
      );
      return services
        ..profiles = FirebaseProfileRepository(
          firestore: firestore,
          functions: functions,
          currentScope: () => services.scope,
        )
        ..deletion = FirebaseDeletionRepository(
          functions,
          () => services.scope,
        );
    } catch (_) {
      await app.delete();
      rethrow;
    }
  }

  Future<void> close() async {
    await session.close();
    await fake?.dispose();
    await _app?.delete();
  }
}
