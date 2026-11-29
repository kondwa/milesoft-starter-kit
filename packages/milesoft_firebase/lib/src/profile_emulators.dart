import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import 'package:milesoft_firebase/src/auth_emulator.dart';

/// Binds fresh profile SDK instances before any profile reads or calls.
void connectFirebaseProfileEmulators({
  required FirebaseFirestore firestore,
  required FirebaseFunctions functions,
  required String projectId,
  required FirebaseAuthEmulatorPlatform platform,
  required String? host,
  required int? firestorePort,
  required int? functionsPort,
}) {
  if (!RegExp(r'^demo-[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(projectId) ||
      firestore.app.options.projectId != projectId ||
      functions.app.options.projectId != projectId) {
    throw ArgumentError('Profile emulators require a matching demo project.');
  }
  if (host != platform.host ||
      firestorePort == null ||
      firestorePort < 1 ||
      firestorePort > 65535 ||
      functionsPort == null ||
      functionsPort < 1 ||
      functionsPort > 65535) {
    throw ArgumentError('Profile emulators require explicit local endpoints.');
  }
  firestore.useFirestoreEmulator(
    platform.host,
    firestorePort,
    automaticHostMapping: false,
  );
  functions.useFunctionsEmulator(
    platform.host,
    functionsPort,
    automaticHostMapping: false,
  );
}
