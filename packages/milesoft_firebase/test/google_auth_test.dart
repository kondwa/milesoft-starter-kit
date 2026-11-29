import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart' as google;
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_firebase/milesoft_firebase.dart';

void main() {
  test(
    'web uses Firebase popup and preserves the Firebase-selected identity',
    () async {
      final sdk = _Auth();
      final repository = FirebaseAuthRepository(
        sdk,
        googleSignIn: const FirebaseGoogleSignIn.web(),
      );
      expect(repository.capabilities.supports(AuthProvider.google), isTrue);
      final result = await repository.signInWithProvider(
        AuthProvider.google,
      ) as Success<AuthIdentity>;
      expect(result.value.uid, 'firebase-selected-uid');
      expect(result.value.provider, AuthProvider.google);
      expect(sdk.operations, ['popup']);
      final restored = await repository.observeSession().skip(1).first;
      expect(restored.identity, result.value);
      expect(
        await repository.reauthenticateWithProvider(AuthProvider.google),
        isA<Success<void>>(),
      );
      expect(sdk.user.reauthProvider, 'google.com');
    },
  );

  test(
    'Android exchanges the SDK ID token and uses it for reauthentication',
    () async {
      final sdk = _Auth();
      final googleSdk = _Google();
      final repository = FirebaseAuthRepository(
        sdk,
        googleSignIn: FirebaseGoogleSignIn.android(googleSdk),
      );
      expect(
        await repository.signInWithProvider(AuthProvider.google),
        isA<Success<AuthIdentity>>(),
      );
      expect(sdk.operations, ['credential']);
      expect(sdk.token, 'synthetic-id-token');
      expect(
        await repository.reauthenticateWithProvider(AuthProvider.google),
        isA<Success<void>>(),
      );
      expect(sdk.user.reauthToken, 'synthetic-id-token');
      expect(googleSdk.requests, 2);
    },
  );

  test(
    'maps popup cancellation, blocking and collisions without merging accounts',
    () async {
      final sdk = _Auth();
      final repository = FirebaseAuthRepository(
        sdk,
        googleSignIn: const FirebaseGoogleSignIn.web(),
      );
      for (final (code, reason) in [
        ('popup-closed-by-user', AuthFailureReason.cancelled),
        ('popup-blocked', AuthFailureReason.providerUnavailable),
        (
          'account-exists-with-different-credential',
          AuthFailureReason.accountCollision,
        ),
        ('network-request-failed', AuthFailureReason.network),
      ]) {
        sdk.error = firebase.FirebaseAuthException(
          code: code,
          email: 'private@example.test',
        );
        expect(
          _reason(await repository.signInWithProvider(AuthProvider.google)),
          reason,
        );
        expect(sdk.currentUser, isNull);
      }
      expect(sdk.operations, List.filled(4, 'popup'));
    },
  );

  test(
    'disabled providers and Android cancellation or missing token fail safely',
    () async {
      final sdk = _Auth();
      final disabled = FirebaseAuthRepository(sdk);
      expect(
        _reason(await disabled.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.providerUnavailable,
      );
      final googleSdk = _Google();
      final repository = FirebaseAuthRepository(
        sdk,
        googleSignIn: FirebaseGoogleSignIn.android(googleSdk),
      );
      expect(
        _reason(await repository.signInWithProvider(AuthProvider.apple)),
        AuthFailureReason.providerUnavailable,
      );
      googleSdk.error = const google.GoogleSignInException(
        code: google.GoogleSignInExceptionCode.canceled,
      );
      expect(
        _reason(await repository.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.cancelled,
      );
      googleSdk.error = const google.GoogleSignInException(
        code: google.GoogleSignInExceptionCode.interrupted,
      );
      expect(
        _reason(await repository.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.providerUnavailable,
      );
      googleSdk.error = null;
      googleSdk.token = null;
      expect(
        _reason(await repository.signInWithProvider(AuthProvider.google)),
        AuthFailureReason.providerUnavailable,
      );
      expect(sdk.operations, isEmpty);
    },
  );

  test('restored provider follows the SDK token and unsupported sessions stay restricted', () async {
    final sdk = _Auth()..currentUser = _User();
    final repository = FirebaseAuthRepository(
      sdk,
      googleSignIn: const FirebaseGoogleSignIn.web(),
    );
    sdk.currentUser!.provider = 'password';
    expect(
      (await repository.observeSession().skip(1).first).identity?.provider,
      AuthProvider.emailPassword,
    );
    sdk.currentUser!.provider = 'apple.com';
    final unsupported = await repository.observeSession().skip(1).first;
    expect(unsupported.phase, AuthSessionPhase.recoverableError);
    expect(unsupported.identity, isNull);
  });
}

AuthFailureReason? _reason<T>(Result<T> result) =>
    AuthFailureReason.fromFailure((result as Failed<T>).failure);

final class _Auth implements firebase.FirebaseAuth {
  final user = _User();
  final operations = <String>[];
  firebase.FirebaseAuthException? error;
  String? token;

  @override
  _User? currentUser;

  @override
  Stream<firebase.User?> userChanges() => Stream.value(currentUser);

  @override
  Future<firebase.UserCredential> signInWithPopup(
    firebase.AuthProvider provider,
  ) async {
    expect(provider.providerId, 'google.com');
    operations.add('popup');
    return _result();
  }

  @override
  Future<firebase.UserCredential> signInWithCredential(
    firebase.AuthCredential credential,
  ) async {
    expect(credential.providerId, 'google.com');
    operations.add('credential');
    token = (credential as firebase.OAuthCredential).idToken;
    return _result();
  }

  firebase.UserCredential _result() {
    if (error case final failure?) throw failure;
    return _Credential(currentUser = user);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _User implements firebase.User {
  String? provider = 'google.com';
  String? reauthProvider;
  String? reauthToken;

  @override
  String get uid => 'firebase-selected-uid';

  @override
  String get email => 'person@example.test';

  @override
  bool get emailVerified => true;

  @override
  Future<firebase.IdTokenResult> getIdTokenResult([
    bool forceRefresh = false,
  ]) async => _Token(provider);

  @override
  Future<firebase.UserCredential> reauthenticateWithPopup(
    firebase.AuthProvider provider,
  ) async {
    reauthProvider = provider.providerId;
    return _Credential(this);
  }

  @override
  Future<firebase.UserCredential> reauthenticateWithCredential(
    firebase.AuthCredential credential,
  ) async {
    reauthToken = (credential as firebase.OAuthCredential).idToken;
    return _Credential(this);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Token implements firebase.IdTokenResult {
  _Token(this.signInProvider);
  @override
  final String? signInProvider;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Credential implements firebase.UserCredential {
  _Credential(this.user);
  @override
  final firebase.User user;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Google implements google.GoogleSignIn {
  var requests = 0;
  String? token = 'synthetic-id-token';
  google.GoogleSignInException? error;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<google.GoogleSignInAccount> authenticate({
    List<String> scopeHint = const [],
  }) async {
    requests++;
    if (error case final failure?) throw failure;
    return _GoogleAccount(token);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _GoogleAccount implements google.GoogleSignInAccount {
  _GoogleAccount(this.token);
  final String? token;
  @override
  google.GoogleSignInAuthentication get authentication =>
      google.GoogleSignInAuthentication(idToken: token);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
