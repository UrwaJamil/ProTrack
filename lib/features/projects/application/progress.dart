import '../../tasks/data/task_status.dart';
import '../data/project.dart';

/// THE progress of a project, as every screen shows, filters, sorts and
/// aggregates it: a completed project (status `completed`) is always 100 %,
/// whatever its tasks say; any other project is its [taskProgress]
/// ([computeProgress] of its tasks). Derived on read and never stored, so
/// no task is touched and reopening shows the real value again. Screens get
/// it through `ref.projectProgress(project)` (`projects_providers.dart`);
/// never show `projectTaskProgressProvider` directly.
int effectiveProgress(Project project, {required int taskProgress}) =>
    project.isCompleted ? 100 : taskProgress;

/// Task-based project progress (FR-2.5): the share of the project's tasks
/// that are completed, as a whole percentage (rounded down, so 100 means
/// every task is done). A project with no tasks is 0%. Shown only through
/// [effectiveProgress].
int computeProgress(Iterable<TaskStatus> taskStatuses) {
  var total = 0;
  var completed = 0;
  for (final status in taskStatuses) {
    total++;
    if (status == TaskStatus.completed) completed++;
  }
  if (total == 0) return 0;
  return (completed * 100) ~/ total;
}
