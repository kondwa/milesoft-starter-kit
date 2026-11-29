import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:showcase/identity/identity_environment.dart';
import 'package:showcase/main.dart';

void main() {
  test(
    'emulator mode refuses incomplete and foreign project configuration',
    () {
      expect(IdentityEnvironment.parse().isEmulator, isFalse);
      for (final project in ['', 'demo-other', 'production']) {
        expect(
          () => IdentityEnvironment.parse(mode: 'emulator', project: project),
          throwsArgumentError,
        );
      }
      expect(
        IdentityEnvironment.parse(
          mode: 'emulator',
          project: 'demo-milesoft-app-kit',
        ).isEmulator,
        isTrue,
      );
    },
  );

  testWidgets('sign-in footer stays reachable at 200 percent text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 560);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const ShowcaseApp(initialRoute: '/identity'));
    await tester.pumpAndSettle();

    for (final label in ['Create account', 'Reset password']) {
      final action = find.text(label);
      expect(
        tester.getTopLeft(action).dy,
        greaterThan(tester.getTopLeft(find.text('Sign in').last).dy),
      );
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('fake journey verifies, provisions, edits, resets and deletes', (
    tester,
  ) async {
    await tester.pumpWidget(const ShowcaseApp());
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> credentials([String email = 'showcase@example.test']) async {
      await tester.enterText(find.byType(EditableText).at(0), email);
      await tester.enterText(
        find.byType(EditableText).at(1),
        'milesoft-demo-only',
      );
      await tester.pump();
    }

    await tap('Identity and profile');
    expect(
      tester.getTopLeft(find.text('Create account')).dy,
      greaterThan(tester.getTopLeft(find.text('Sign in').last).dy),
    );
    await tap('Create account');
    await credentials();
    await tap('Register');
    expect(find.text('Verify your email'), findsOneWidget);
    await tap('Simulate email verification');
    expect(find.text('Recover profile'), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    final edit = find.byTooltip('Edit profile');
    final avatar = find.byType(CircleAvatar);
    expect(tester.getCenter(edit).dx, greaterThan(tester.getCenter(avatar).dx));
    expect(
      tester.getTopLeft(edit).dy,
      closeTo(tester.getTopLeft(avatar).dy, 1),
    );
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Save profile'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Showcase user');
    await tester.pump();
    await tap('System');
    await tap('Dark');
    await tap('Save profile');
    expect(find.text('Profile saved'), findsOneWidget);
    expect(find.text('SU'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await tap('Sign out');
    expect(find.text('Sign in'), findsWidgets);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    await tap('Create account');
    await credentials('second@example.test');
    await tap('Register');
    await tap('Simulate email verification');
    expect(find.text('Showcase user'), findsNothing);
    await tap('Sign out');
    await tap('Reset password');
    await tester.enterText(find.byType(EditableText), 'showcase@example.test');
    await tap('Send reset instructions');
    expect(
      find.text('Check your inbox for reset instructions.'),
      findsOneWidget,
    );
    await tap('Back');
    await credentials();
    await tap('Sign in');
    expect(find.text('Showcase user'), findsOneWidget);
    await tap('Delete account');
    await tap('Confirm deletion');
    await tester.enterText(find.byType(EditableText), 'milesoft-demo-only');
    await tap('Confirm sign-in');
    expect(find.text('Deletion pending'), findsOneWidget);
    await tap('Check deletion status');
    expect(find.text('Deletion complete'), findsOneWidget);
    expect(find.text('Showcase user'), findsNothing);
    await tap('Back to sign-in');
    await credentials();
    await tap('Sign in');
    expect(
      find.text('The request failed. Check your details and try again.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'an exact protected link requires sign-in and unsafe links return home',
    (tester) async {
      await tester.pumpWidget(
        const ShowcaseApp(initialRoute: '/identity/profile'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Save profile'), findsNothing);
      await tester.pumpWidget(
        const ShowcaseApp(
          key: ValueKey('unsafe'),
          initialRoute: '/identity/profile?return=https://example.test',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('MileSoft Starter Kit'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);
    },
  );
}
