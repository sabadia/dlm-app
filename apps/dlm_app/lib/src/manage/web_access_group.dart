import 'dart:async';

import 'package:dlm_api/dlm_api.dart';
import 'package:dlm_core/dlm_core.dart';
import 'package:dlm_l10n/dlm_l10n.dart';
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../connection/connection_controller.dart';
import '../shell/feedback.dart';

/// Whether a web password is set, and how this client is signed in.
final webAccessStateProvider = FutureProvider.autoDispose<SessionInfo>(
  (ref) => ref.watch(webAccessRepositoryProvider).state(),
);

/// The browsers that are signed in to the web UI.
final webSessionsProvider = FutureProvider.autoDispose<List<WebSession>>(
  (ref) => ref.watch(webAccessRepositoryProvider).sessions(),
);

/// The shortest web password the daemon accepts.
const int minWebPasswordLength = 10;

/// Who may use the web UI: the password, and the browsers that are signed in.
/// Setting the password is possible from the desktop app too: it is the daemon's
/// setting, not the browser's.
class WebAccessGroup extends ConsumerWidget {
  /// Creates the group.
  const WebAccessGroup({super.key});

  Future<void> _setPassword(
    BuildContext context,
    WidgetRef ref,
    SessionInfo state,
  ) async {
    final l = AppLocalizations.of(context);
    // A browser must prove it knows the password it is changing; a token need
    // not.
    final needsCurrent = state.passwordSet && state.method?.name == 'session';
    final repo = ref.read(webAccessRepositoryProvider);
    final saved = await showDlmDialog<WebPasswordState>(
      context,
      semanticLabel: l.web_access_dialog_title,
      builder: (_) => _PasswordDialog(
        needsCurrent: needsCurrent,
        // "local" is the name of the passwordless session, not a username.
        username: (state.user == null || state.user == 'local')
            ? 'admin'
            : state.user!,
        onSave: (user, password, current) async {
          try {
            final out = await repo.setPassword(
              username: user,
              newPassword: password,
              currentPassword: current,
            );
            return (out, null);
          } on ApiProblem catch (e) {
            return (
              null,
              e.code == 'auth.wrong_password'
                  ? l.web_access_wrong_current
                  : (e.detail.isEmpty ? e.title : e.detail),
            );
          }
        },
      ),
    );
    if (saved == null || !context.mounted) return;
    ref
      ..invalidate(webAccessStateProvider)
      ..invalidate(webSessionsProvider);
    showNotice(context, ref, l.web_access_saved(saved.sessionsRevoked));
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final ok = await showDlmConfirm(
      context,
      title: l.web_access_remove_title,
      message: l.web_access_remove_message,
      confirmLabel: l.web_access_remove,
      cancelLabel: l.web_access_cancel,
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(webAccessRepositoryProvider).clearPassword();
      ref
        ..invalidate(webAccessStateProvider)
        ..invalidate(webSessionsProvider);
      if (context.mounted) showNotice(context, ref, l.web_access_removed);
    } on Object catch (e) {
      if (context.mounted) showFailure(context, ref, e);
    }
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    WebSession session,
  ) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(webAccessRepositoryProvider).revoke(session.id);
      ref.invalidate(webSessionsProvider);
      if (context.mounted) showNotice(context, ref, l.web_access_revoked);
    } on Object catch (e) {
      if (context.mounted) showFailure(context, ref, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final theme = DlmTheme.of(context);
    final state = ref.watch(webAccessStateProvider).value;
    final sessions = ref.watch(webSessionsProvider).value;
    if (state == null) return const SizedBox.shrink();
    final bySession = state.method?.name == 'session';
    final when = DateFormat.yMMMd(l.localeName).add_Hm();
    String ago(DateTime t) => when.format(t.toLocal());

    return DlmFormGroup(
      title: l.web_access_title,
      footer: l.web_access_footer,
      children: [
        DlmFormRow(
          label: l.web_access_password,
          description: state.passwordSet
              ? l.web_access_password_set
              : l.web_access_password_none,
          control: Wrap(
            spacing: theme.metrics.spacing.sm,
            runSpacing: theme.metrics.spacing.sm,
            alignment: WrapAlignment.end,
            children: [
              DlmButton(
                label: state.passwordSet
                    ? l.web_access_change
                    : l.web_access_set,
                onPressed: () => unawaited(_setPassword(context, ref, state)),
              ),
              if (state.passwordSet && !bySession)
                DlmButton(
                  label: l.web_access_remove,
                  onPressed: () => unawaited(_remove(context, ref)),
                ),
            ],
          ),
        ),
        if (state.passwordSet && bySession)
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: theme.metrics.spacing.lg,
              vertical: theme.metrics.spacing.sm,
            ),
            child: Text(
              l.web_access_remove_needs_token,
              style: theme.typography.caption.copyWith(
                color: theme.colors.textSecondary,
              ),
            ),
          ),
        // Without a password this machine is let in again at once: nothing to
        // sign out of.
        if (bySession && state.passwordSet)
          DlmFormRow(
            label: l.web_sign_out,
            description: state.user,
            control: DlmButton(
              label: l.web_sign_out,
              onPressed: () =>
                  unawaited(ref.read(connectionProvider.notifier).signOut()),
            ),
          ),
        if (sessions != null && state.passwordSet)
          for (final s in sessions)
            DlmFormRow(
              label: [
                s.username,
                if (s.remoteAddr != null) s.remoteAddr!,
              ].join(' · '),
              description: [
                if (s.userAgent != null && s.userAgent!.isNotEmpty)
                  s.userAgent!,
                l.web_access_session_signed_in(ago(s.createdAt)),
                l.web_access_session_seen(ago(s.lastSeenAt)),
              ].join(' · '),
              control: s.current
                  ? Text(l.web_access_session_current)
                  : DlmButton(
                      label: l.web_access_revoke,
                      onPressed: () => unawaited(_revoke(context, ref, s)),
                    ),
            ),
        if (sessions != null && state.passwordSet && sessions.isEmpty)
          Padding(
            padding: EdgeInsets.all(theme.metrics.spacing.lg),
            child: Text(
              l.web_access_sessions_none,
              style: theme.typography.caption.copyWith(
                color: theme.colors.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

/// What saving the password came to: the answer, or what to tell the person.
typedef PasswordSaveResult = (WebPasswordState?, String?);

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({
    required this.needsCurrent,
    required this.username,
    required this.onSave,
  });

  final bool needsCurrent;
  final String username;
  final Future<PasswordSaveResult> Function(
    String username,
    String password,
    String? current,
  )
  onSave;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  late final _user = TextEditingController(text: widget.username);
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _current.dispose();
    _new.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save(AppLocalizations l) async {
    if (_busy) return;
    final password = _new.text;
    if (password.runes.length < minWebPasswordLength) {
      setState(() => _error = l.web_access_short);
      return;
    }
    if (password != _repeat.text) {
      setState(() => _error = l.web_access_mismatch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final (saved, error) = await widget.onSave(
      _user.text.trim(),
      password,
      widget.needsCurrent ? _current.text : null,
    );
    if (!mounted) return;
    if (saved != null) {
      Navigator.of(context).pop(saved);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = DlmTheme.of(context);
    DlmPasswordField field(TextEditingController c, String label) =>
        DlmPasswordField(
          controller: c,
          showLabel: l.web_login_show_password,
          hideLabel: l.web_login_hide_password,
          semanticLabel: label,
          onSubmitted: (_) => unawaited(_save(l)),
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: DlmDialogContent(
        title: l.web_access_dialog_title,
        message: l.web_access_dialog_message,
        actions: [
          DlmButton(
            label: l.web_access_cancel,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          DlmButton(
            label: l.web_access_save,
            variant: DlmButtonVariant.primary,
            onPressed: _busy ? null : () => unawaited(_save(l)),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DlmFormGroup(
              children: [
                DlmFormRow(
                  label: l.web_access_username,
                  stackBelow: 520,
                  control: DlmTextField(
                    controller: _user,
                    enabled: !_busy,
                    semanticLabel: l.web_access_username,
                  ),
                ),
                if (widget.needsCurrent)
                  DlmFormRow(
                    label: l.web_access_current,
                    stackBelow: 520,
                    control: field(_current, l.web_access_current),
                  ),
                DlmFormRow(
                  label: l.web_access_new,
                  stackBelow: 520,
                  control: field(_new, l.web_access_new),
                ),
                DlmFormRow(
                  label: l.web_access_repeat,
                  stackBelow: 520,
                  control: field(_repeat, l.web_access_repeat),
                ),
              ],
            ),
            if (_error != null) ...[
              SizedBox(height: theme.metrics.spacing.sm),
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: theme.typography.body.copyWith(
                    color: theme.colors.danger,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
