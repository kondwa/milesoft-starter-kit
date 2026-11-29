import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_profile/milesoft_profile_presentation.dart';
import 'package:milesoft_ui/milesoft_ui.dart';

import 'support/profile_fixture.dart';

const copy = ProfileScreenCopy(
  title: 'Profile',
  loading: 'Loading profile',
  missing: 'Profile missing',
  recover: 'Create profile',
  retry: 'Retry',
  name: 'Display name',
  theme: 'Theme',
  light: 'Light',
  dark: 'Dark',
  system: 'System',
  save: 'Save',
  saved: 'Saved',
  refresh: 'Refresh before retry',
  cancel: 'Cancel editing',
  failure: failureCopy,
);

String failureCopy(Failure failure) => 'Could not save or load';

ProfileUseCases scope(ProfileFixture repo, String uid, int generation) =>
    ProfileUseCases(
      repo,
      ProfileSessionScope(uid: uid, generation: generation),
    );

Future<void> mount(
  WidgetTester tester,
  ProfileCubit cubit, {
  Brightness brightness = Brightness.light,
  double scale = 1,
  Future<bool> Function()? confirmDiscard,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: MileSoftTheme.build(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: ProfileScreen(
          cubit: cubit,
          copy: copy,
          confirmDiscard: confirmDiscard ?? () async => true,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('automatic provisioning retries a transient failure', (
    tester,
  ) async {
    final repo = ProfileFixture();
    repo.read = () async => const Success(null);
    repo.provision = () async => Failed(Failure(FailureCode.transient));
    final profiles = scope(repo, 'owner', 1);
    final cubit = ProfileCubit(profiles, provisionMissingOnLoad: true);
    addTearDown(cubit.close);
    addTearDown(profiles.close);
    await mount(tester, cubit);
    expect(repo.ensureCalls, 1);
    expect(find.text(copy.retry), findsOneWidget);
    repo.provision = () async => Success(snapshot());
    await tester.tap(find.text(copy.retry));
    await tester.pumpAndSettle();
    expect(repo.ensureCalls, 2);
    expect(find.byType(EditableText), findsOneWidget);
  });

  testWidgets('missing profile recovery loads editable fields', (tester) async {
    final repo = ProfileFixture()..read = () async => const Success(null);
    final profiles = scope(repo, 'owner', 1);
    final cubit = ProfileCubit(profiles);
    addTearDown(cubit.close);
    addTearDown(profiles.close);
    await mount(tester, cubit);
    expect(find.text(copy.missing), findsOneWidget);
    await tester.tap(find.text(copy.recover));
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsOneWidget);
    expect(repo.ensureCalls, 1);
  });

  testWidgets(
    'conflicting edits keep the draft and require refresh and confirmed save',
    (tester) async {
      final repo = ProfileFixture()
        ..update = (_) async =>
            Failed(ProfileFailureReason.conflict.toFailure());
      final profiles = scope(repo, 'owner', 1);
      final cubit = ProfileCubit(profiles);
      addTearDown(cubit.close);
      addTearDown(profiles.close);
      await mount(tester, cubit);
      await tester.enterText(find.byType(EditableText), 'Pending name');
      await tester.pump();
      await tester.tap(find.text(copy.save));
      await tester.pumpAndSettle();
      expect(find.text(copy.saved), findsNothing);
      expect(find.text('Pending name'), findsOneWidget);
      repo.read = () async => Success(
        Profile.fromJson({...snapshot(revision: 4).toJson(), 'theme': 'dark'}),
      );
      repo.update = (_) async => Success(snapshot(revision: 4));
      await tester.tap(find.text(copy.refresh));
      await tester.pumpAndSettle();
      expect(repo.patches, hasLength(1));
      await tester.tap(find.text(copy.save));
      await tester.pumpAndSettle();
      expect(repo.patches.last.expectedRevision, 4);
      expect(repo.patches.last.theme, isNull);
      expect(find.text(copy.saved), findsNothing);
      expect(find.text('Pending name'), findsOneWidget);
    },
  );

  testWidgets('scope changes clear the form and ignore late saves', (
    tester,
  ) async {
    final repo = ProfileFixture();
    final oldScope = scope(repo, 'owner', 1);
    final old = ProfileCubit(oldScope);
    final newRepo = ProfileFixture()
      ..read = () async => Success(
        Profile.fromJson({
          ...snapshot(uid: 'other').toJson(),
          'displayName': 'New account name',
        }),
      );
    final newScope = scope(newRepo, 'other', 2);
    final next = ProfileCubit(newScope);
    addTearDown(old.close);
    addTearDown(next.close);
    addTearDown(oldScope.close);
    addTearDown(newScope.close);
    await mount(tester, old);
    await tester.enterText(find.byType(EditableText), 'Old account name');
    await tester.pump();
    final pending = Completer<Result<Profile>>();
    repo.update = (_) => pending.future;
    await tester.tap(find.text(copy.save));
    await tester.pump();
    expect(repo.patches, hasLength(1));
    await mount(tester, next);
    pending.complete(Success(snapshot(revision: 1)));
    await tester.pumpAndSettle();
    expect(find.text('Old account name'), findsNothing);
    expect(find.text('New account name'), findsOneWidget);
    expect(find.text(copy.saved), findsNothing);
  });

  testWidgets('offline save preserves the name until recovery', (tester) async {
    final repo = ProfileFixture()
      ..update = (_) async => Failed(Failure(FailureCode.transient));
    final profiles = scope(repo, 'owner', 1);
    final cubit = ProfileCubit(profiles);
    addTearDown(cubit.close);
    addTearDown(profiles.close);
    await mount(tester, cubit);
    await tester.enterText(find.byType(EditableText), 'Offline edit');
    await tester.pump();
    await tester.tap(find.text(copy.save));
    await tester.pumpAndSettle();
    expect(find.text(copy.saved), findsNothing);
    expect(find.text('Offline edit'), findsOneWidget);
    expect(find.text(copy.refresh), findsOneWidget);
  });

  testWidgets('discard confirmation preserves or resets unsaved fields', (
    tester,
  ) async {
    final profiles = scope(ProfileFixture(), 'owner', 1);
    final cubit = ProfileCubit(profiles);
    addTearDown(cubit.close);
    addTearDown(profiles.close);
    var allow = false;
    await mount(tester, cubit, confirmDiscard: () async => allow);
    await tester.enterText(find.byType(EditableText), 'Unsaved');
    await tester.pump();
    await tester.tap(find.text(copy.cancel));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved'), findsOneWidget);
    allow = true;
    await tester.tap(find.text(copy.cancel));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved'), findsNothing);
  });

  testWidgets(
    'validation blocks blank edits and confirmed preferences render',
    (tester) async {
      final repo = ProfileFixture();
      repo.read = () async => Success(
        Profile(
          uid: 'owner',
          displayName: 'Existing',
          theme: ProfileTheme.system,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
          revision: 0,
        ),
      );
      repo.update = (patch) async => Success(
        Profile(
          uid: 'owner',
          displayName: patch.displayName ?? 'Existing',
          theme: patch.theme ?? ProfileTheme.system,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026, 1, 2),
          revision: 1,
        ),
      );
      final profiles = scope(repo, 'owner', 1);
      final cubit = ProfileCubit(profiles);
      addTearDown(cubit.close);
      addTearDown(profiles.close);
      await mount(tester, cubit);
      final field = find.byType(EditableText);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(field, ' ');
      await tester.pump();
      await tester.tap(find.text(copy.save));
      await tester.pumpAndSettle();
      expect(repo.patches, isEmpty);
      expect(find.text('Could not save or load'), findsOneWidget);
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(field, 'Updated');
      await tester.pump();
      await tester.tap(find.text(copy.system));
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.dark).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(copy.save));
      await tester.pumpAndSettle();
      expect(repo.patches.single.theme, ProfileTheme.dark);
      expect(find.text('Updated'), findsOneWidget);
      expect(find.text(copy.saved), findsOneWidget);
    },
  );

  for (final (width, height, scale) in [
    (320.0, 640.0, 1.0),
    (320.0, 640.0, 2.0),
    (1280.0, 800.0, 1.0),
    (1280.0, 800.0, 2.0),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$width at ${scale}x keeps accessible controls in ${brightness.name}',
        (tester) async {
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final profiles = scope(ProfileFixture(), 'owner', 1);
          final cubit = ProfileCubit(profiles);
          addTearDown(cubit.close);
          addTearDown(profiles.close);
          await mount(tester, cubit, brightness: brightness, scale: scale);
          await tester.enterText(find.byType(EditableText), 'New name');
          await tester.pump();
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(copy.save));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        },
      );
    }
  }
}
