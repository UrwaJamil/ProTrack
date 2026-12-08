import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/app_user.dart';
import '../../auth/data/user_repository.dart';
import 'project.dart';
import 'project_delete.dart';

final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => ProjectRepository(ref.watch(firestoreProvider)),
);

/// `projects/{pid}` CRUD. Permissions are enforced by Firestore rules
/// (leader-only writes); callers check [ProjectPermissions] for the UI.
class ProjectRepository {
  ProjectRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _projects =>
      _firestore.collection('projects');

  /// Every project [uid] belongs to, newest first. Sorted here rather than
  /// with `orderBy`, which with `array-contains` would need a composite
  /// index.
  Stream<List<Project>> watchProjectsFor(String uid) =>
      _projects.where('memberIds', arrayContains: uid).snapshots().map((snap) {
        final projects = [
          for (final doc in snap.docs) Project.fromMap(doc.id, doc.data()),
        ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return projects;
      });

  /// `null` once the project is deleted (or never existed).
  Stream<Project?> watchProject(String id) =>
      _projects.doc(id).snapshots().map((doc) {
        final data = doc.data();
        return data == null ? null : Project.fromMap(doc.id, data);
      });

  /// Creates a project with [creatorUid] as its only member and Admin.
  /// Returns the new project's id.
  Future<String> create({
    required String creatorUid,
    required String name,
    required String description,
    required DateTime startDate,
    required DateTime deadline,
  }) async {
    final doc = _projects.doc();
    final project = Project(
      id: doc.id,
      name: name,
      description: description,
      startDate: startDate,
      deadline: deadline,
      status: ProjectStatus.active,
      createdBy: creatorUid,
      members: {creatorUid: UserRole.leader},
      createdAt: DateTime.now(),
    );
    await doc.set({
      ...project.toCreateMap(),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Future<void> updateDetails(
    String id, {
    required String name,
    required String description,
    required DateTime startDate,
    required DateTime deadline,
  }) => _projects.doc(id).update({
    'name': name,
    'description': description,
    'startDate': Timestamp.fromDate(startDate),
    'deadline': Timestamp.fromDate(deadline),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> setStatus(String id, ProjectStatus status) =>
      _projects.doc(id).update({
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// "Mark as completed": status `completed` + `completedAt`, nothing else
  /// (tasks and members are untouched). The rules allow it only from
  /// `active`, and only for a leader of the project.
  Future<void> markCompleted(String id) => _projects.doc(id).update({
    'status': ProjectStatus.completed.value,
    'completedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// "Reopen project": back to `active`, with `completedAt` removed.
  Future<void> reopen(String id) => _projects.doc(id).update({
    'status': ProjectStatus.active.value,
    'completedAt': FieldValue.delete(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Deletes the project with everything under it, in any status and
  /// whatever its tasks' state ([cascadeDeleteProject]): every task's
  /// comments / history, then the tasks, in batches of up to 400, then the
  /// project doc last. Firestore never deletes subcollections with their
  /// parent, so the app does. A failure leaves the project in place and
  /// throws [ProjectDeleteException]; calling again finishes the job.
  /// Rules: the project's leader with an Admin account. Meetings, leave,
  /// notifications and chats that mention the project are kept.
  Future<void> delete(
    String id, {
    void Function(int done, int total)? onProgress,
  }) => cascadeDeleteProject(
    FirestoreProjectDeleteStore(_firestore),
    id,
    onProgress: onProgress,
  );

  Future<void> addMember(String projectId, String uid) =>
      _changeMembers(projectId, (project) => addMemberChange(project, uid));

  /// Removes Member [uid] and, in the same transaction, unassigns them
  /// from every task in the project — otherwise they'd keep seeing those
  /// tasks under My Tasks. The tasks are looked up just before the
  /// transaction (client transactions can't run queries); a task assigned
  /// to them in that instant would keep a stale assignee, which the rules
  /// leave powerless (writes require project membership).
  Future<void> removeMember(String projectId, String uid) async {
    final assigned = await _projects
        .doc(projectId)
        .collection('tasks')
        .where('assignedTo', arrayContains: uid)
        .get();
    await _changeMembers(
      projectId,
      (project) => removeMemberChange(project, uid),
      alsoUpdate: (tx) {
        for (final task in assigned.docs) {
          tx.update(task.reference, {
            'assignedTo': FieldValue.arrayRemove([uid]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      },
    );
  }

  /// Read-modify-write in a transaction so concurrent changes by two
  /// Admins can't drop each other's edits; `members` and `memberIds` are
  /// always written together. [alsoUpdate] adds writes to the same
  /// transaction.
  Future<void> _changeMembers(
    String projectId,
    MemberChange Function(Project project) change, {
    void Function(Transaction tx)? alsoUpdate,
  }) => _firestore.runTransaction((tx) async {
    final ref = _projects.doc(projectId);
    final snap = await tx.get(ref);
    final data = snap.data();
    if (data == null) throw StateError('Project $projectId no longer exists');
    final next = change(Project.fromMap(snap.id, data));
    tx.update(ref, {
      'members': next.members,
      'memberIds': next.memberIds,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    alsoUpdate?.call(tx);
  });
}
