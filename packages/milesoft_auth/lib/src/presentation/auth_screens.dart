import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:milesoft_auth/milesoft_auth.dart';
import 'package:milesoft_auth/src/presentation/auth_form_cubit.dart';
import 'package:milesoft_core/milesoft_core.dart';
import 'package:milesoft_ui/milesoft_ui.dart';

/// Localized copy for a single authentication screen.
final class AuthScreenCopy {
  const AuthScreenCopy({
    required this.title,
    required this.submit,
    required this.loading,
    required this.success,
    required this.failure,
    this.description,
  });

  final String title;
  final String submit;
  final String loading;
  final String success;
  final String Function(Failure) failure;
  final String? description;
}

/// Localized labels, requirements and password visibility controls.
final class AuthCredentialFieldsCopy {
  const AuthCredentialFieldsCopy({
    required this.email,
    required this.password,
    required this.emailRequired,
    required this.passwordRequired,
    required this.showPassword,
    required this.hidePassword,
  });

  final String email;
  final String password;
  final String emailRequired;
  final String passwordRequired;
  final String showPassword;
  final String hidePassword;
}

typedef AuthCancelAction = ({String label, VoidCallback onPressed});
typedef AuthProviderAction<T> = ({
  String label,
  Future<Result<T>> Function() onPressed,
});
typedef _SubmitCredentials = Future<void> Function(
  AuthFormCubit form,
  String email,
  String password,
);

enum _Mode { signIn, registration, passwordReset, reauthentication }

/// A reusable form driven by host callbacks and a host-owned [AuthFormCubit].
final class AuthCredentialsScreen extends StatefulWidget {
  factory AuthCredentialsScreen.signIn({
    Key? key,
    required AuthFormCubit form,
    required AuthScreenCopy copy,
    required AuthCredentialFieldsCopy fields,
    required Future<Result<AuthIdentity>> Function(
      String email,
      String password,
    )
    onSubmit,
    AuthProviderAction<AuthIdentity>? provider,
    Widget? footer,
    AuthCancelAction? cancel,
  }) => AuthCredentialsScreen._(
    key: key,
    mode: _Mode.signIn,
    form: form,
    copy: copy,
    fields: fields,
    submit: (form, email, password) =>
        form.authenticate(() => onSubmit(email, password)),
    alternate: provider == null
        ? null
        : (
            label: provider.label,
            onPressed: (form) => form.authenticate(provider.onPressed),
          ),
    footer: footer,
    cancel: cancel,
  );

  factory AuthCredentialsScreen.registration({
    Key? key,
    required AuthFormCubit form,
    required AuthScreenCopy copy,
    required AuthCredentialFieldsCopy fields,
    required Future<Result<AuthIdentity>> Function(
      String email,
      String password,
    )
    onSubmit,
    AuthCancelAction? cancel,
  }) => AuthCredentialsScreen._(
    key: key,
    mode: _Mode.registration,
    form: form,
    copy: copy,
    fields: fields,
    submit: (form, email, password) =>
        form.authenticate(() => onSubmit(email, password)),
    cancel: cancel,
  );

  factory AuthCredentialsScreen.passwordReset({
    Key? key,
    required AuthFormCubit form,
    required AuthScreenCopy copy,
    required AuthCredentialFieldsCopy fields,
    required Future<Result<void>> Function(String email) onSubmit,
    AuthCancelAction? cancel,
  }) => AuthCredentialsScreen._(
    key: key,
    mode: _Mode.passwordReset,
    form: form,
    copy: copy,
    fields: fields,
    submit: (form, email, _) => form.submit(() => onSubmit(email)),
    cancel: cancel,
  );

  factory AuthCredentialsScreen.reauthentication({
    Key? key,
    required AuthFormCubit form,
    required AuthScreenCopy copy,
    required AuthCredentialFieldsCopy fields,
    required Future<Result<void>> Function(String password) onSubmit,
    AuthProviderAction<void>? provider,
    AuthCancelAction? cancel,
  }) => AuthCredentialsScreen._(
    key: key,
    mode: _Mode.reauthentication,
    form: form,
    copy: copy,
    fields: fields,
    submit: (form, _, password) => form.submit(() => onSubmit(password)),
    alternate: provider == null
        ? null
        : (
            label: provider.label,
            onPressed: (form) => form.submit(provider.onPressed),
          ),
    cancel: cancel,
  );

