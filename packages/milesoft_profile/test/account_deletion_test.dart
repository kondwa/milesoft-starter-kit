import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_profile/milesoft_profile_presentation.dart';

final class _Repository implements AccountDeletionRepository {
  int requests = 0;

  @override
  Future<Result<DeletionReceipt>> request(ProfileSessionScope scope) async {
    requests++;
    return Success(DeletionReceipt('opaque'));
  }

  @override
  Future<Result<DeletionStatus>> status(DeletionReceipt receipt) async =>
      const Success(DeletionStatus.complete);
}

void main() {
  testWidgets(
    'confirmation explains subscriptions and keeps status after acceptance',
    (tester) async {
      final repository = _Repository();
      final cubit = AccountDeletionCubit(
        repository,
        ProfileSessionScope(uid: 'owner', generation: 1),
        onAccepted: () async {},
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          home: AccountDeletionScreen(
            cubit: cubit,
            authenticate: () async => const Success(null),
            title: 'Delete account',
            consequences: 'Your account data will be erased.',
            subscriptionNotice: 'Cancel store subscriptions separately.',
            confirmLabel: 'Confirm deletion',
            pendingLabel: 'Deletion pending',
            completeLabel: 'Deletion complete',
            refreshLabel: 'Check status',
            busyLabel: 'Please wait',
            failureText: (_) => 'Try again',
          ),
        ),
      );
      expect(
        find.text('Cancel store subscriptions separately.'),
        findsOneWidget,
      );
      expect(repository.requests, 0);
      await tester.tap(find.text('Confirm deletion'));
      await tester.pumpAndSettle();
      expect(find.text('Deletion pending'), findsOneWidget);
      expect(find.text('Confirm deletion'), findsNothing);
      await tester.tap(find.text('Check status'));
      await tester.pumpAndSettle();
      expect(find.text('Deletion complete'), findsOneWidget);
      expect(repository.requests, 1);
    },
  );

  test(
    'failed confirmation leaves the account intact; acceptance retains status',
    () async {
      final repository = _Repository();
      var accepted = 0;
      final cubit = AccountDeletionCubit(
        repository,
        ProfileSessionScope(uid: 'owner', generation: 1),
        onAccepted: () async {
          accepted++;
        },
      );
      addTearDown(cubit.close);
      await cubit.submit(
        () async => Failed(Failure(FailureCode.authorization)),
      );
      expect(repository.requests, 0);
      expect(accepted, 0);
      await cubit.submit(() async => const Success(null));
      expect(repository.requests, 1);
      expect(accepted, 1);
      await cubit.refresh();
      expect(cubit.state.status, DeletionStatus.complete);
    },
  );
}
