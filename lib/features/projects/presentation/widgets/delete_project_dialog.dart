import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/application/session_role_provider.dart';
import '../../../tasks/application/tasks_providers.dart';
import '../../../tasks/data/task.dart';
import '../../../tasks/data/task_status.dart';
import '../../application/project_permissions.dart';
import '../../data/project.dart';
import '../../data/project_delete.dart';
import '../../data/project_repository.dart';

/// How many tasks a project delete removes, and how many aren't completed.
typedef ProjectTaskCounts = ({int total, int open});

/// Whether "Delete project" shows: a leader of the project whose account
/// is an Admin (`users/{uid}.defaultRole == "leader"`, as the rules check).
/// Members never see it. Any status: active, overdue, completed, archived.
bool canDeleteProject(WidgetRef ref, ProjectPermissions permissions) =>
    permissions.canDelete && ref.watch(isAdminSessionProvider);

/// The dialog text: "This will permanently delete the project and its 12
/// tasks (5 not completed). This cannot be undone." [counts] is `null`
/// when the tasks couldn't be counted.
String deleteProjectMessage(ProjectTaskCounts? counts) {
  const end = 'This cannot be undone.';
  if (counts == null) {
    return 'This will permanently delete the project and all its tasks. $end';
  }
  final (:total, :open) = counts;
  if (total == 0) return 'This will permanently delete the project. $end';
  final tasks = total == 1 ? '1 task' : '$total tasks';
  final detail = open == 0
      ? (total == 1 ? 'completed' : 'all completed')
      : '$open not completed';
  return 'This will permanently delete the project and its $tasks '
      '($detail). $end';
}

/// The counts for [tasks] (all of a project's tasks).
ProjectTaskCounts projectTaskCounts(List<Task> tasks) => (
  total: tasks.length,
  open: tasks.where((t) => t.status != TaskStatus.completed).length,
);

/// "Delete project?": asks (with the task counts), deletes with progress
/// inside the dialog (buttons disabled, no double taps, can't be dismissed
/// meanwhile), shows a clear error with a retry on failure, and on success
/// closes with '"Name" deleted'. Returns whether the project was deleted.
Future<bool> deleteProjectFlow(
  BuildContext context,
  WidgetRef ref,
  Project project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DeleteProjectDialog(project: project),
  );
  if (deleted != true) return false;
  messenger.showSnackBar(SnackBar(content: Text('"${project.name}" deleted')));
  return true;
}

/// The confirmation + progress dialog behind [deleteProjectFlow].
class DeleteProjectDialog extends ConsumerStatefulWidget {
  const DeleteProjectDialog({
    super.key,
    required this.project,
    this.counts,
  });

  final Project project;

  /// Fixed counts (tests); otherwise they follow the project's live tasks
  /// ("and all its tasks" while loading or if they can't be read).
  final ProjectTaskCounts? counts;

  @override
  ConsumerState<DeleteProjectDialog> createState() =>
      _DeleteProjectDialogState();
}

class _DeleteProjectDialogState extends ConsumerState<DeleteProjectDialog> {
  bool _deleting = false;
  String? _error;
  (int, int)? _progress;

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _error = null;
      _progress = null;
    });
    try {
      await ref
          .read(projectRepositoryProvider)
          .delete(
            widget.project.id,
            onProgress: (done, total) {
              if (mounted) setState(() => _progress = (done, total));
            },
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      // Only the error type for the terminal; the user gets a clear text.
      debugPrint('project delete failed: ${e.runtimeType}');
      if (mounted) {
        setState(() {
          _deleting = false;
          _error = projectDeleteErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final progress = _progress;
    final counts =
        widget.counts ??
        ref
            .watch(projectTasksProvider(widget.project.id))
            .whenOrNull(data: projectTaskCounts);
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        key: const ValueKey('delete-project-dialog'),
        title: const Text('Delete project?'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.project.name,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(deleteProjectMessage(counts)),
            if (_deleting) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                key: const ValueKey('delete-project-progress'),
                value: progress == null || progress.$2 == 0
                    ? null
                    : progress.$1 / progress.$2,
              ),
              const SizedBox(height: 6),
              Text(
                'Deleting…',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, size: 18, color: colors.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        error,
                        key: const ValueKey('delete-project-error'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _deleting
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('delete-project-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: colors.onError,
            ),
            onPressed: _deleting ? null : _delete,
            child: _deleting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
