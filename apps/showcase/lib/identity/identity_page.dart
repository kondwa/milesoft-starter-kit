import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/milesoft_auth_presentation.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_profile/milesoft_profile.dart';
import 'package:milesoft_profile/milesoft_profile_presentation.dart';
import 'package:showcase/identity/identity_services.dart';
import 'package:showcase/l10n/app_localizations.dart';
import 'package:url_launcher/url_launcher.dart';

enum _Entry { signIn, register, reset }

final identityRoutes = AuthRoutePolicy(const [
  '/',
  '/identity',
  '/identity/profile',
]);

final class IdentityPage extends StatefulWidget {
  const IdentityPage({
    super.key,
    required this.services,
    required this.onProfileTheme,
  });

  final IdentityServices services;
  final ValueChanged<ThemeMode?> onProfileTheme;

  @override
  State<IdentityPage> createState() => _IdentityPageState();
}

final class _IdentityPageState extends State<IdentityPage> {
  IdentityServices get _services => widget.services;
  late final StreamSubscription<AuthSessionState> _session;
  late AuthFormCubit _form;
  _Entry _entry = _Entry.signIn;
  ProfileSessionScope? _scope;
  ProfileUseCases? _profiles;
  ProfileCubit? _profile;
  StreamSubscription<ProfileScreenState>? _profileTheme;
  AccountDeletionCubit? _deletion;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _form = AuthFormCubit(_services.session);
    _setScope();
    _session = _services.session.stream.listen((_) {
      if (mounted) setState(_setScope);
    });
  }

  void _setScope() {
    final scope = _services.scope;
    if (scope == _scope) return;
    if (_scope != null) widget.onProfileTheme(null);
    _clearProfile();
    final deletion = _deletion;
    if (deletion != null && (scope != null || deletion.state.status == null)) {
      unawaited(deletion.close());
      _deletion = null;
    }
    _scope = scope;
    if (scope != null) {
      final profiles = _profiles = ProfileUseCases(_services.profiles, scope);
      final profile = _profile = ProfileCubit(
        profiles,
        provisionMissingOnLoad: true,
      );
      _profileTheme = profile.stream.listen((state) {
        if (!mounted || _profile != profile) return;
        if (state.profile case final saved?) {
          widget.onProfileTheme(ThemeMode.values.byName(saved.theme.name));
        }
      });
    }
  }

  void _clearProfile() {
    final profile = _profile;
    final profiles = _profiles;
    unawaited(_profileTheme?.cancel());
    _profileTheme = null;
    _profile = null;
    _profiles = null;
    if (profiles != null) unawaited(profiles.close());
    if (profile != null) unawaited(profile.close());
  }

  void _changeEntry(_Entry value) {
    if (value == _entry) return;
    unawaited(_form.close());
    setState(() {
      _form = AuthFormCubit(_services.session);
      _entry = value;
    });
  }

  @override
  void dispose() {
    unawaited(_session.cancel());
    unawaited(_form.close());
    _clearProfile();
    final deletion = _deletion;
    if (deletion != null) unawaited(deletion.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final deletion = _deletion;
    if (deletion != null) return _deletionPage(copy, deletion);
    final snapshot = _services.session.state.snapshot;
    return switch (identityRoutes.decision(snapshot)) {
      AuthRouteDecision.wait => Scaffold(
        body: Center(child: Text(copy.identityLoading)),
      ),
      AuthRouteDecision.signIn => _entryPage(copy),
      AuthRouteDecision.verifyEmail => _verification(copy, snapshot.identity!),
      AuthRouteDecision.recoverSession => _sessionRecovery(copy),
      AuthRouteDecision.allow
          when _profile != null && _scope == _services.scope =>
        _profilePage(copy),
      AuthRouteDecision.allow => Scaffold(
        body: Center(child: Text(copy.identityLoading)),
      ),
    };
  }

  Widget _entryPage(AppLocalizations copy) {
    final auth = _services.auth;
    final cancel = (
      label: copy.back,
      onPressed: () => _changeEntry(_Entry.signIn),
    );
    final fields = _fields(copy);
    final screen = switch (_entry) {
      _Entry.signIn => AuthCredentialsScreen.signIn(
        key: ValueKey(_entry),
        form: _form,
        copy: _authCopy(
          copy,
          copy.signIn,
          copy.signIn,
          copy.signIn,
          description: _services.fake == null ? null : copy.fakeHint,
        ),
        fields: fields,
        onSubmit: (email, password) =>
            auth.signInWithPassword(email: email, password: password),
        footer: Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: () => _changeEntry(_Entry.register),
              child: Text(copy.createAccount),
            ),
            TextButton(
              onPressed: () => _changeEntry(_Entry.reset),
              child: Text(copy.resetPassword),
            ),
            ..._legalLinks(copy),
          ],
        ),
        provider: auth.capabilities.supports(AuthProvider.google)
            ? (
                label: _services.environment.isQa
                    ? copy.googleSignIn
                    : copy.googleFake,
                onPressed: () => auth.signInWithProvider(AuthProvider.google),
              )
            : null,
      ),
      _Entry.register => AuthCredentialsScreen.registration(
        key: ValueKey(_entry),
        form: _form,
        copy: _authCopy(
          copy,
          copy.createAccount,
          copy.register,
          copy.verificationSent,
          description: _services.fake == null ? null : copy.fakeHint,
        ),
        fields: fields,
        onSubmit: (email, password) =>
            auth.register(email: email, password: password),
        cancel: cancel,
      ),
      _Entry.reset => AuthCredentialsScreen.passwordReset(
        key: ValueKey(_entry),
        form: _form,
        copy: _authCopy(
          copy,
          copy.resetPassword,
          copy.sendReset,
          copy.resetSent,
        ),
        fields: fields,
        onSubmit: auth.requestPasswordReset,
        cancel: cancel,
      ),
    };
    return _frame(screen, [if (_entry != _Entry.signIn) ..._legalLinks(copy)]);
  }

  Widget _verification(AppLocalizations copy, AuthIdentity identity) => _frame(
    AuthVerificationScreen(
      form: _form,
      copy: _authCopy(
        copy,
        copy.verifyEmail,
        copy.sendVerification,
        copy.verificationSent,
      ),
      refreshLabel: copy.refreshVerification,
      refreshSuccess: copy.verificationChecked,
      onResend: _services.auth.requestEmailVerification,
      onRefresh: _refreshVerification,
    ),
    [
      if (_services.fake case final fake?)
        TextButton(
          onPressed: () => _form.submit(() {
            fake.completeVerification(identity.email!);
            return _refreshVerification();
          }),
          child: Text(copy.simulateVerification),
        ),
      _signOutButton(copy),
    ],
  );

  Future<Result<void>> _refreshVerification() async =>
      (await _services.auth.reloadIdentity()).map((_) {});

  Widget _sessionRecovery(AppLocalizations copy) => Scaffold(
    appBar: AppBar(title: Text(copy.identityTitle)),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(copy.sessionRecovery),
          TextButton(
            onPressed: _recovering
                ? null
                : () async {
                    setState(() => _recovering = true);
                    try {
                      await _services.auth.reloadIdentity();
                    } finally {
                      if (mounted) setState(() => _recovering = false);
                    }
                  },
            child: Text(copy.retry),
          ),
          _signOutButton(copy),
        ],
      ),
    ),
  );

  Widget _signOutButton(AppLocalizations copy) => TextButton(
    onPressed: () {
      _changeEntry(_Entry.signIn);
      unawaited(_services.session.signOut());
    },
    child: Text(copy.signOut),
  );

  Widget _profilePage(AppLocalizations copy) => _frame(
    ProfileScreen(
      cubit: _profile!,
      editLabel: copy.editProfile,
      closeEditorLabel: copy.back,
      copy: ProfileScreenCopy(
        title: copy.profile,
        loading: copy.identityLoading,
        missing: copy.profileMissing,
        recover: copy.recoverProfile,
        retry: copy.retry,
        name: copy.displayName,
        theme: copy.themePreference,
        light: copy.profileLight,
        dark: copy.profileDark,
        system: copy.profileSystem,
        save: copy.saveProfile,
        saved: copy.profileSaved,
        refresh: copy.refreshProfile,
        cancel: copy.discardEdits,
        failure: (_) => copy.identityFailure,
      ),
      confirmDiscard: () async =>
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(copy.discardTitle),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(copy.keepEditing),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(copy.discardEdits),
                ),
              ],
            ),
          ) ??
          false,
    ),
    [
      if (_services.deletion != null)
        TextButton(onPressed: _startDeletion, child: Text(copy.deleteAccount)),
      _signOutButton(copy),
      ..._legalLinks(copy),
    ],
  );

  void _startDeletion() {
    final scope = _scope;
    final repository = _services.deletion;
    if (scope == null || repository == null) return;
    setState(() {
      _deletion = AccountDeletionCubit(
        repository,
        scope,
        onAccepted: () async {
          _clearProfile();
          _changeEntry(_Entry.signIn);
          await _services.session.signOut();
        },
      );
    });
  }

  Widget _deletionPage(AppLocalizations copy, AccountDeletionCubit deletion) =>
      _frame(
        AccountDeletionScreen(
          cubit: deletion,
          authenticate: _reauthenticate,
          title: copy.deleteAccount,
          consequences: copy.deleteConsequences,
          subscriptionNotice: copy.subscriptionNotice,
          confirmLabel: copy.confirmDeletion,
          pendingLabel: copy.deletionPending,
          completeLabel: copy.deletionComplete,
          refreshLabel: copy.checkDeletion,
          busyLabel: copy.identityLoading,
          failureText: (_) => copy.identityFailure,
        ),
        [
          StreamBuilder<AccountDeletionState>(
            stream: deletion.stream,
            initialData: deletion.state,
            builder: (context, snapshot) => TextButton(
              onPressed: snapshot.data?.busy == true
                  ? null
                  : () {
                      setState(() => _deletion = null);
                      unawaited(deletion.close());
                    },
              child: Text(
                snapshot.data?.status == null ? copy.back : copy.backToSignIn,
              ),
            ),
          ),
        ],
      );

  Future<Result<void>> _reauthenticate() async =>
      await Navigator.of(context).push<Result<void>>(
        MaterialPageRoute(
          builder: (_) => _Reauthentication(services: _services),
        ),
      ) ??
      Failed(AuthFailureReason.cancelled.toFailure());

  Widget _frame(Widget body, List<Widget> actions) => Scaffold(
    appBar: AppBar(toolbarHeight: 48),
    body: SafeArea(
      child: Column(
        children: [
          if (actions.isNotEmpty)
            Wrap(alignment: WrapAlignment.center, children: actions),
          Expanded(child: body),
        ],
      ),
    ),
  );

  Iterable<Widget> _legalLinks(AppLocalizations copy) sync* {
    final environment = _services.environment;
    for (final (label, url) in [
      (copy.privacyPolicy, environment.privacy),
      (copy.termsOfService, environment.terms),
    ]) {
      if (url == null) continue;
      yield TextButton(
        onPressed: () async {
          final launched = await launchUrl(
            url,
            mode: LaunchMode.externalApplication,
          );
          if (!launched && mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(copy.linkUnavailable)));
          }
        },
        child: Text(label),
      );
    }
  }
}

