import 'package:flutter_dotenv/flutter_dotenv.dart';

final class IdentityEnvironment {
  const IdentityEnvironment._(
    this.mode,
    this.privacy,
    this.terms,
    this._values,
  );

  static const qaProjectId = 'milesoft-appkit-qa';
  static const projectId = 'demo-milesoft-app-kit';
  final String mode;
  bool get isFake => mode == 'fake';
  bool get isEmulator => mode == 'emulator';
  bool get isQa => mode == 'qa';
  final Uri? privacy;
  final Uri? terms;

  final Map<String, String> _values;

  String value(String key) => _values[key] ?? '';

  static Future<IdentityEnvironment> load() async {
    final settings = DotEnv();
    await settings.load(
      fileName: 'config/default.env',
      overrideWithFiles: ['config/showcase.env'],
      isOptional: true,
    );
    return fromValues(settings.env);
  }

  static IdentityEnvironment fromValues(Map<String, String> values) => parse(
    mode: values['MILESOFT_IDENTITY_MODE'] ?? 'fake',
    project: values['MILESOFT_FIREBASE_PROJECT_ID'] ?? '',
    privacy: values['MILESOFT_PRIVACY_URL'] ?? '',
    terms: values['MILESOFT_TERMS_URL'] ?? '',
    values: values,
  );

  static IdentityEnvironment parse({
    String mode = 'fake',
    String project = '',
    String privacy = '',
    String terms = '',
    Map<String, String> values = const {},
  }) {
    final validMode = switch (mode) {
      'fake' => true,
      'emulator' => project == projectId,
      'qa' => project == qaProjectId,
      _ => false,
    };
    if (!validMode) {
      throw ArgumentError(
        'Select fake mode or the matching demo or QA project.',
      );
    }
    return IdentityEnvironment._(
      mode,
      _legalUrl(privacy),
      _legalUrl(terms),
      Map.unmodifiable(values),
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
