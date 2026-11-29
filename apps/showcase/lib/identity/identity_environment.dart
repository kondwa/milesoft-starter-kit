final class IdentityEnvironment {
  const IdentityEnvironment._(this.isEmulator, this.privacy, this.terms);

  static const projectId = 'demo-milesoft-app-kit';
  static const fromBuild = String.fromEnvironment(
    'MILESOFT_IDENTITY_MODE',
    defaultValue: 'fake',
  );
  static const projectFromBuild = String.fromEnvironment(
    'MILESOFT_FIREBASE_PROJECT_ID',
  );

  final bool isEmulator;
  final Uri? privacy;
  final Uri? terms;

  static IdentityEnvironment parse({
    String mode = fromBuild,
    String project = projectFromBuild,
    String privacy = const String.fromEnvironment('MILESOFT_PRIVACY_URL'),
    String terms = const String.fromEnvironment('MILESOFT_TERMS_URL'),
  }) {
    if (mode != 'fake' && (mode != 'emulator' || project != projectId)) {
      throw ArgumentError(
        'Use fake mode or explicitly select the showcase demo project.',
      );
    }
    return IdentityEnvironment._(
      mode == 'emulator',
      _legalUrl(privacy),
      _legalUrl(terms),
    );
  }

  static Uri? _legalUrl(String value) {
    if (value.isEmpty) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.authority.contains('@')) {
      throw ArgumentError('Legal links require HTTPS.');
    }
    return uri;
  }
}
