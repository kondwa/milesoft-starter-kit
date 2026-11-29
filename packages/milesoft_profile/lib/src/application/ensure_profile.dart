import 'dart:async';

import 'package:milesoft_core/milesoft_core.dart';

import 'package:milesoft_profile/src/domain/profile.dart';
import 'package:milesoft_profile/src/domain/profile_repository.dart';

part 'update_profile.dart';

/// Stable profile failure reasons carried by the existing core failure type.
enum ProfileFailureReason {
  conflict('conflict', FailureCode.transient),
  staleSession('stale_session', FailureCode.authorization),
  ownerMismatch('owner_mismatch', FailureCode.authorization),
  refreshRequired('refresh_required', FailureCode.transient),
  notConfirmed('not_confirmed', FailureCode.transient),
  missingProfile('missing_profile', FailureCode.transient),
  operationInProgress('operation_in_progress', FailureCode.transient),
  invalidEdit('invalid_edit', FailureCode.validation),
  missingDraft('missing_draft', FailureCode.validation);

  const ProfileFailureReason(this.code, this.category);

  final String code;
  final FailureCode category;
  static const _issueKey = 'profile';

  Failure toFailure() => Failure(
    category,
    fieldIssues: [ValidationIssue(fieldKey: _issueKey, code: code)],
  );

  static ProfileFailureReason? fromFailure(Failure failure) {
    for (final reason in values) {
      if (reason.category == failure.code &&
          failure.fieldIssues.any(
            (issue) => issue.fieldKey == _issueKey && issue.code == reason.code,
          )) {
        return reason;
      }
    }
    return null;
  }
}

/// Profile workflows for one verified, active host session.
///
/// Use one instance per session generation. Close on sign-out, account
/// switch or accepted deletion before exposing any new session's profile.
final class ProfileUseCases {
  ProfileUseCases(this._repository, this.scope);

  final ProfileRepository _repository;
  final ProfileSessionScope scope;
  final _stopObservers = <Future<void> Function()>{};
  late final _editor = _ProfileEditor(this);
  Future<Result<Profile>>? _pendingEnsure;
  Future<void>? _closing;
  bool _closed = false;

  /// Shares overlapping provisioning calls. A new attempt can retry failure.
  Future<Result<Profile>> ensure() {
    if (_closed) {
      return Future.value(_failed(ProfileFailureReason.staleSession));
    }
    return _pendingEnsure ??= Future.sync(() => _repository.ensure(scope))
        .then(_check<Profile>)
        .whenComplete(() {
          _pendingEnsure = null;
        });
  }

  Future<Result<Profile?>> get() async {
    if (_closed) return _failed(ProfileFailureReason.staleSession);
    return _check(await _repository.get(scope));
  }

  /// Starts an observation that ends when the caller cancels or scope closes.
  Stream<Result<Profile?>> watch() => Stream.multi((observer) {
    if (_closed) {
      observer.add(_failed(ProfileFailureReason.staleSession));
      unawaited(observer.close());
      return;
    }
    final upstream = _repository
        .watch(scope)
        .listen(
          (result) {
            if (!_closed) observer.add(_check(result));
          },
          onError: (Object error, StackTrace stack) {
            if (!_closed) observer.addError(error, stack);
          },
          onDone: observer.close,
        );

    Future<void> stop() async {
      try {
        await upstream.cancel();
      } finally {
        unawaited(observer.close());
      }
    }

    _stopObservers.add(stop);
    observer.onCancel = () {
      _stopObservers.remove(stop);
      return upstream.cancel();
    };
  });

  ProfileDraft? get draft => _editor.draft;

  Result<ProfileDraft> stageDraft(
    Profile base, {
    String? displayName,
    ProfileTheme? theme,
  }) => _editor.stage(base, displayName: displayName, theme: theme);

  void discardDraft() {
    if (!_editor._busy) _editor.draft = null;
  }

  Future<Result<ProfileDraft>> refreshDraft() => _editor.refresh();

  Future<Result<Profile>> saveDraft() => _editor.save();

  /// Clears the draft, stops observations and invalidates outstanding results.
  Future<void> close() {
    if (_closing case final closing?) return closing;
    _closed = true;
    _editor.draft = null;
    final observers = _stopObservers.toList();
    _stopObservers.clear();
    return _closing = Future.wait([for (final stop in observers) stop()]);
  }

  Result<T> _check<T extends Profile?>(Result<T> result) {
    if (_closed) return _failed(ProfileFailureReason.staleSession);
    if (result case Success<T>(value: final profile?)
        when profile.uid != scope.uid) {
      return _failed(ProfileFailureReason.ownerMismatch);
    }
    return result;
  }
}

Failed<T> _failed<T>(ProfileFailureReason reason) => Failed(reason.toFailure());
