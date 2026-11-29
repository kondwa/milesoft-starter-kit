import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';

/// Copies public identity fields. The caller supplies the active sign-in method.
AuthIdentity mapFirebaseAuthUser(User user, {required AuthProvider provider}) =>
    AuthIdentity(
      uid: user.uid,
      email: user.email,
      provider: provider,
      emailVerified: user.emailVerified,
    );

/// Translates recognized errors without exposing SDK details.
///
/// Unknown codes return null so the operation boundary can rethrow them.
Failure? mapFirebaseAuthFailure(FirebaseAuthException error) {
  final reason = switch (error.code) {
    'invalid-credential' ||
    'user-not-found' ||
    'wrong-password' ||
    'user-disabled' ||
    'user-token-expired' ||
    'invalid-user-token' ||
    'user-mismatch' => AuthFailureReason.invalidCredentials,
    'network-request-failed' => AuthFailureReason.network,
    'too-many-requests' => AuthFailureReason.rateLimited,
    'requires-recent-login' => AuthFailureReason.recentLoginRequired,
    'popup-closed-by-user' ||
    'cancelled-popup-request' ||
    'web-context-canceled' => AuthFailureReason.cancelled,
    'operation-not-allowed' ||
    'popup-blocked' => AuthFailureReason.providerUnavailable,
    'email-already-in-use' ||
    'account-exists-with-different-credential' ||
    'credential-already-in-use' => AuthFailureReason.accountCollision,
    _ => null,
  };
  if (reason != null) return reason.toFailure();

  final fieldIssue = switch (error.code) {
    'invalid-email' => const ValidationIssue(
      fieldKey: 'email',
      code: 'invalid_format',
    ),
    'weak-password' => const ValidationIssue(
      fieldKey: 'password',
      code: 'weak_password',
    ),
    _ => null,
  };
  return fieldIssue == null
      ? null
      : Failure(FailureCode.validation, fieldIssues: [fieldIssue]);
}
