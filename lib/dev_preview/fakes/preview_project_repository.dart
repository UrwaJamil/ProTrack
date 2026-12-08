import 'package:firebase_core/firebase_core.dart';

import '../../features/auth/data/app_user.dart';
import '../../features/projects/data/project.dart';
import '../../features/projects/data/project_delete.dart';
import '../../features/projects/data/project_repository.dart';
import 'live_store.dart';
import 'preview_task_activity_repository.dart';
import 'preview_task_repository.dart';

/// In-memory [ProjectRepository] for the dev preview. Member changes go
/// through the same pure [addMemberChange] / [removeMemberChange] the real
/// repository uses.
class PreviewProjectRepository implements ProjectRepository {
  PreviewProjectRepository(
    Iterable<Project> initial,
    this._tasks, {
    this.currentUid,
    this.isAdmin,
  }) {
    for (final p in initial) {
      _projects[p.id] = p;
    }
  }

  final PreviewTaskRepository _tasks;

  /// Who is signed in, and whether an account is an Admin, so a delete is
  /// refused like the rules refuse it (null = allow, for simple setups).
  final String? Function()? currentUid;
  final bool Function(String uid)? isAdmin;

  /// Comments / history removed with their tasks (set after construction).
  PreviewTaskActivityRepository? activity;
  final _projects = <String, Project>{};
  final _store = LiveStore();
  var _nextId = 0;

  List<Project> _forUser(String uid) =>
      _projects.values.where((p) => p.members.containsKey(uid)).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Project _copy(
    Project p, {
    String? name,
    String? description,
    DateTime? startDate,
    DateTime? deadline,
    ProjectStatus? status,
    Map<String, UserRole>? members,
  }) => Project(
    id: p.id,
    name: name ?? p.name,
    description: description ?? p.description,
    startDate: startDate ?? p.startDate,
    deadline: deadline ?? p.deadline,
    status: status ?? p.status,
    createdBy: p.createdBy,
    members: members ?? p.members,
    createdAt: p.createdAt,
    completedAt: p.completedAt,
  );

  /// The live project (null once deleted).
  Project? byId(String id) => _projects[id];

  @override
  Stream<List<Project>> watchProjectsFor(String uid) =>
      _store.watch(() => _forUser(uid));

  @override
  Stream<Project?> watchProject(String id) => _store.watch(() => _projects[id]);

  @override
  Future<String> create({
    required String creatorUid,
    required String name,
    required String description,
    required DateTime startDate,
    required DateTime deadline,
  }) async {
    final id = 'new${_nextId++}proj';
    _projects[id] = Project(
      id: id,
      name: name,
      description: description,
      startDate: startDate,
      deadline: deadline,
      status: ProjectStatus.active,
      createdBy: creatorUid,
      members: {creatorUid: UserRole.leader},
      createdAt: DateTime.now(),
    );
    _store.notify();
    return id;
  }

  @override
  Future<void> updateDetails(
    String id, {
    required String name,
    required String description,
    required DateTime startDate,
    required DateTime deadline,
  }) async {
    _projects[id] = _copy(
      _projects[id]!,
      name: name,
      description: description,
      startDate: startDate,
      deadline: deadline,
    );
    _store.notify();
  }

  @override
  Future<void> setStatus(String id, ProjectStatus status) async {
    _projects[id] = _copy(_projects[id]!, status: status);
    _store.notify();
  }

  @override
  Future<void> markCompleted(String id) async {
    _projects[id] = _projects[id]!.withStatus(
      ProjectStatus.completed,
      completedAt: DateTime.now(),
    );
    _store.notify();
  }

  @override
  Future<void> reopen(String id) async {
    _projects[id] = _projects[id]!.withStatus(ProjectStatus.active);
    _store.notify();
  }

  /// Mirrors the rules: only a leader of the project whose account is an
  /// Admin may delete it (and its tasks / comments / history), any status.
  void _checkCanDelete(String id) {
    final uid = currentUid?.call();
    if (currentUid == null) return;
    final p = _projects[id];
    final ok =
        uid != null &&
        p != null &&
        p.members[uid] == UserRole.leader &&
        (isAdmin?.call(uid) ?? true);
    if (!ok) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'preview: only the project\'s Admin may delete it',
      );
    }
  }

  @override
  Future<void> delete(
    String id, {
    void Function(int done, int total)? onProgress,
  }) => cascadeDeleteProject(
    _PreviewDeleteStore(this),
    id,
    onProgress: onProgress,
  );

  void _removeProject(String id) {
    _projects.remove(id);
    _store.notify();
  }

  @override
  Future<void> addMember(String projectId, String uid) async =>
      _apply(projectId, addMemberChange(_projects[projectId]!, uid));

  @override
  Future<void> removeMember(String projectId, String uid) async {
    _apply(projectId, removeMemberChange(_projects[projectId]!, uid));
    _tasks.unassign(projectId, uid);
  }

  void _apply(String projectId, MemberChange change) {
    _projects[projectId] = _copy(
      _projects[projectId]!,
      members: {
        for (final e in change.members.entries)
          e.key: UserRole.fromValue(e.value),
      },
    );
    _store.notify();
  }
}

/// The preview side of [ProjectDeleteStore]: the same plan (children,
/// tasks, project last) and the same refusals as the rules.
class _PreviewDeleteStore implements ProjectDeleteStore {
  _PreviewDeleteStore(this.repo);

  final PreviewProjectRepository repo;

  @override
  Future<List<String>> taskIds(String projectId) async =>
      repo._tasks.taskIdsOf(projectId);

  @override
  Future<List<String>> taskChildPaths(String projectId, String taskId) async =>
      repo.activity?.childPaths(projectId, taskId) ?? const [];

  @override
  Future<void> deleteBatch(List<String> paths) async {
    final projectId = paths.first.split('/')[1];
    repo._checkCanDelete(projectId);
    for (final path in paths) {
      final parts = path.split('/');
      if (parts.length == 2) {
        repo._removeProject(parts[1]);
      } else if (parts.length == 4) {
        repo._tasks.removeTask(parts[1], parts[3]);
      } else {
        repo.activity?.removeChild(path);
      }
    }
  }
}
