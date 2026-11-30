import '../data/project.dart';
import 'project_filters.dart';

/// Home's "Completed projects". There's no separate completed status
/// (projects are active or archived; progress is computed from tasks), so
/// the record is:
/// - [finished]: not archived, every task completed (progress 100);
/// - [archived]: archived projects (the existing archive).
/// Each newest deadline first. The main Home list is unchanged.
typedef CompletedProjects = ({List<Project> finished, List<Project> archived});

CompletedProjects completedProjects(
  Iterable<Project> projects, {
  required ProgressOf progressOf,
}) {
  int newestFirst(Project a, Project b) => b.deadline.compareTo(a.deadline);
  return (
    finished: [
      for (final p in projects)
        if (!p.isArchived && progressOf(p) >= 100) p,
    ]..sort(newestFirst),
    archived: [
      for (final p in projects)
        if (p.isArchived) p,
    ]..sort(newestFirst),
  );
}

/// The "N active" count next to the Projects heading: non-archived and not
/// overdue (the Active chip).
int activeCount(Map<ProjectFilter, int> counts) =>
    counts[ProjectFilter.active] ?? 0;
