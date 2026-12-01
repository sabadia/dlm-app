import 'dart:async';

import 'package:dlm_l10n/dlm_l10n.dart';
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connection/connection_controller.dart';

/// Asks for the username and password of the web UI's server.
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates the screen for a status that says a sign-in is needed.
  const LoginScreen({required this.status, super.key});

  /// Why the screen is shown, and what the last attempt answered.
  final LoginRequiredStatus status;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  var _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LoginScreen old) {
    super.didUpdateWidget(old);
    // A refused attempt hands the screen back: the person can try again.
    if (!identical(old.status, widget.status)) _busy = false;
  }

  Future<void> _submit() async {
    if (_busy || _username.text.isEmpty || _password.text.isEmpty) return;
    setState(() => _busy = true);
    await ref
        .read(connectionProvider.notifier)
        .signIn(_username.text, _password.text);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = DlmTheme.of(context);
    final status = widget.status;
    final message = switch (status.failure) {
      WebLoginFailure.wrongCredentials => l.web_login_wrong,
      WebLoginFailure.throttled => l.web_login_throttled,
      WebLoginFailure.failed => l.web_login_failed(status.reason ?? ''),
      null => status.sessionEnded ? l.web_login_session_ended : null,
    };
    final isError = status.failure != null;
    return Center(
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: EdgeInsets.all(t.metrics.spacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/icon/dlm_128.png',
                    width: 72,
                    height: 72,
                  ),
                ),
                SizedBox(height: t.metrics.spacing.md),
                Semantics(
                  header: true,
                  child: Text(
                    l.web_login_title,
                    style: t.typography.title,
                    textAlign: TextAlign.center,
                  ),
                ),
                SizedBox(height: t.metrics.spacing.sm),
                Text(
                  l.web_login_message(status.profile.name),
                  textAlign: TextAlign.center,
                  style: t.typography.body.copyWith(
                    color: t.colors.textSecondary,
                  ),
                ),
                if (message != null) ...[
                  SizedBox(height: t.metrics.spacing.md),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: t.typography.body.copyWith(
                        color: isError ? t.colors.danger : t.colors.warning,
                      ),
                    ),
                  ),
                ],
                SizedBox(height: t.metrics.spacing.lg),
                DlmFormGroup(
                  children: [
                    DlmFormRow(
                      label: l.web_login_username,
                      stackBelow: 520,
                      control: DlmTextField(
                        controller: _username,
                        enabled: !_busy,
                        autofocus: true,
                        semanticLabel: l.web_login_username,
                        onSubmitted: (_) => _passwordFocus.requestFocus(),
                      ),
                    ),
                    DlmFormRow(
                      label: l.web_login_password,
                      stackBelow: 520,
                      control: DlmPasswordField(
                        controller: _password,
                        focusNode: _passwordFocus,
                        showLabel: l.web_login_show_password,
                        hideLabel: l.web_login_hide_password,
                        semanticLabel: l.web_login_password,
                        onSubmitted: (_) => unawaited(_submit()),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: t.metrics.spacing.lg),
                DlmButton(
                  label: _busy ? l.web_login_busy : l.web_login_submit,
                  variant: DlmButtonVariant.primary,
                  onPressed: _busy ? null : () => unawaited(_submit()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
