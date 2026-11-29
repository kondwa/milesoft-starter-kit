import 'package:milesoft_auth/src/domain/auth_identity.dart';
import 'package:milesoft_core/milesoft_core.dart';

enum AuthSessionPhase {
  initializing,
  signedOut,
  signedIn,
  verificationRequired,
  recoverableError,
}

/// A session snapshot. Only authenticated phases carry an identity.
final class AuthSession {
  const AuthSession._(this.phase, {this.identity, this.failure});

  const AuthSession.initializing() : this._(AuthSessionPhase.initializing);

  const AuthSession.signedOut() : this._(AuthSessionPhase.signedOut);

  AuthSession.authenticated(AuthIdentity identity)
    : this._(
        identity.emailVerified
            ? AuthSessionPhase.signedIn
            : AuthSessionPhase.verificationRequired,
        identity: identity,
      );

  const AuthSession.recoverableError(Failure failure)
    : this._(AuthSessionPhase.recoverableError, failure: failure);

  final AuthSessionPhase phase;
  final AuthIdentity? identity;
  final Failure? failure;

  /// Emits initialization first, then subscribes to a fresh snapshot stream.
  ///
  /// The source supplies the current resolution followed by changes in order.
  /// Expected recoverable errors are snapshots. Cancellation detaches the
  /// underlying subscription. Unexpected stream errors remain stream errors.
  static Stream<AuthSession> observe(
    Stream<AuthSession> Function() snapshots,
  ) async* {
    yield const AuthSession.initializing();
    yield* snapshots();
  }
}