AuthCredentialFieldsCopy _fields(AppLocalizations copy) =>
    AuthCredentialFieldsCopy(
      email: copy.email,
      password: copy.password,
      emailRequired: copy.emailRequired,
      passwordRequired: copy.passwordRequired,
      showPassword: copy.showPassword,
      hidePassword: copy.hidePassword,
    );

AuthScreenCopy _authCopy(
  AppLocalizations copy,
  String title,
  String submit,
  String success, {
  String? description,
}) => AuthScreenCopy(
  title: title,
  submit: submit,
  loading: copy.identityLoading,
  success: success,
  description: description,
  failure: (_) => copy.identityFailure,
);

final class _Reauthentication extends StatefulWidget {
  const _Reauthentication({required this.services});

  final IdentityServices services;

  @override
  State<_Reauthentication> createState() => _ReauthenticationState();
}

final class _ReauthenticationState extends State<_Reauthentication> {
  late final _form = AuthFormCubit(widget.services.session);

  @override
  void dispose() {
    unawaited(_form.close());
    super.dispose();
  }

  Future<Result<void>> _submit(Future<Result<void>> result) async {
    final value = await result;
    if (mounted && value is Success<void>) Navigator.pop(context, value);
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final copy = AppLocalizations.of(context)!;
    final auth = widget.services.auth;
    final provider = widget.services.session.state.snapshot.identity?.provider;
    return AuthCredentialsScreen.reauthentication(
      form: _form,
      copy: _authCopy(
        copy,
        copy.reauthenticate,
        copy.confirmSignIn,
        copy.confirmSignIn,
      ),
      fields: _fields(copy),
      onSubmit: (password) =>
          _submit(auth.reauthenticateWithPassword(password)),
      provider:
          provider == AuthProvider.google &&
              auth.capabilities.supports(AuthProvider.google)
          ? (
              label: widget.services.environment.isQa
                  ? copy.googleSignIn
                  : copy.googleFake,
              onPressed: () =>
                  _submit(auth.reauthenticateWithProvider(AuthProvider.google)),
            )
          : null,
      cancel: (label: copy.cancel, onPressed: () => Navigator.pop(context)),
    );
  }
}
