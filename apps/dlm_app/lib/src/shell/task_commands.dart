import 'package:dlm_api/dlm_api.dart';
import 'package:dlm_core/dlm_core.dart';
import 'package:dlm_l10n/dlm_l10n.dart';
import 'package:dlm_ui_kit/dlm_ui_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../about/updates.dart';
import '../platform/capabilities.dart';
import '../platform/file_downloader.dart';
import '../prefs/pref_providers.dart';
import 'feedback.dart';
import 'shell_state.dart';

/// What the failed items of a bulk action say: one toast naming how many.
void _reportPartial(
  BuildContext context,
  WidgetRef ref,
  List<ItemResult> results,
) {
  final failed = results.where((r) => !r.ok).toList();
  if (failed.isEmpty) return;
  final l = AppLocalizations.of(context);
  final first = failed.first.error;
  if (failed.length == 1 && first != null) {
    showFailure(context, ref, first);
    return;
  }
  showNotice(
    context,
    ref,
    l.toast_some_failed(failed.length),
    tone: DlmTone.danger,
  );
}

/// Pauses [ids]; offers Undo.
Future<void> pauseTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
) async {
  final l = AppLocalizations.of(context);
  try {
    final results = await ref.read(taskActionsProvider).pause(ids);
    if (!context.mounted) return;
    final done = [
      for (final r in results)
        if (r.ok) r.id,
    ];
    _reportPartial(context, ref, results);
    if (done.isNotEmpty) {
      showNotice(
        context,
        ref,
        l.toast_paused(done.length),
        onUndo: () => resumeTasks(context, ref, done, undoable: false),
      );
    }
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Resumes [ids]; offers Undo unless this is already an undo.
Future<void> resumeTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids, {
  bool undoable = true,
}) async {
  final l = AppLocalizations.of(context);
  try {
    final results = await ref.read(taskActionsProvider).resume(ids);
    if (!context.mounted) return;
    final done = [
      for (final r in results)
        if (r.ok) r.id,
    ];
    _reportPartial(context, ref, results);
    if (done.isNotEmpty && undoable) {
      showNotice(
        context,
        ref,
        l.toast_resumed(done.length),
        onUndo: () => pauseTasks(context, ref, done),
      );
    }
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Starts every failed download again.
Future<void> retryFailedTasks(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  try {
    final results = await ref.read(taskActionsProvider).retryFailed();
    if (!context.mounted) return;
    _reportPartial(context, ref, results);
    showNotice(
      context,
      ref,
      l.toast_retrying_all(results.where((r) => r.ok).length),
    );
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Stops the seeding of finished torrents: their tasks complete.
Future<void> stopSeedingTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
) async {
  final l = AppLocalizations.of(context);
  try {
    for (final id in ids) {
      await ref.read(taskActionsProvider).stopSeeding(id);
    }
    if (context.mounted) showNotice(context, ref, l.toast_seeding_stopped);
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Downloads a finished or failed task again from scratch.
Future<void> restartTask(BuildContext context, WidgetRef ref, String id) async {
  final l = AppLocalizations.of(context);
  try {
    await ref.read(taskActionsProvider).restart(id);
    if (context.mounted) showNotice(context, ref, l.toast_restarted);
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Asks, then deletes [ids]. A removed download cannot be restored, so there
/// is no Undo: the confirmation (which can be switched off in the preferences)
/// is the safeguard, and the default keeps the files on disk.
Future<void> deleteTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
) async {
  final l = AppLocalizations.of(context);
  // Without the question the preference decides; with it, the box starts from
  // the preference.
  var files = ref.read(deleteFilesProvider);
  if (ref.read(confirmDeleteProvider)) {
    final choice = await showDlmDialog<({bool files})>(
      context,
      semanticLabel: l.delete_title(ids.length),
      builder: (dialogContext) =>
          _DeleteDialog(count: ids.length, files: files),
    );
    if (choice == null || !context.mounted) return;
    files = choice.files;
  }
  try {
    final results = await ref
        .read(taskActionsProvider)
        .delete(ids, files: files);
    if (!context.mounted) return;
    final done = results.where((r) => r.ok).length;
    ref.read(selectionProvider.notifier).set({
      for (final id in ref.read(selectionProvider))
        if (results.any((r) => r.id == id && !r.ok)) id,
    });
    _reportPartial(context, ref, results);
    if (done > 0) showNotice(context, ref, l.toast_deleted(done));
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Runs a bulk [call], reports what failed and says [done] for the tasks
/// that went through.
Future<void> _bulkAction(
  BuildContext context,
  WidgetRef ref,
  Future<List<ItemResult>> Function(TaskActions actions) call,
  String Function(int count) done,
) async {
  try {
    final results = await call(ref.read(taskActionsProvider));
    if (!context.mounted) return;
    _reportPartial(context, ref, results);
    final ok = results.where((r) => r.ok).length;
    if (ok > 0) showNotice(context, ref, done(ok));
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Moves [ids] into the archive (or back out of it): the downloads and their
/// files stay, only the lists change.
Future<void> archiveTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids, {
  bool archived = true,
}) async {
  final l = AppLocalizations.of(context);
  // The archive is a feature of daemon 0.8.0. An older one refuses the request
  // with "validation failed" and no hint why, so the reason is said here.
  final daemon = ref.read(systemInfoProvider).value?.version;
  if (daemon != null &&
      RegExp(r'^v?\d+\.\d+').hasMatch(daemon) &&
      isNewerVersion(minArchiveDaemon, daemon)) {
    showNotice(
      context,
      ref,
      l.archive_server_too_old(daemon),
      tone: DlmTone.danger,
    );
    return;
  }
  // Only a finished download can be archived: a selection of "everything" also
  // holds running and queued ones, which stay where they are.
  var skipped = 0;
  if (archived) {
    final keep = <String>[];
    for (final id in ids) {
      final t = ref.read(taskProvider(id));
      if (t == null || (t.statusKind.isFinished && !t.isArchived)) {
        keep.add(id);
      } else if (!t.isArchived) {
        skipped++;
      }
    }
    ids = keep;
    if (ids.isEmpty) {
      showNotice(context, ref, l.archive_only_finished);
      return;
    }
  }
  try {
    final results = await ref
        .read(taskActionsProvider)
        .archive(ids, archived: archived);
    if (!context.mounted) return;
    final done = [
      for (final r in results)
        if (r.ok) r.id,
    ];
    final selection = ref.read(selectionProvider);
    ref.read(selectionProvider.notifier).set({
      for (final id in selection)
        if (!done.contains(id)) id,
    });
    _reportPartial(context, ref, results);
    if (done.isNotEmpty) {
      showNotice(
        context,
        ref,
        // One notice: a second one would replace the first, and its Undo.
        [
          if (archived)
            l.archive_done(done.length)
          else
            l.unarchive_done(done.length),
          if (skipped > 0) l.archive_skipped(skipped),
        ].join('. '),
        onUndo: () => archiveTasks(context, ref, done, archived: !archived),
      );
    }
  } on Object catch (e) {
    if (context.mounted) showFailure(context, ref, e);
  }
}

/// Moves [ids] to the end of [queue].
Future<void> moveTasksToQueue(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
  Queue queue,
) {
  final l = AppLocalizations.of(context);
  return _bulkAction(
    context,
    ref,
    (a) => a.moveMany(ids, queue.id),
    (n) => l.toast_moved(n, queue.name),
  );
}

/// Gives [ids] a priority.
Future<void> prioritiseTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
  UpdateTasksBodyPriority priority,
) {
  final l = AppLocalizations.of(context);
  return _bulkAction(
    context,
    ref,
    (a) => a.prioritise(ids, priority),
    l.toast_prioritised,
  );
}

/// Downloads the finished or failed [ids] again from the start.
Future<void> restartTasks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
) {
  final l = AppLocalizations.of(context);
  return _bulkAction(
    context,
    ref,
    (a) => a.restartMany(ids),
    l.toast_restarted_many,
  );
}

/// Asks for a fresh link for [ids].
Future<void> refreshTaskLinks(
  BuildContext context,
  WidgetRef ref,
  List<String> ids,
) {
  final l = AppLocalizations.of(context);
  return _bulkAction(
    context,
    ref,
    (a) => a.refreshMany(ids),
    l.toast_refreshing_many,
  );
}

/// Copies the link of [task] to the clipboard.
Future<void> copyLink(BuildContext context, WidgetRef ref, Task task) async {
  final l = AppLocalizations.of(context);
  await Clipboard.setData(ClipboardData(text: task.source.currentUrl));
  if (context.mounted) showNotice(context, ref, l.toast_link_copied);
}

class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.count, required this.files});

  final int count;

  /// Whether the box starts ticked.
  final bool files;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  late bool _files = widget.files;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DlmDialogContent(
      title: l.delete_title(widget.count),
      message: l.delete_message,
      child: DlmCheckbox(
        value: _files ? DlmCheckState.checked : DlmCheckState.unchecked,
        label: l.delete_files,
        onChanged: (v) => setState(() => _files = v == DlmCheckState.checked),
      ),
      actions: [
        DlmButton(
          label: l.delete_cancel,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
        DlmButton(
          label: l.delete_confirm,
          variant: DlmButtonVariant.destructive,
          onPressed: () => Navigator.of(context).pop((files: _files)),
        ),
      ],
    );
  }
}

/// The context menu of the task the pointer is on: acts on the whole selection
/// when the task is part of it, otherwise on the task alone.
List<DlmMenuEntry> taskMenuEntries(
  BuildContext context,
  WidgetRef ref,
  Task clicked,
) {
  final l = AppLocalizations.of(context);
  final selection = ref.read(selectionProvider);
  final targets = selection.contains(clicked.id) && selection.length > 1
      ? [
          for (final id in selection)
            if (ref.read(taskProvider(id)) case final Task t) t,
        ]
      : [clicked];
  final ids = [for (final t in targets) t.id];
  final single = targets.length == 1;
  final queues = ref.read(queuesProvider).value ?? const <Queue>[];
  return [
    if (targets.any((t) => t.statusKind.canPause))
      DlmMenuItem(
        label: l.action_pause,
        icon: const DlmIcon(DlmIconName.pause),
        onPressed: () => pauseTasks(context, ref, ids),
      ),
    if (targets.any((t) => t.isSeeding))
      DlmMenuItem(
        label: l.action_stop_seeding,
        icon: const DlmIcon(DlmIconName.stop),
        onPressed: () => stopSeedingTasks(context, ref, [
          for (final t in targets)
            if (t.isSeeding) t.id,
        ]),
      ),
    if (targets.any((t) => t.statusKind.canResume))
      DlmMenuItem(
        // A failed download is retried; a paused one is resumed.
        label: targets.every((t) => t.statusKind == TaskStatus.error)
            ? l.action_retry
            : l.action_resume,
        icon: const DlmIcon(DlmIconName.play),
        onPressed: () => resumeTasks(context, ref, ids),
      ),
    if (single &&
        ref.read(platformCapabilitiesProvider).browserDownload &&
        clicked.statusKind == TaskStatus.completed &&
        (clicked.resource?.files?.length ?? 0) < 2)
      DlmMenuItem(
        label: l.web_download,
        icon: const DlmIcon(DlmIconName.download),
        onPressed: () =>
            ref.read(fileDownloaderProvider).save(taskContentPath(clicked.id)),
      ),
    if (targets.any((t) => t.statusKind.isFinished))
      DlmMenuItem(
        label: l.action_restart,
        icon: const DlmIcon(DlmIconName.restart),
        onPressed: () => restartTasks(context, ref, [
          for (final t in targets)
            if (t.statusKind.isFinished) t.id,
        ]),
      ),
    if (targets.any((t) => t.isArchived))
      DlmMenuItem(
        label: l.task_unarchive,
        icon: const DlmIcon(DlmIconName.folder),
        onPressed: () => archiveTasks(context, ref, [
          for (final t in targets)
            if (t.isArchived) t.id,
        ], archived: false),
      ),
    if (targets.any((t) => !t.isArchived && t.statusKind.isFinished))
      DlmMenuItem(
        label: l.task_archive,
        icon: const DlmIcon(DlmIconName.folder),
        onPressed: () => archiveTasks(context, ref, [
          for (final t in targets)
            if (!t.isArchived && t.statusKind.isFinished) t.id,
        ]),
      ),
    if (targets.any((t) => !t.statusKind.isFinished))
      DlmMenuItem(
        label: l.action_refresh_link,
        icon: const DlmIcon(DlmIconName.refresh),
        onPressed: () => refreshTaskLinks(context, ref, ids),
      ),
    if (queues.length > 1) ...[
      const DlmMenuSeparator(),
      DlmMenuHeader(l.action_move_to),
      for (final q in queues)
        DlmMenuItem(
          label: q.name,
          checked: targets.every((t) => t.queueId == q.id),
          onPressed: () => moveTasksToQueue(context, ref, ids, q),
        ),
    ],
    const DlmMenuSeparator(),
    DlmMenuHeader(l.action_priority),
    for (final p in const [
      UpdateTasksBodyPriority.high,
      UpdateTasksBodyPriority.normal,
      UpdateTasksBodyPriority.low,
    ])
      DlmMenuItem(
        label: switch (p) {
          UpdateTasksBodyPriority.high => l.priority_high,
          UpdateTasksBodyPriority.low => l.priority_low,
          _ => l.priority_normal,
        },
        checked: targets.every((t) => t.priority == p.json),
        onPressed: () => prioritiseTasks(context, ref, ids, p),
      ),
    if (single) ...[
      const DlmMenuSeparator(),
      DlmMenuItem(
        label: l.action_copy_link,
        icon: const DlmIcon(DlmIconName.copy),
        onPressed: () => copyLink(context, ref, clicked),
      ),
    ],
    const DlmMenuSeparator(),
    DlmMenuItem(
      label: l.action_delete,
      icon: const DlmIcon(DlmIconName.trash),
      destructive: true,
      onPressed: () => deleteTasks(context, ref, ids),
    ),
  ];
}