  const AuthCredentialsScreen._({
    super.key,
    required this._mode,
    required this.form,
    required this.copy,
    required this.fields,
    required this._submit,
    this.cancel,
    this._alternate,
    this.footer,
  });

  final _Mode _mode;
  final AuthFormCubit form;
  final AuthScreenCopy copy;
  final AuthCredentialFieldsCopy fields;
  final _SubmitCredentials _submit;
  final AuthCancelAction? cancel;
  final Widget? footer;
  final ({String label, Future<void> Function(AuthFormCubit) onPressed})?
  _alternate;

  @override
  State<AuthCredentialsScreen> createState() => _AuthCredentialsScreenState();
}

final class _AuthCredentialsScreenState extends State<AuthCredentialsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _showPassword = false;
  bool _alternateSelected = false;
  late StreamSubscription<int> _scopeSubscription;

  @override
  void initState() {
    super.initState();
    _listenToScope();
  }

  void _listenToScope() {
    var generation = widget.form.scopeGeneration;
    _scopeSubscription = widget.form.scopeChanges.listen((next) {
      if (next == generation) return;
      generation = next;
      _resetInputs();
    });
  }

  @override
  void didUpdateWidget(AuthCredentialsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.form != widget.form) {
      unawaited(_scopeSubscription.cancel());
      _listenToScope();
    }
    if (oldWidget.form != widget.form || oldWidget._mode != widget._mode) {
      _email.clear();
      _password.clear();
      _showPassword = false;
      _alternateSelected = false;
    }
  }

  void _resetInputs() {
    _emailFocus.unfocus();
    _passwordFocus.unfocus();
    _formKey.currentState?.reset();
    _email.clear();
    _clearPassword(alternate: false);
  }

  bool get _hasEmail => widget._mode != _Mode.reauthentication;
  bool get _hasPassword => widget._mode != _Mode.passwordReset;
  bool get _busy => widget.form.state.phase == AuthFormPhase.submitting;

  void _submit() {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) {
      if (_hasEmail && _email.text.trim().isEmpty) {
        _emailFocus.requestFocus();
      } else {
        _passwordFocus.requestFocus();
      }
      return;
    }

    final email = _email.text;
    final password = _password.text;
    FocusScope.of(context).unfocus();
    _clearPassword(alternate: false);
    unawaited(widget._submit(widget.form, email, password));
  }

  void _clearPassword({required bool alternate}) {
    _password.clear();
    setState(() {
      _showPassword = false;
      _alternateSelected = alternate;
    });
  }

  @override
  void dispose() {
    unawaited(_scopeSubscription.cancel());
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthFormState>(
    stream: widget.form.stream,
    initialData: widget.form.state,
    builder: (context, snapshot) {
      final state = snapshot.requireData;
      final loading = state.phase == AuthFormPhase.submitting;
      final copy = widget.copy;
      final fields = widget.fields;
      return _AuthFrame(
        copy: copy,
        child: AutofillGroup(
          onDisposeAction: AutofillContextAction.cancel,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: MileSoftTokens.spacing.medium,
              children: [
                if (_hasEmail)
                  Semantics(
                    liveRegion: true,
                    child: TextFormField(
                      controller: _email,
                      focusNode: _emailFocus,
                      decoration: InputDecoration(labelText: fields.email),
                      autofillHints: [
                        if (widget._mode == _Mode.signIn)
                          AutofillHints.username
                        else
                          AutofillHints.email,
                      ],
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: _hasPassword
                          ? TextInputAction.next
                          : TextInputAction.done,
                      autocorrect: false,
                      enabled: !loading,
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? fields.emailRequired
                          : null,
                      onFieldSubmitted: (_) => _hasPassword
                          ? _passwordFocus.requestFocus()
                          : _submit(),
                    ),
                  ),
                if (_hasPassword)
                  Semantics(
                    liveRegion: true,
                    child: TextFormField(
                      controller: _password,
                      focusNode: _passwordFocus,
                      obscureText: !_showPassword,
                      enabled: !loading,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: [
                        if (widget._mode == _Mode.registration)
                          AutofillHints.newPassword
                        else
                          AutofillHints.password,
                      ],
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: fields.password,
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? fields.hidePassword
                              : fields.showPassword,
                          onPressed: loading
                              ? null
                              : () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                      validator: (value) => (value ?? '').isEmpty
                          ? fields.passwordRequired
                          : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                  ),
                _AuthFeedback(state: state, copy: copy, success: copy.success),
                _Action(
                  label: copy.submit,
                  loading: loading && !_alternateSelected,
                  loadingLabel: copy.loading,
                  onPressed: loading ? null : _submit,
                ),
                if (widget._alternate case final alternate?)
                  _Action(
                    label: alternate.label,
                    variant: MileSoftButtonVariant.outlined,
                    loading: loading && _alternateSelected,
                    loadingLabel: copy.loading,
                    onPressed: loading
                        ? null
                        : () {
                            _clearPassword(alternate: true);
                            unawaited(alternate.onPressed(widget.form));
                          },
                  ),
                ?widget.footer,
                if (widget.cancel case final cancel?)
                  _Action(
                    label: cancel.label,
                    variant: MileSoftButtonVariant.text,
                    onPressed: () {
                      _resetInputs();
                      cancel.onPressed();
                    },
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Lets the host resend verification or recheck the current identity.
final class AuthVerificationScreen extends StatefulWidget {
  const AuthVerificationScreen({
    super.key,
    required this.form,
    required this.copy,
    required this.refreshLabel,
    required this.refreshSuccess,
    required this.onResend,
    required this.onRefresh,
    this.cancel,
  });

  final AuthFormCubit form;
  final AuthScreenCopy copy;
  final String refreshLabel;
  final String refreshSuccess;
  final Future<Result<void>> Function() onResend;
  final Future<Result<void>> Function() onRefresh;
  final AuthCancelAction? cancel;

  @override
  State<AuthVerificationScreen> createState() => _AuthVerificationScreenState();
}

final class _AuthVerificationScreenState extends State<AuthVerificationScreen> {
  bool _refreshSelected = false;

  void _submit({required bool refresh}) {
    if (widget.form.state.phase == AuthFormPhase.submitting) return;
    setState(() => _refreshSelected = refresh);
    unawaited(widget.form.submit(refresh ? widget.onRefresh : widget.onResend));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthFormState>(
    stream: widget.form.stream,
    initialData: widget.form.state,
    builder: (context, snapshot) {
      final state = snapshot.requireData;
      final loading = state.phase == AuthFormPhase.submitting;
      final copy = widget.copy;
      return _AuthFrame(
        copy: copy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: MileSoftTokens.spacing.medium,
          children: [
            _AuthFeedback(
              state: state,
              copy: copy,
              success: _refreshSelected ? widget.refreshSuccess : copy.success,
            ),
            _Action(
              label: copy.submit,
              loading: loading && !_refreshSelected,
              loadingLabel: copy.loading,
              onPressed: loading ? null : () => _submit(refresh: false),
            ),
            _Action(
              label: widget.refreshLabel,
              variant: MileSoftButtonVariant.outlined,
              loading: loading && _refreshSelected,
              loadingLabel: copy.loading,
              onPressed: loading ? null : () => _submit(refresh: true),
            ),
            if (widget.cancel case final cancel?)
              _Action(
                label: cancel.label,
                variant: MileSoftButtonVariant.text,
                onPressed: cancel.onPressed,
              ),
          ],
        ),
      );
    },
  );
}

final class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.copy, required this.child});

  final AuthScreenCopy copy;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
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
                if (copy.description case final description?) Text(description),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

final class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.onPressed,
    this.variant = MileSoftButtonVariant.filled,
    this.loading = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final MileSoftButtonVariant variant;
  final bool loading;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
    child: MileSoftButton(
      label: label,
      onPressed: onPressed,
      variant: variant,
      loading: loading,
      loadingLabel: loadingLabel,
    ),
  );
}

final class _AuthFeedback extends StatelessWidget {
  const _AuthFeedback({
    required this.state,
    required this.copy,
    required this.success,
  });

  final AuthFormState state;
  final AuthScreenCopy copy;
  final String success;

  @override
  Widget build(BuildContext context) {
    final failure = state.failure;
    final text = switch (state.phase) {
      AuthFormPhase.failed when failure != null => copy.failure(failure),
      AuthFormPhase.succeeded => success,
      _ => null,
    };
    if (text == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: failure == null
            ? null
            : TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    );
  }
}
