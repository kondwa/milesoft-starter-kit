import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_profile/src/presentation/profile_cubit.dart';
import 'package:milesoft_ui/milesoft_ui.dart';

final class ProfileScreenCopy {
  const ProfileScreenCopy({
    required this.title,
    required this.loading,
    required this.missing,
    required this.recover,
    required this.retry,
    required this.name,
    required this.theme,
    required this.light,
    required this.dark,
    required this.system,
    required this.save,
    required this.saved,
    required this.refresh,
    required this.cancel,
    required this.failure,
  });

  final String title, loading, missing, recover, retry, name, theme;
  final String light, dark, system, save, saved, refresh, cancel;
  final String Function(Failure) failure;
}

/// Edits display name and theme in the host's active verified profile scope.
final class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.cubit,
    required this.copy,
    required this.confirmDiscard,
    this.editLabel,
    this.closeEditorLabel,
  });

  final ProfileCubit cubit;
  final ProfileScreenCopy copy;
  final Future<bool> Function() confirmDiscard;
  final String? editLabel;
  final String? closeEditorLabel;

  @override
  Widget build(BuildContext context) => _ScopedProfileScreen(
    key: ObjectKey(cubit),
    cubit: cubit,
    copy: copy,
    confirmDiscard: confirmDiscard,
    editLabel: editLabel,
    closeEditorLabel: closeEditorLabel,
  );
}

final class _ScopedProfileScreen extends StatefulWidget {
  const _ScopedProfileScreen({
    super.key,
    required this.cubit,
    required this.copy,
    required this.confirmDiscard,
    this.editLabel,
    this.closeEditorLabel,
  });

  final ProfileCubit cubit;
  final ProfileScreenCopy copy;
  final Future<bool> Function() confirmDiscard;
  final String? editLabel;
  final String? closeEditorLabel;

  @override
  State<_ScopedProfileScreen> createState() => _ScopedProfileScreenState();
}

