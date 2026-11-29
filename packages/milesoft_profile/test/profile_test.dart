import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:test/test.dart';

void main() {
  final created = DateTime.utc(2026, 11, 27);

  Profile profile() => Profile(
    uid: 'opaque-user',
    displayName: '',
    theme: ProfileTheme.system,
    createdAt: created,
    updatedAt: created,
    revision: 0,
  );

  test(
    'provisioned snapshots preserve empty names and authoritative metadata',
    () {
      final initial = profile();
      expect(initial.uid, 'opaque-user');
      expect(initial.schemaVersion, 1);
      expect(initial.displayName, isEmpty);
      expect(initial.theme, ProfileTheme.system);
      expect(initial.createdAt.isUtc, isTrue);
      expect(initial.updatedAt, initial.createdAt);
      expect(initial.revision, 0);
      expect(initial, profile());
      expect(initial.hashCode, profile().hashCode);
    },
  );

  test('snapshot decoding round-trips fields and tolerates additive data', () {
    final json = <String, Object?>{
      'uid': 'opaque-user',
      'schemaVersion': 1,
      'displayName': 'Mélanie',
      'theme': 'dark',
      'createdAt': '2026-11-27T07:00:00+02:00',
      'updatedAt': '2026-11-27T06:00:00Z',
      'revision': 7,
      'futureField': 'ignored',
    };
    final snapshot = Profile.fromJson(json);
    json['displayName'] = 'changed';
    expect(snapshot.displayName, 'Mélanie');
    expect(snapshot.createdAt, DateTime.utc(2026, 11, 27, 5));
    expect(snapshot.updatedAt, DateTime.utc(2026, 11, 27, 6));
    expect(snapshot.theme, ProfileTheme.dark);
    expect(snapshot.revision, 7);
    expect(snapshot.toJson().containsKey('futureField'), isFalse);
    expect(Profile.fromJson(snapshot.toJson()), snapshot);
  });

  test('invalid or unsupported snapshots fail with safe schema errors', () {
    final baseline = profile().toJson();
    for (final (field, value) in <(String, Object?)>[
      ('uid', ' '),
      ('schemaVersion', 2),
      ('displayName', null),
      ('theme', 'sepia'),
      ('createdAt', '2026-11-27T07:00:00'),
      ('createdAt', 'not-a-timestamp'),
      ('updatedAt', '2026-10-27T07:00:00Z'),
      ('revision', -1),
      ('revision', 1.5),
    ]) {
      expect(
        () => Profile.fromJson({...baseline, field: value}),
        throwsFormatException,
        reason: field,
      );
    }
    expect(
      () => Profile.fromJson(<String, Object?>{...baseline}..remove('uid')),
      throwsFormatException,
    );
  });

  test(
    'patches trim names and serialize only editable values and revision',
    () {
      final patch = ProfilePatch(
        expectedRevision: 7,
        displayName: '  Demo User  ',
        theme: ProfileTheme.light,
      );
      expect(patch.displayName, 'Demo User');
      expect(patch.toJson(), {
        'expectedRevision': 7,
        'displayName': 'Demo User',
        'theme': 'light',
      });
      expect(
        ProfilePatch(expectedRevision: 0, theme: ProfileTheme.system).toJson(),
        {'expectedRevision': 0, 'theme': 'system'},
      );
    },
  );

  test('empty edits and invalid display names or revisions are rejected', () {
    expect(() => ProfilePatch(expectedRevision: 0), throwsArgumentError);
    expect(
      () => ProfilePatch(expectedRevision: -1, theme: ProfileTheme.dark),
      throwsArgumentError,
    );
    expect(
      () => ProfilePatch(expectedRevision: 0, displayName: '  '),
      throwsArgumentError,
    );
    final valid = List.filled(80, '🙂').join();
    expect(
      ProfilePatch(expectedRevision: 0, displayName: valid).displayName,
      valid,
    );
    expect(
      () => ProfilePatch(expectedRevision: 0, displayName: 'x$valid'),
      throwsArgumentError,
    );
  });

  test('scope separates account identity from session generation', () {
    final scope = ProfileSessionScope(uid: 'opaque-user', generation: 1);
    expect(scope, ProfileSessionScope(uid: 'opaque-user', generation: 1));
    expect(
      scope,
      isNot(ProfileSessionScope(uid: 'opaque-user', generation: 2)),
    );
    expect(
      () => ProfileSessionScope(uid: '', generation: 1),
      throwsArgumentError,
    );
    expect(
      () => ProfileSessionScope(uid: 'opaque-user', generation: -1),
      throwsArgumentError,
    );
  });
}
