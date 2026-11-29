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

  testWidgets('fake journey verifies, recovers, edits, resets and deletes', (
    tester,
  ) async {
    await tester.pumpWidget(const ShowcaseApp());
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label).hitTestable().last;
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
    await tap('Create account');
    await credentials();
    await tap('Register');
    expect(find.text('Verify your email'), findsOneWidget);
    await tap('Simulate email verification');
    await tap('Recover profile');
    await tester.enterText(find.byType(EditableText), 'Showcase user');
    await tester.pump();
    await tap('Save profile');
    expect(find.text('Profile saved'), findsOneWidget);
    await tap('Sign out');
    expect(find.text('Sign in'), findsWidgets);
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
