part of 'ensure_profile.dart';

/// A user-scoped edit and the state of its confirmed base revision.
final class ProfileDraft {
  const ProfileDraft._(this.base, this.patch, {this.requiresRefresh = false});

  final Profile base;
  final ProfilePatch patch;
  final bool requiresRefresh;
}

final class _ProfileEditor {
  _ProfileEditor(this._profiles);

  final ProfileUseCases _profiles;
  ProfileDraft? draft;
  bool _busy = false;

  Result<ProfileDraft> stage(
    Profile base, {
    String? displayName,
    ProfileTheme? theme,
  }) {
    if (_profiles._closed) return _failed(ProfileFailureReason.staleSession);
    if (_busy) return _failed(ProfileFailureReason.operationInProgress);
    if (base.uid != _profiles.scope.uid) {
      return _failed(ProfileFailureReason.ownerMismatch);
    }
    final previous = draft;
    final requiresRefresh = previous?.requiresRefresh ?? false;
    try {
      final edit = ProfileDraft._(
        requiresRefresh ? previous!.base : base,
        ProfilePatch(
          expectedRevision: requiresRefresh
              ? previous!.patch.expectedRevision
              : base.revision,
          displayName: displayName,
          theme: theme,
        ),
        requiresRefresh: requiresRefresh,
      );
      draft = edit;
      return Success(edit);
    } on ArgumentError {
      return _failed(ProfileFailureReason.invalidEdit);
    }
  }

  Future<Result<ProfileDraft>> refresh() async {
    if (_profiles._closed) return _failed(ProfileFailureReason.staleSession);
    if (_busy) return _failed(ProfileFailureReason.operationInProgress);
    final edit = draft;
    if (edit == null) return _failed(ProfileFailureReason.missingDraft);
    _busy = true;
    try {
      final result = await _profiles.get();
      if (_profiles._closed) return _failed(ProfileFailureReason.staleSession);
      return switch (result) {
        Failed<Profile?>(:final failure) => Failed(failure),
        Success<Profile?>(value: null) => _failed(
          ProfileFailureReason.missingProfile,
        ),
        Success<Profile?>(value: final profile?)
            when profile.revision < edit.patch.expectedRevision =>
          _failed(ProfileFailureReason.refreshRequired),
        Success<Profile?>(value: final profile?) => Success(
          draft = ProfileDraft._(
            profile,
            ProfilePatch(
              expectedRevision: profile.revision,
              displayName: edit.patch.displayName,
              theme: edit.patch.theme,
            ),
          ),
        ),
      };
    } finally {
      _busy = false;
    }
  }

  Future<Result<Profile>> save() async {
    if (_profiles._closed) return _failed(ProfileFailureReason.staleSession);
    if (_busy) return _failed(ProfileFailureReason.operationInProgress);
    final edit = draft;
    if (edit == null) return _failed(ProfileFailureReason.missingDraft);
    if (edit.requiresRefresh) {
      return _failed(ProfileFailureReason.refreshRequired);
    }

    _busy = true;
    try {
      final result = _profiles._check(
        await _profiles._repository.save(_profiles.scope, edit.patch),
      );
      if (result case Failed<Profile>(:final failure)) {
        if (!_profiles._closed && failure.code == FailureCode.transient) {
          draft = ProfileDraft._(edit.base, edit.patch, requiresRefresh: true);
        }
        return result;
      }
      final confirmed = (result as Success<Profile>).value;
      if (confirmed.revision <= edit.patch.expectedRevision) {
        draft = ProfileDraft._(edit.base, edit.patch, requiresRefresh: true);
        return _failed(ProfileFailureReason.notConfirmed);
      }
      draft = null;
      return result;
    } finally {
      _busy = false;
    }
  }
}
