import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/project.dart';
import '../data/project_repository.dart';

/// Archives an active project or restores an archived one, confirming
/// with a snackbar (or reporting the failure). Returns whether it worked.
Future<bool> toggleProjectArchived(
  BuildContext context,
  WidgetRef ref,
  Project project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final archiving = !project.isArchived;
  try {
    await ref
        .read(projectRepositoryProvider)
        .setStatus(
          project.id,
          archiving ? ProjectStatus.archived : ProjectStatus.active,
        );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          archiving
              ? '"${project.name}" archived'
              : '"${project.name}" restored',
        ),
      ),
    );
    return true;
  } catch (_) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          archiving
              ? "Couldn't archive the project. Please try again."
              : "Couldn't restore the project. Please try again.",
        ),
      ),
    );
    return false;
  }
}

/// The text of the "Mark as completed" confirmation.
String markCompletedQuestion(Project project) =>
    'Mark ${project.name} as completed? You can reopen it later.';

/// "Mark as completed" (project Admins, active projects): asks first, then
/// sets the status to completed. The project leaves the Home list and
/// shows under Completed projects; its tasks and members are untouched.
/// Returns whether it was marked.
Future<bool> markProjectCompleted(
  BuildContext context,
  WidgetRef ref,
  Project project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const ValueKey('mark-completed-dialog'),
      title: const Text('Mark as completed'),
      content: Text(markCompletedQuestion(project)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('mark-completed-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Mark as completed'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await ref.read(projectRepositoryProvider).markCompleted(project.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '"${project.name}" marked as completed. '
          'Find it under Completed projects.',
        ),
      ),
    );
    return true;
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          "Couldn't mark the project as completed. Please try again.",
        ),
      ),
    );
    return false;
  }
}

/// "Reopen project" (project Admins, completed projects): back to active,
/// so it's on the Home list again. Returns whether it worked.
Future<bool> reopenProject(
  BuildContext context,
  WidgetRef ref,
  Project project,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(projectRepositoryProvider).reopen(project.id);
    messenger.showSnackBar(
      SnackBar(content: Text('"${project.name}" reopened')),
    );
    return true;
  } catch (_) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text("Couldn't reopen the project. Please try again."),
      ),
    );
    return false;
  }
}

/// Where a project's detail screen lives for this dashboard. The screen
/// itself decides read-only vs editable from the project's `members` map.
String projectDetailPath(String projectId, {required bool adminView}) =>
    adminView ? '/leader/projects/$projectId' : '/member/projects/$projectId';
