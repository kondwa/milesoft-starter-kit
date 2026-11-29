import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:milesoft_core/milesoft_core.dart';

import 'package:milesoft_profile/milesoft_profile.dart';

final class ProfileScreenState {
  const ProfileScreenState({
    this.profile,
    this.busy = false,
    this.saved = false,
    this.failure,
    this.requiresRefresh = false,
  });

  final Profile? profile;
  final bool busy;
  final bool saved;
  final Failure? failure;
  final bool requiresRefresh;
}

/// Own one Cubit per verified user scope.
final class ProfileCubit extends Cubit<ProfileScreenState> {
  ProfileCubit(this._profiles, {this.provisionMissingOnLoad = false})
    : super(const ProfileScreenState()) {
    unawaited(load());
  }

  final ProfileUseCases _profiles;
  final bool provisionMissingOnLoad;
  ProfileDraft? get draft => _profiles.draft;

  Future<void> load() => _run(() async {
    final result = await _profiles.get();
    if (provisionMissingOnLoad &&
        result is Success<Profile?> &&
        result.value == null) {
      return _profiles.ensure();
    }
    return result;
  });

  Future<void> recover() => _run(_profiles.ensure);

  Future<void> refresh() => _run(
    () async => (await _profiles.refreshDraft()).map((draft) => draft.base),
  );

  Future<void> save({String? displayName, ProfileTheme? theme}) async {
    final base = state.profile;
    if (isClosed || state.busy || state.requiresRefresh || base == null) return;
    final staged = _profiles.stageDraft(
      base,
      displayName: displayName,
      theme: theme,
    );
    if (staged case Failed<ProfileDraft>(:final failure)) {
      emit(ProfileScreenState(profile: base, failure: failure));
      return;
    }
    await _run(_profiles.saveDraft, saving: true);
  }

  void discard() {
    if (isClosed || state.busy) return;
    _profiles.discardDraft();
    emit(ProfileScreenState(profile: state.profile));
  }

  Future<void> _run(
    Future<Result<Profile?>> Function() action, {
    bool saving = false,
  }) async {
    if (isClosed || state.busy) return;
    final base = state.profile;
    emit(ProfileScreenState(profile: base, busy: true));
    try {
      final result = await action();
      if (isClosed) return;
      emit(switch (result) {
        Success<Profile?>(:final value) => ProfileScreenState(
          profile: value,
          saved: saving,
        ),
        Failed<Profile?>(:final failure) => ProfileScreenState(
          profile: base,
          failure: failure,
          requiresRefresh: draft?.requiresRefresh ?? false,
        ),
      });
    } catch (_) {
      if (!isClosed) {
        emit(
          ProfileScreenState(
            profile: base,
            requiresRefresh: draft?.requiresRefresh ?? false,
          ),
        );
      }
      rethrow;
    }
  }
}
