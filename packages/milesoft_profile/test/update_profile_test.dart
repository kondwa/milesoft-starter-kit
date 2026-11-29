import 'dart:async';

import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:test/test.dart';

import 'support/profile_fixture.dart';

void main() {
  late ProfileFixture repository;
  late ProfileUseCases profiles;
  setUp(() {
    repository = ProfileFixture();
    profiles = ProfileUseCases(
      repository,
      ProfileSessionScope(uid: 'owner', generation: 1),
    );
  });
  tearDown(() async {
    await profiles.close();
    await repository.updates.close();
  });

  test(
    'a conflict keeps the edit and requires refresh then an explicit save',
    () async {
      final original = snapshot(revision: 3);
      expect(
        profiles.stageDraft(
          original,
          displayName: '  Demo  ',
          theme: ProfileTheme.dark,
        ),
        isA<Success<ProfileDraft>>(),
      );
      repository.update = (_) async =>
          Failed(ProfileFailureReason.conflict.toFailure());
      expect(
        _reason(await profiles.saveDraft()),
        ProfileFailureReason.conflict,
      );
      expect(profiles.draft?.patch.displayName, 'Demo');
      expect(profiles.draft?.requiresRefresh, isTrue);
      expect(
        _reason(await profiles.saveDraft()),
        ProfileFailureReason.refreshRequired,
      );
      expect(repository.patches, hasLength(1));
      repository.read = () async => Success(snapshot(revision: 5));
      expect(await profiles.refreshDraft(), isA<Success<ProfileDraft>>());
      expect(profiles.draft?.patch.expectedRevision, 5);
      expect(profiles.draft?.patch.theme, ProfileTheme.dark);
      expect(repository.patches, hasLength(1));
      repository.update = null;
      expect(
        (await profiles.saveDraft() as Success<Profile>).value.revision,
        6,
      );
      expect(repository.patches.last.toJson(), {
        'expectedRevision': 5,
        'displayName': 'Demo',
        'theme': 'dark',
      });
      expect(profiles.draft, isNull);
    },
  );

  test('offline save and refresh failures preserve the draft', () async {
    profiles.stageDraft(snapshot(), theme: ProfileTheme.light);
    final offline = Failure(FailureCode.transient);
    repository.update = (_) async => Failed(offline);
    repository.read = () async => Failed(offline);
    expect(
      (await profiles.saveDraft() as Failed<Profile>).failure,
      same(offline),
    );
    expect(
      (await profiles.refreshDraft() as Failed<ProfileDraft>).failure,
      same(offline),
    );
    expect(profiles.draft?.patch.theme, ProfileTheme.light);
    expect(profiles.draft?.requiresRefresh, isTrue);
  });

  test(
    'invalid edits and foreign snapshots never reach the repository',
    () async {
      expect(
        profiles.stageDraft(snapshot(), displayName: ' '),
        isA<Failed<ProfileDraft>>(),
      );
      expect(
        _reason(
          profiles.stageDraft(
            snapshot(uid: 'other'),
            theme: ProfileTheme.system,
          ),
        ),
        ProfileFailureReason.ownerMismatch,
      );
      expect(await profiles.saveDraft(), isA<Failed<Profile>>());
      expect(repository.patches, isEmpty);
    },
  );

  test(
    'duplicate saves and a late success cannot affect a closed session',
    () async {
      profiles.stageDraft(snapshot(), theme: ProfileTheme.dark);
      final pending = Completer<Result<Profile>>();
      repository.update = (_) => pending.future;
      final first = profiles.saveDraft();
      expect(
        _reason(await profiles.saveDraft()),
        ProfileFailureReason.operationInProgress,
      );
      await profiles.close();
      expect(profiles.draft, isNull);
      pending.complete(Success(snapshot(revision: 1)));
      expect(_reason(await first), ProfileFailureReason.staleSession);
      expect(repository.patches, hasLength(1));
      expect(profiles.draft, isNull);
    },
  );
}

ProfileFailureReason? _reason<T>(Result<T> result) =>
    ProfileFailureReason.fromFailure((result as Failed<T>).failure);
