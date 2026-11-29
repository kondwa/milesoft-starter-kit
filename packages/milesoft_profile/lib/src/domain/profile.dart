enum ProfileTheme { light, dark, system }

const _maximumDisplayNameLength = 80;

/// A server-authored profile snapshot scoped to an opaque user ID.
final class Profile {
  Profile({
    required this.uid,
    this.schemaVersion = currentSchemaVersion,
    required this.displayName,
    required this.theme,
    required DateTime createdAt,
    required DateTime updatedAt,
    required this.revision,
  }) : createdAt = createdAt.toUtc(),
       updatedAt = updatedAt.toUtc() {
    if (uid.trim().isEmpty) {
      throw ArgumentError('A profile requires an owner UID.');
    }
    if (schemaVersion != currentSchemaVersion) {
      throw ArgumentError('Unsupported profile schema version.');
    }
    if (displayName != displayName.trim() ||
        displayName.runes.length > _maximumDisplayNameLength) {
      throw ArgumentError('Invalid snapshot display name.');
    }
    if (revision < 0 || updatedAt.isBefore(createdAt)) {
      throw ArgumentError('Invalid profile metadata.');
    }
  }

  static const currentSchemaVersion = 1;

  /// Decodes a provider-neutral snapshot. Extra fields in this version are
  /// ignored. Storage adapters must convert native timestamps to ISO strings.
  factory Profile.fromJson(Map<String, Object?> json) {
    if (json case {
      'uid': final String uid,
      'schemaVersion': final int version,
      'displayName': final String displayName,
      'theme': final String themeName,
      'createdAt': final String created,
      'updatedAt': final String updated,
      'revision': final int revision,
    }) {
      try {
        return Profile(
          uid: uid,
          schemaVersion: version,
          displayName: displayName,
          theme: ProfileTheme.values.byName(themeName),
          createdAt: _parseTimestamp(created),
          updatedAt: _parseTimestamp(updated),
          revision: revision,
        );
      } on ArgumentError {
        throw const FormatException('Invalid or unsupported profile snapshot.');
      }
    }
    throw const FormatException('Missing or invalid profile snapshot fields.');
  }

  final String uid;
  final int schemaVersion;
  final String displayName;
  final ProfileTheme theme;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int revision;

  /// Encodes a read snapshot. Use [ProfilePatch] for client writes.
  Map<String, Object> toJson() => {
    'uid': uid,
    'schemaVersion': schemaVersion,
    'displayName': displayName,
    'theme': theme.name,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'revision': revision,
  };

  static DateTime _parseTimestamp(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null || !parsed.isUtc) {
      throw const FormatException('Profile timestamps require a time zone.');
    }
    return parsed;
  }

  @override
  bool operator ==(Object other) =>
      other is Profile &&
      uid == other.uid &&
      schemaVersion == other.schemaVersion &&
      displayName == other.displayName &&
      theme == other.theme &&
      createdAt == other.createdAt &&
      updatedAt == other.updatedAt &&
      revision == other.revision;

  @override
  int get hashCode => Object.hash(
    uid,
    schemaVersion,
    displayName,
    theme,
    createdAt,
    updatedAt,
    revision,
  );
}

/// The editable values and the revision on which the edit is based.
final class ProfilePatch {
  ProfilePatch({
    required this.expectedRevision,
    String? displayName,
    this.theme,
  }) : displayName = displayName?.trim() {
    if (expectedRevision < 0) {
      throw ArgumentError('The expected profile revision must be nonnegative.');
    }
    final name = this.displayName;
    if (name == null && theme == null) {
      throw ArgumentError('A profile patch requires an editable field.');
    }
    if (name != null &&
        (name.isEmpty || name.runes.length > _maximumDisplayNameLength)) {
      throw ArgumentError('Invalid edited display name.');
    }
  }

  final int expectedRevision;
  final String? displayName;
  final ProfileTheme? theme;

  /// Excludes ownership, schema, timestamps and other privileged metadata.
  Map<String, Object> toJson() => {
    'expectedRevision': expectedRevision,
    'displayName': ?displayName,
    'theme': ?theme?.name,
  };
}
