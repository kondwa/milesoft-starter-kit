import 'package:firebase_auth/firebase_auth.dart';

/// Local host mappings used by the supported emulator test environments.
enum FirebaseAuthEmulatorPlatform {
  loopback('127.0.0.1'),
  androidAvd('10.0.2.2');

  const FirebaseAuthEmulatorPlatform(this.host);

  final String host;
}

final _demoProject = RegExp(r'^demo-[a-z0-9]+(?:-[a-z0-9]+)*$');

/// Binds a fresh, host-injected Auth instance before any Auth operation.
///
/// The host initializes Firebase with its own demo options and must await
/// this call before handing the instance to a repository. Discard the
/// instance if binding fails. There is no fallback to public Firebase.
Future<FirebaseAuth> connectFirebaseAuthEmulator({
  required FirebaseAuth auth,
  required String projectId,
  required FirebaseAuthEmulatorPlatform platform,
  required String? host,
  required int? port,
}) async {
  if (!_demoProject.hasMatch(projectId) ||
      auth.app.options.projectId != projectId) {
    throw ArgumentError('Auth emulator requires a matching demo project.');
  }
  if (host != platform.host || port == null || port < 1 || port > 65535) {
    throw ArgumentError('Auth emulator requires an explicit local endpoint.');
  }
  await auth.useAuthEmulator(platform.host, port, automaticHostMapping: false);
  return auth;
}
