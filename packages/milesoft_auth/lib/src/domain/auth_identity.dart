/// A sign-in method described without provider SDK types.
enum AuthProvider { emailPassword, google, apple }

/// Sign-in methods enabled by the host and supported by its adapter.
final class AuthCapabilities {
  AuthCapabilities(Iterable<AuthProvider> providers)
    : providers = Set.unmodifiable(providers);

  final Set<AuthProvider> providers;

  bool supports(AuthProvider provider) => providers.contains(provider);
}

/// An immutable identity within the configured product and environment.
final class AuthIdentity {
  AuthIdentity({
    required this.uid,
    required this.provider,
    this.email,
    this.emailVerified = false,
  }) {
    if (uid.trim().isEmpty) {
      throw ArgumentError('An identity requires a nonblank UID.');
    }
    if (emailVerified && (email == null || email!.trim().isEmpty)) {
      throw ArgumentError('A verified identity requires an email.');
    }
  }

  final String uid;
  final String? email;
  final AuthProvider provider;
  final bool emailVerified;

  @override
  bool operator ==(Object other) =>
      other is AuthIdentity &&
      uid == other.uid &&
      email == other.email &&
      provider == other.provider &&
      emailVerified == other.emailVerified;

  @override
  int get hashCode => Object.hash(uid, email, provider, emailVerified);
}
