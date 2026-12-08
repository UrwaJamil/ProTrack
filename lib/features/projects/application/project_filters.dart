import '../data/project.dart';

/// Strips the time, in UTC so day arithmetic ignores DST shifts.
DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Whole days from [today] until [deadline]: 0 = due today, negative =
/// that many days overdue.
int daysRemaining(DateTime deadline, DateTime today) =>
    dateOnly(deadline).difference(dateOnly(today)).inDays;

/// Overdue is computed on read, never stored: an active project whose
/// deadline day has passed and that isn't finished.
bool isOverdue(
  Project project, {
  required DateTime today,
  required int progress,
}) =>
    project.isActive &&
    daysRemaining(project.deadline, today) < 0 &&
    progress < 100;

/// The filter chips. All = every live project (status `active`: the main
/// Home list); Active and Overdue split All between them; Archived lists
/// the archived ones. Projects marked completed are in no chip: they live
/// on the Completed projects screen. See [splitProjects].
enum ProjectFilter { all, active, overdue, archived }

/// Where a project belongs. Exactly one per project, so the Home list, the
/// chip counts, the Completed projects screen and the Completed box can't
/// disagree. Archived wins over everything: a project that is archived is
/// never in Completed or the main list, even with a leftover `completedAt`.
enum ProjectBucket { active, overdue, completed, archived }

ProjectBucket projectBucket(
  Project p, {
  required DateTime today,
  required ProgressOf progressOf,
}) {
  if (p.isArchived) return ProjectBucket.archived;
  if (p.isCompleted) return ProjectBucket.completed;
  return isOverdue(p, today: today, progress: progressOf(p))
      ? ProjectBucket.overdue
      : ProjectBucket.active;
}

/// One list of projects split into its buckets ([projectBucket]), each in
/// the input order except [completed] (most recently completed first).
/// The single source for the Home list and chips ([forFilter], [counts])
/// and the Completed projects screen / box ([completed]).
class ProjectSplit {
  ProjectSplit._(
    this.live,
    this.active,
    this.overdue,
    this.completed,
    this.archived,
  );

  /// Active + overdue, in the input order: the main Home list (All).
  final List<Project> live;

  /// Live and not overdue (the Active chip and "N active").
  final List<Project> active;
  final List<Project> overdue;

  /// Status completed and not archived: the Completed projects screen.
  final List<Project> completed;
  final List<Project> archived;

  List<Project> forFilter(ProjectFilter filter) => switch (filter) {
    ProjectFilter.all => live,
    ProjectFilter.active => active,
    ProjectFilter.overdue => overdue,
    ProjectFilter.archived => archived,
  };

  Map<ProjectFilter, int> get counts => {
    for (final f in ProjectFilter.values) f: forFilter(f).length,
  };
}

ProjectSplit splitProjects(
  Iterable<Project> projects, {
  required DateTime today,
  required ProgressOf progressOf,
}) {
  final live = <Project>[];
  final active = <Project>[];
  final overdue = <Project>[];
  final completed = <Project>[];
  final archived = <Project>[];
  for (final p in projects) {
    switch (projectBucket(p, today: today, progressOf: progressOf)) {
      case ProjectBucket.active:
        live.add(p);
        active.add(p);
      case ProjectBucket.overdue:
        live.add(p);
        overdue.add(p);
      case ProjectBucket.completed:
        completed.add(p);
      case ProjectBucket.archived:
        archived.add(p);
    }
  }
  completed.sort(
    (a, b) =>
        (b.completedAt ?? b.deadline).compareTo(a.completedAt ?? a.deadline),
  );
  return ProjectSplit._(live, active, overdue, completed, archived);
}

/// Home's "All Projects" / "My Projects" toggle. For an Admin, mine =
/// projects the user is in but didn't create ([applyScope]); for a Member,
/// mine = projects with at least one task assigned to them
/// ([applyMemberScope]). "All" is every project the user can read.
enum ProjectScope { all, mine }

typedef ProgressOf = int Function(Project project);

/// Whether [p] shows under [filter] (from [projectBucket]).
bool matchesFilter(
  Project p,
  ProjectFilter filter, {
  required DateTime today,
  required ProgressOf progressOf,
}) => switch ((
  filter,
  projectBucket(p, today: today, progressOf: progressOf),
)) {
  (ProjectFilter.all, ProjectBucket.active || ProjectBucket.overdue) => true,
  (ProjectFilter.active, ProjectBucket.active) => true,
  (ProjectFilter.overdue, ProjectBucket.overdue) => true,
  (ProjectFilter.archived, ProjectBucket.archived) => true,
  _ => false,
};

/// The chip counts ([ProjectSplit.counts]).
Map<ProjectFilter, int> filterCounts(
  Iterable<Project> projects, {
  required DateTime today,
  required ProgressOf progressOf,
}) => splitProjects(projects, today: today, progressOf: progressOf).counts;

/// A Member's scope: "My Projects" = the projects in [assignedProjectIds]
/// (those with a task assigned to them).
List<Project> applyMemberScope(
  Iterable<Project> projects,
  ProjectScope scope,
  Set<String> assignedProjectIds,
) => switch (scope) {
  ProjectScope.all => projects.toList(),
  ProjectScope.mine =>
    projects.where((p) => assignedProjectIds.contains(p.id)).toList(),
};

List<Project> applyScope(
  Iterable<Project> projects,
  ProjectScope scope,
  String uid,
) => switch (scope) {
  ProjectScope.all => projects.toList(),
  ProjectScope.mine =>
    projects
        .where((p) => p.members.containsKey(uid) && p.createdBy != uid)
        .toList(),
};
