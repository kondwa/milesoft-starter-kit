import 'package:bloc/bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_ui/milesoft_ui.dart';

final class AccountDeletionState {
  const AccountDeletionState({this.status, this.failure, this.busy = false});

  final DeletionStatus? status;
  final Failure? failure;
  final bool busy;
}

/// Keep the accepted Cubit available for status after clearing the session.
final class AccountDeletionCubit extends Cubit<AccountDeletionState> {
  AccountDeletionCubit(
    this._repository,
    this._scope, {
    required this.onAccepted,
  }) : super(const AccountDeletionState());

  final AccountDeletionRepository _repository;
  final ProfileSessionScope _scope;
  final Future<void> Function() onAccepted;
  DeletionReceipt? _receipt;

  Future<void> submit(Future<Result<void>> Function() authenticate) async {
    if (isClosed || state.busy || _receipt != null) return;
    emit(const AccountDeletionState(busy: true));
    try {
      final reauth = await authenticate();
      if (isClosed) return;
      if (reauth case Failed<void>(:final failure)) {
        emit(AccountDeletionState(failure: failure));
        return;
      }
      final accepted = await _repository.request(_scope);
      if (isClosed) return;
      switch (accepted) {
        case Failed<DeletionReceipt>(:final failure):
          emit(AccountDeletionState(failure: failure));
        case Success<DeletionReceipt>(:final value):
          _receipt = value;
          emit(
            const AccountDeletionState(
              status: DeletionStatus.pending,
              busy: true,
            ),
          );
          await onAccepted();
      }
    } finally {
      if (!isClosed && state.busy) {
        emit(AccountDeletionState(status: state.status));
      }
    }
  }

  Future<void> refresh() async {
    final receipt = _receipt;
    if (isClosed ||
        state.busy ||
        receipt == null ||
        state.status == DeletionStatus.complete) {
      return;
    }
    final status = state.status;
    emit(AccountDeletionState(status: status, busy: true));
    try {
      final result = await _repository.status(receipt);
      if (isClosed) return;
      emit(switch (result) {
        Success<DeletionStatus>(:final value) => AccountDeletionState(
          status: value,
        ),
        Failed<DeletionStatus>(:final failure) => AccountDeletionState(
          status: status,
          failure: failure,
        ),
      });
    } finally {
      if (!isClosed && state.busy) emit(AccountDeletionState(status: status));
    }
  }

  @override
  Future<void> close() {
    _receipt = null;
    return super.close();
  }
}

final class AccountDeletionScreen extends StatelessWidget {
  const AccountDeletionScreen({
    super.key,
    required this.cubit,
    required this.authenticate,
    required this.title,
    required this.consequences,
    required this.subscriptionNotice,
    required this.confirmLabel,
    required this.pendingLabel,
    required this.completeLabel,
    required this.refreshLabel,
    required this.busyLabel,
    required this.failureText,
  });

  final AccountDeletionCubit cubit;
  final Future<Result<void>> Function() authenticate;
  final String title, consequences, subscriptionNotice, confirmLabel;
  final String pendingLabel, completeLabel, refreshLabel, busyLabel;
  final String Function(Failure) failureText;

  @override
  Widget build(BuildContext context) => StreamBuilder<AccountDeletionState>(
    key: ObjectKey(cubit),
    stream: cubit.stream,
    initialData: cubit.state,
    builder: (context, snapshot) {
      final state = snapshot.data ?? cubit.state;
      final status = state.status;
      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(MileSoftTokens.spacing.large),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: MileSoftTokens.spacing.medium,
                  children: [
                    if (status == null) ...[
                      Text(consequences),
                      Text(subscriptionNotice),
                    ] else
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          status == DeletionStatus.pending
                              ? pendingLabel
                              : completeLabel,
                        ),
                      ),
                    if (state.failure case final failure?)
                      Semantics(
                        liveRegion: true,
                        child: Text(failureText(failure)),
                      ),
                    if (status != DeletionStatus.complete)
                      MileSoftButton(
                        label: status == null ? confirmLabel : refreshLabel,
                        loading: state.busy,
                        loadingLabel: busyLabel,
                        onPressed: state.busy
                            ? null
                            : status == null
                            ? () => cubit.submit(authenticate)
                            : cubit.refresh,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
