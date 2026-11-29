import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:milesoft_auth/milesoft_auth.dart' show AuthFailureReason;

/// A host-selected Google flow. Android requires an initialized SDK instance.
final class FirebaseGoogleSignIn {
  const FirebaseGoogleSignIn.web() : _android = null;

  const FirebaseGoogleSignIn.android(GoogleSignIn this._android);

  final GoogleSignIn? _android;

  Future<UserCredential?> signIn(FirebaseAuth auth) {
    if (_android == null) return auth.signInWithPopup(GoogleAuthProvider());
    return _exchange(auth.signInWithCredential);
  }

  Future<UserCredential?> reauthenticate(User user) {
    if (_android == null) {
      return user.reauthenticateWithPopup(GoogleAuthProvider());
    }
    return _exchange(user.reauthenticateWithCredential);
  }

  Future<UserCredential?> _exchange(
    Future<UserCredential> Function(AuthCredential) submit,
  ) async {
    final android = _android!;
    if (!android.supportsAuthenticate()) return null;
    final account = await android.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) return null;
    return submit(GoogleAuthProvider.credential(idToken: token));
  }
}

/// Maps known plugin outcomes without using provider descriptions.
AuthFailureReason? googleSignInFailure(Object error) {
  if (error is! GoogleSignInException) return null;
  return switch (error.code) {
    GoogleSignInExceptionCode.canceled => AuthFailureReason.cancelled,
    GoogleSignInExceptionCode.userMismatch =>
      AuthFailureReason.invalidCredentials,
    _ => AuthFailureReason.providerUnavailable,
  };
}
