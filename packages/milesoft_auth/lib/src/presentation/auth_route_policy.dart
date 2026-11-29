import 'package:milesoft_auth/milesoft_auth.dart';

enum AuthRouteDecision { wait, signIn, verifyEmail, recoverSession, allow }

/// Navigation policy for protected showcase destinations.
final class AuthRoutePolicy {
  AuthRoutePolicy(Iterable<String> allowedReturnPaths)
    : _allowedReturnPaths = Set.unmodifiable(allowedReturnPaths);

  static final _internalPath = RegExp(
    r'^/(?:[a-zA-Z0-9_-]+(?:/[a-zA-Z0-9_-]+)*)?$',
  );
  final Set<String> _allowedReturnPaths;

  AuthRouteDecision decision(AuthSession session) => switch (session.phase) {
    AuthSessionPhase.initializing => AuthRouteDecision.wait,
    AuthSessionPhase.signedOut => AuthRouteDecision.signIn,
    AuthSessionPhase.verificationRequired => AuthRouteDecision.verifyEmail,
    AuthSessionPhase.recoverableError => AuthRouteDecision.recoverSession,
    AuthSessionPhase.signedIn => AuthRouteDecision.allow,
  };

  /// Returns an exact allowlisted internal path without parameters or fragment.
  String? safeReturn(String? destination) {
    if (destination == null || !_allowedReturnPaths.contains(destination)) {
      return null;
    }
    final match = _internalPath.matchAsPrefix(destination);
    return match?.end == destination.length ? destination : null;
  }
}
