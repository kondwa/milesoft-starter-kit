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
    'concurrent provisioning shares one call and a failed attempt is retryable',
    () async {
      final pending = Completer<Result<Profile>>();
      repository.provision = () => pending.future;
      final first = profiles.ensure();
      final second = profiles.ensure();
      final offline = Failed<Profile>(Failure(FailureCode.transient));
      pending.complete(offline);
      expect(await first, same(offline));
      expect(await second, same(offline));
      expect(repository.ensureCalls, 1);
      repository.provision = null;
      expect((await profiles.ensure() as Success<Profile>).value.uid, 'owner');
      expect(repository.ensureCalls, 2);
    },
  );

  test('get preserves missing data and rejects a different UID', () async {
    repository.read = () async => const Success(null);
    expect((await profiles.get() as Success<Profile?>).value, isNull);
    repository.read = () async => Success(snapshot(uid: 'other'));
    final invalid = await profiles.get() as Failed<Profile?>;
    expect(
      ProfileFailureReason.fromFailure(invalid.failure),
      ProfileFailureReason.ownerMismatch,
    );
  });

  test(
    'scope close rejects late provisioning and releases observations',
    () async {
      final pending = Completer<Result<Profile>>();
      repository.provision = () => pending.future;
      final provisioning = profiles.ensure();
      final observer = StreamIterator(profiles.watch());
      final first = observer.moveNext();
      repository.updates.add(Success(snapshot()));
      expect(await first, isTrue);
      expect((observer.current as Success<Profile?>).value?.uid, 'owner');
      final done = observer.moveNext();
      await profiles.close();
      expect(await done, isFalse);
      expect(repository.updates.hasListener, isFalse);
      pending.complete(Success(snapshot()));
      final rejected = await provisioning as Failed<Profile>;
      expect(
        ProfileFailureReason.fromFailure(rejected.failure),
        ProfileFailureReason.staleSession,
      );
      expect(await profiles.get(), isA<Failed<Profile?>>());
      expect(repository.readCalls, 0);
    },
  );
}