final class _ScopedProfileScreenState extends State<_ScopedProfileScreen> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  late final StreamSubscription<ProfileScreenState> _subscription;
  late ProfileScreenState _state;
  ThemeMode? _theme;
  bool _editing = false;
  bool _confirming = false;
  int _fieldVersion = 0;

  bool get _dirty {
    final profile = _state.profile;
    return profile != null &&
        (_name.text.trim() != profile.displayName ||
            _theme?.name != profile.theme.name);
  }

  @override
  void initState() {
    super.initState();
    _state = widget.cubit.state;
    _loadFields();
    _subscription = widget.cubit.stream.listen((state) {
      if (!mounted) return;
      final previous = _state.profile;
      setState(() {
        _state = state;
        if (state.saved) _editing = false;
        if (state.saved || state.profile != previous) {
          _loadFields();
        }
      });
      if (state.failure case final failure?
          when ProfileFailureReason.fromFailure(failure) ==
              ProfileFailureReason.invalidEdit) {
        _nameFocus.requestFocus();
      }
    });
  }

  void _loadFields() {
    final profile = _state.profile;
    final draft = widget.cubit.draft?.patch;
    _name.text = draft?.displayName ?? profile?.displayName ?? '';
    final theme = draft?.theme ?? profile?.theme;
    _theme = theme == null ? null : ThemeMode.values.byName(theme.name);
    _fieldVersion++;
  }

  Future<void> _discard({bool leave = false}) async {
    if (_confirming || _state.busy) return;
    _confirming = true;
    try {
      if (!await widget.confirmDiscard() || !mounted) return;
      widget.cubit.discard();
      setState(_loadFields);
      if (leave && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } finally {
      _confirming = false;
    }
  }

  void _save() {
    final profile = _state.profile;
    if (!_dirty || _state.busy || _state.requiresRefresh || profile == null) {
      return;
    }
    unawaited(
      widget.cubit.save(
        displayName: _name.text.trim() == profile.displayName
            ? null
            : _name.text,
        theme: _theme == null || _theme?.name == profile.theme.name
            ? null
            : ProfileTheme.values.byName(_theme!.name),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    final dirty = _dirty || widget.cubit.draft != null;
    return PopScope<Object?>(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && dirty) unawaited(_discard(leave: true));
      },
      child: Scaffold(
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
                    Semantics(
                      header: true,
                      child: Text(
                        copy.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    if (_state.profile == null)
                      _status(copy)
                    else if (widget.editLabel != null && !_editing)
                      _summary(context, _state.profile!)
                    else ...[
                      MileSoftTextField(
                        label: copy.name,
                        controller: _name,
                        focusNode: _nameFocus,
                        enabled: !_state.busy && !_state.requiresRefresh,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _save(),
                      ),
                      MileSoftDropdown<ThemeMode>(
                        key: ValueKey(_fieldVersion),
                        label: copy.theme,
                        initialValue: _theme,
                        enabled: !_state.busy && !_state.requiresRefresh,
                        options: [
                          (value: ThemeMode.light, label: copy.light),
                          (value: ThemeMode.dark, label: copy.dark),
                          (value: ThemeMode.system, label: copy.system),
                        ],
                        onChanged: (value) => setState(() => _theme = value),
                      ),
                      if (_state.failure case final failure?)
                        Semantics(
                          liveRegion: true,
                          child: Text(copy.failure(failure)),
                        ),
                      if (_state.saved && !dirty)
                        Semantics(liveRegion: true, child: Text(copy.saved)),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: MileSoftButton(
                          label: _state.requiresRefresh
                              ? copy.refresh
                              : copy.save,
                          loading: _state.busy,
                          loadingLabel: copy.loading,
                          onPressed: _state.busy
                              ? null
                              : _state.requiresRefresh
                              ? widget.cubit.refresh
                              : _dirty
                              ? _save
                              : null,
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: MileSoftButton(
                          label: copy.cancel,
                          variant: MileSoftButtonVariant.text,
                          onPressed: dirty && !_state.busy ? _discard : null,
                        ),
                      ),
                      if (widget.closeEditorLabel case final label?)
                        TextButton(
                          onPressed: dirty || _state.busy
                              ? null
                              : () => setState(() => _editing = false),
                          child: Text(label),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context, Profile profile) {
    final copy = widget.copy;
    final words = profile.displayName
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? ''
        : [words.first, if (words.length > 1) words.last]
              .map(
                (word) => String.fromCharCode(word.runes.first).toUpperCase(),
              )
              .join();
    final themeLabel = switch (profile.theme) {
      ProfileTheme.light => copy.light,
      ProfileTheme.dark => copy.dark,
      ProfileTheme.system => copy.system,
    };
    final theme = Theme.of(context);
    final avatarRadius = MediaQuery.textScalerOf(context)
        .scale(24)
        .clamp(24.0, 48.0)
        .toDouble();
    return Card(
      child: Padding(
        padding: EdgeInsets.all(MileSoftTokens.spacing.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: MileSoftTokens.spacing.medium,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: CircleAvatar(
                    radius: avatarRadius,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                    child: initials.isEmpty
                        ? const Icon(Icons.person_outline)
                        : Text(initials),
                  ),
                ),
                IconButton(
                  tooltip: widget.editLabel,
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: () => setState(() => _editing = true),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            if (profile.displayName.isNotEmpty)
              Text(profile.displayName, style: theme.textTheme.titleLarge),
            const Divider(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: MileSoftTokens.spacing.xSmall,
              children: [
                Text(copy.theme, style: theme.textTheme.labelLarge),
                Text(themeLabel, style: theme.textTheme.bodyLarge),
              ],
            ),
            if (_state.saved)
              Semantics(liveRegion: true, child: Text(copy.saved)),
          ],
        ),
      ),
    );
  }

  Widget _status(ProfileScreenCopy copy) {
    if (_state.busy) {
      return MileSoftStatusView(
        status: MileSoftStatus.loading,
        title: copy.loading,
      );
    }
    if (_state.failure case final failure?) {
      return MileSoftStatusView(
        status: MileSoftStatus.error,
        title: copy.failure(failure),
        action: (label: copy.retry, onPressed: widget.cubit.load),
      );
    }
    return MileSoftStatusView(
      status: MileSoftStatus.empty,
      title: copy.missing,
      action: (label: copy.recover, onPressed: widget.cubit.recover),
    );
  }
}
