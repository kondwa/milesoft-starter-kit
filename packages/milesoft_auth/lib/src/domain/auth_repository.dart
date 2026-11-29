import 'package:milesoft_auth/src/domain/auth_identity.dart';
import 'package:milesoft_auth/src/domain/auth_session.dart';
import 'package:milesoft_core/milesoft_core.dart';

/// Provider-neutral port for one host-configured product and environment.
///
/// Return expected failures as core [Result] values. Expected cancellation
/// leaves the settled session intact. Implementations own credential exchange
/// and persistence. Callers must never log or persist submitted credentials.
abstract interface class AuthRepository {
  AuthCapabilities get capabilities;

  /// Each call creates an observation with initialization first, then the
  /// current resolution and later changes in order. Report recoverable errors
  /// as snapshots. Cancellation releases the observation.
  Stream<AuthSession> observeSession();

  Future<Result<AuthIdentity>> register({
    required String email,
    required String password,
  });

  Future<Result<AuthIdentity>> signInWithPassword({
    required String email,
    required String password,
  });

  /// Starts a supported external provider flow.
  Future<Result<AuthIdentity>> signInWithProvider(AuthProvider provider);

  Future<Result<void>> signOut();

  /// Sends verification for the current identity using host configuration.
  Future<Result<void>> requestEmailVerification();

  /// Public response must be equivalent for registered and unknown addresses.
  Future<Result<void>> requestPasswordReset(String email);

  /// Reloads the current provider identity, or returns null when signed out.
  Future<Result<AuthIdentity?>> reloadIdentity();

  /// Refreshes authentication for the current identity only.
  Future<Result<void>> reauthenticateWithPassword(String password);

  /// Refreshes authentication with the current identity's external provider.
  Future<Result<void>> reauthenticateWithProvider(AuthProvider provider);
}
