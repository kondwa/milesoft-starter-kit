import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/milesoft_auth_presentation.dart';
import 'package:milesoft_auth/testing.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_ui/milesoft_ui.dart';

void main() {
  late FakeAuthRepository repository;
  late AuthSessionCubit session;
  late AuthFormCubit form;

  setUp(() {
    repository = FakeAuthRepository(clock: const SystemClock());
    session = AuthSessionCubit(
      AuthUseCases(
        repository,
        clock: const SystemClock(),
        verificationCooldown: const Duration(seconds: 1),
      ),
    );
    form = AuthFormCubit(session);
  });

  tearDown(() async {
    await form.close();
    await session.close();
    await repository.dispose();
  });

  testWidgets(
    'sign-in validates, focuses, supports autofill and hides passwords',
    (tester) async {
      final received = <(String, String)>[];
      await _mount(
        tester,
        AuthCredentialsScreen.signIn(
          form: form,
          copy: _copy,
          fields: _fields,
          onSubmit: (email, password) async {
            received.add((email, password));
            return Failed(AuthFailureReason.invalidCredentials.toFailure());
          },
        ),
      );
      final email = find.byType(EditableText).at(0);
      final password = find.byType(EditableText).at(1);
      await tester.tap(find.text(_copy.submit));
      await tester.pumpAndSettle();
      expect(find.text(_fields.emailRequired), findsOneWidget);
      expect(tester.widget<EditableText>(email).focusNode.hasFocus, isTrue);
      expect(
        find.bySemanticsLabel(RegExp(_fields.emailRequired)),
        findsWidgets,
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).first).autofillHints,
        [AutofillHints.username],
      );
      expect(tester.widget<EditableText>(password).obscureText, isTrue);
      await tester.enterText(email, 'demo@example.test');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(password).focusNode.hasFocus, isTrue);
      await tester.enterText(password, 'demo password');
      await tester.tap(find.byTooltip(_fields.showPassword));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(password).obscureText, isFalse);
      await tester.tap(find.text(_copy.submit));
      await tester.pumpAndSettle();
      expect(received, [('demo@example.test', 'demo password')]);
      expect(find.text('Try again safely'), findsOneWidget);
      expect(tester.widget<EditableText>(password).controller.text, isEmpty);
    },
  );

  testWidgets(
    'registration uses new-password autofill and keeps one request in flight',
    (tester) async {
      final pending = Completer<Result<AuthIdentity>>();
      var submissions = 0;
      var cancellations = 0;
      await _mount(
        tester,
        AuthCredentialsScreen.registration(
          form: form,
          copy: _copy,
          fields: _fields,
          cancel: (label: 'Go back', onPressed: () => cancellations++),
          onSubmit: (_, _) {
            submissions++;
            return pending.future;
          },
        ),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).last).autofillHints,
        [AutofillHints.newPassword],
      );
      await tester.enterText(
        find.byType(EditableText).first,
        'demo@example.test',
      );
      await tester.enterText(find.byType(EditableText).last, 'synthetic');
      await tester.tap(find.text(_copy.submit));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp(_copy.loading)), findsWidgets);
      await tester.tap(find.text(_copy.submit));
      await tester.tap(find.text('Go back'));
      pending.complete(Failed(AuthFailureReason.cancelled.toFailure()));
      await tester.pumpAndSettle();
      expect(submissions, 1);
      expect(cancellations, 1);
      expect(find.text('Try again safely'), findsNothing);
    },
  );

  testWidgets(
    'password reset and reauthentication collect only their required inputs',
    (tester) async {
      String? submitted;
      await _mount(
        tester,
        AuthCredentialsScreen.passwordReset(
          form: form,
          copy: _copy,
          fields: _fields,
          onSubmit: (email) async {
            submitted = email;
            return const Success<void>(null);
          },
        ),
      );
      expect(find.byType(EditableText), findsOneWidget);
      await tester.enterText(find.byType(EditableText), 'reset@example.test');
      await tester.tap(find.text(_copy.submit));
      await tester.pumpAndSettle();
      expect(submitted, 'reset@example.test');
      expect(find.text(_copy.success), findsOneWidget);

      await _mount(
        tester,
        AuthCredentialsScreen.reauthentication(
          form: form,
          copy: _copy,
          fields: _fields,
          onSubmit: (password) async {
            submitted = password;
            return const Success<void>(null);
          },
        ),
      );
      expect(find.byType(EditableText), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isTrue,
      );
      await tester.enterText(find.byType(EditableText), 'reauth-only');
      await tester.tap(find.text(_copy.submit));
      await tester.pumpAndSettle();
      expect(submitted, 'reauth-only');
    },
  );

  testWidgets(
    'verification and optional provider actions dispatch independently',
    (tester) async {
      var resend = 0;
      var refresh = 0;
      await _mount(
        tester,
        AuthVerificationScreen(
          form: form,
          copy: _copy,
          refreshLabel: 'Check status',
          refreshSuccess: 'Checked',
          onResend: () async {
            resend++;
            return const Success<void>(null);
          },
          onRefresh: () async {
            refresh++;
            return const Success<void>(null);
          },
        ),
      );
      await tester.tap(find.text(_copy.submit));
      await tester.pumpAndSettle();
      expect(find.text(_copy.success), findsOneWidget);
      await tester.tap(find.text('Check status'));
      await tester.pumpAndSettle();
      expect(find.text('Checked'), findsOneWidget);
      expect((resend, refresh), (1, 1));

      var providerCalls = 0;
      await _mount(
        tester,
        AuthCredentialsScreen.signIn(
          form: form,
          copy: _copy,
          fields: _fields,
          onSubmit: (_, _) async =>
              throw StateError('unexpected password request'),
          provider: (
            label: 'Provider sign-in',
            onPressed: () async {
              providerCalls++;
              return Failed(AuthFailureReason.cancelled.toFailure());
            },
          ),
        ),
      );
      await tester.tap(find.text('Provider sign-in'));
      await tester.pumpAndSettle();
      expect(providerCalls, 1);
    },
  );

  testWidgets('mounted forms clear typed input on sign-out', (tester) async {
    await _mount(
      tester,
      AuthCredentialsScreen.signIn(
        form: form,
        copy: _copy,
        fields: _fields,
        onSubmit: (_, _) async => throw StateError('unexpected sign-in'),
      ),
    );
    final email = find.byType(EditableText).first;
    final password = find.byType(EditableText).last;
    await tester.enterText(email, 'old@example.test');
    await tester.enterText(password, 'synthetic');
    await tester.tap(find.byTooltip(_fields.showPassword));
    await tester.pumpAndSettle();
    await session.signOut();
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(email).controller.text, isEmpty);
    expect(tester.widget<EditableText>(password).controller.text, isEmpty);
    expect(tester.widget<EditableText>(password).obscureText, isTrue);
  });

  for (final (width, height, scale) in [
    (320.0, 640.0, 1.0),
    (320.0, 640.0, 2.0),
    (1280.0, 800.0, 1.0),
    (1280.0, 800.0, 2.0),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$width at ${scale}x retains accessible actions in ${brightness.name}',
        (tester) async {
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await _mount(
            tester,
            AuthCredentialsScreen.registration(
              form: form,
              copy: _copy,
              fields: _fields,
              cancel: (label: 'Leave registration', onPressed: () {}),
              onSubmit: (_, _) async =>
                  Failed(AuthFailureReason.cancelled.toFailure()),
            ),
            brightness: brightness,
            scale: scale,
          );
          await tester.ensureVisible(find.text(_copy.submit));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.bySemanticsLabel(_copy.title), findsOneWidget);
          expect(
            tester
                .getSize(find.widgetWithText(FilledButton, _copy.submit))
                .height,
            greaterThanOrEqualTo(48),
          );
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        },
      );
    }
  }
}

Future<void> _mount(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: MileSoftTheme.build(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData.fromView(tester.view)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _fields = AuthCredentialFieldsCopy(
  email: 'Email address',
  password: 'Password',
  emailRequired: 'Enter your email address',
  passwordRequired: 'Enter your password',
  showPassword: 'Show password',
  hidePassword: 'Hide password',
);

String _failureCopy(Failure failure) => 'Try again safely';

const _copy = AuthScreenCopy(
  title: 'Account access',
  submit: 'Continue',
  loading: 'Please wait',
  success: 'Request complete',
  failure: _failureCopy,
);
