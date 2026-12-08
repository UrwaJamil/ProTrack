import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../../auth/data/user_repository.dart';
import '../../tasks/application/tasks_providers.dart';
import '../data/project.dart';
import '../data/project_repository.dart';

import 'progress.dart';
import 'project_filters.dart';

/// The signed-in user's uid, or null while signed out.
final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authControllerProvider.select((s) => s.user?.uid)),
);

/// "Now", overridable in tests so overdue/days-left are deterministic.
final todayProvider = Provider<DateTime>((ref) => DateTime.now());

/// Shown where something refers to a project I can no longer read: it
/// was deleted (an Admin may delete any project) or I was removed.
const unavailableProjectName = 'Project unavailable';

/// Names of the projects I can read, by id; `null` while loading or on
/// error (so nothing is labelled "unavailable" by mistake).
final projectNamesProvider = Provider<Map<String, String>?>((ref) {
  final projects = ref.watch(myProjectsProvider).value;
  if (projects == null) return null;
  return {for (final p in projects) p.id: p.name};
});

/// The name for [projectId]: '' while names load or with no project id,
/// [unavailableProjectName] when it isn't one of my projects any more.
String projectLabel(Map<String, String>? names, String projectId) {
  if (names == null || projectId.isEmpty) return '';
  return names[projectId] ?? unavailableProjectName;
}

/// Every project the signed-in user belongs to, newest first (FR-2.4).
final myProjectsProvider = StreamProvider<List<Project>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(projectRepositoryProvider).watchProjectsFor(uid);
});

/// One project, live; `null` once deleted or if it never existed.
final projectProvider = StreamProvider.family<Project?, String>(
  (ref, id) => ref.watch(projectRepositoryProvider).watchProject(id),
);

/// The RAW task-based progress (FR-2.5) of a project, from its live task
/// statuses: 0% while the tasks are still loading (or failed to load), and
/// for a project with no tasks. It ignores the project's status, so never
/// show it directly: use `ref.projectProgress(project)` below, which
/// applies [effectiveProgress] (completed → 100 %).
final projectTaskProgressProvider = Provider.family<int, String>((
  ref,
  projectId,
) {
  final tasks = ref.watch(projectTasksProvider(projectId)).value ?? const [];
  return computeProgress(tasks.map((t) => t.status));
});

/// `ref.projectProgress(project)`: the progress every widget shows, filters
/// and sorts by ([effectiveProgress]: completed → 100 %, otherwise the
/// project's task progress, live).
extension ProjectProgressWidgetRef on WidgetRef {
  int projectProgress(Project project) => effectiveProgress(
    project,
    taskProgress: watch(projectTaskProgressProvider(project.id)),
  );
}

/// The same for providers.
extension ProjectProgressRef on Ref {
  int projectProgress(Project project) => effectiveProgress(
    project,
    taskProgress: watch(projectTaskProgressProvider(project.id)),
  );
}

class ProjectFilterController extends Notifier<ProjectFilter> {
  @override
  ProjectFilter build() => ProjectFilter.all;

  void select(ProjectFilter filter) => state = filter;
}

final projectFilterProvider =
    NotifierProvider<ProjectFilterController, ProjectFilter>(
      ProjectFilterController.new,
    );

class ProjectScopeController extends Notifier<ProjectScope> {
  @override
  ProjectScope build() => ProjectScope.all;

  void select(ProjectScope scope) => state = scope;
}

final projectScopeProvider =
    NotifierProvider<ProjectScopeController, ProjectScope>(
      ProjectScopeController.new,
    );

/// Stable family key for a set of uids.
String profilesKey(Iterable<String> uids) =>
    (uids.toSet().toList()..sort()).join(',');

/// Profiles (names for avatars, member rows) by uid. Key with
/// [profilesKey] so the same set of people shares one fetch.
final userProfilesProvider =
    FutureProvider.family<Map<String, AppUser>, String>((ref, key) {
      if (key.isEmpty) return Future.value(const {});
      return ref.watch(userRepositoryProvider).fetchMany(key.split(','));
    });

/// The user's projects split into active / overdue / completed / archived
/// ([splitProjects]); empty while loading. The Completed projects screen
/// and Home's Completed box read [ProjectSplit.completed] from here, and
/// the Home list uses the same [splitProjects], so they can't drift.
final projectSplitProvider = Provider<ProjectSplit>((ref) {
  final projects = ref.watch(myProjectsProvider).value ?? const [];
  return splitProjects(
    projects,
    today: ref.watch(todayProvider),
    progressOf: ref.projectProgress,
  );
});

/// How many projects the Completed projects screen lists (status
/// completed, not archived), for the count on Home's Completed box. 0 while
/// loading.
final completedRecordCountProvider = Provider<int>(
  (ref) => ref.watch(projectSplitProvider).completed.length,
);
