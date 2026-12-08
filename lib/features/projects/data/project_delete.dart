import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Most deletes in one batch (Firestore allows 500 writes; 400 leaves
/// room). The rules read only two documents per batch (the project and
/// my users doc, each cached once), so the access-call limit never binds.
const projectDeleteBatchSize = 400;

/// What a project delete has to remove, as document paths.
abstract class ProjectDeleteStore {
  /// The ids of every task in [projectId].
  Future<List<String>> taskIds(String projectId);

  /// Every document stored under one task (comments, history).
  Future<List<String>> taskChildPaths(String projectId, String taskId);

  /// Deletes [paths] in one atomic batch.
  Future<void> deleteBatch(List<String> paths);
}

/// [paths] in consecutive chunks of at most [size].
List<List<String>> chunkPaths(
  List<String> paths, {
  int size = projectDeleteBatchSize,
}) => [
  for (var i = 0; i < paths.length; i += size)
    paths.sublist(i, i + size > paths.length ? paths.length : i + size),
];

String projectPath(String projectId) => 'projects/$projectId';

String taskPath(String projectId, String taskId) =>
    'projects/$projectId/tasks/$taskId';

/// The batches a project delete commits, in order: every task's
/// comments / history first, then the tasks, then the project doc **last**
/// on its own. A failure part-way leaves the project in place (still
/// listed, still deletable), and a retry simply finds what's left.
List<List<String>> projectDeletePlan(
  String projectId, {
  required List<String> taskIds,
  required List<String> childPaths,
  int batchSize = projectDeleteBatchSize,
}) => [
  ...chunkPaths(childPaths, size: batchSize),
  ...chunkPaths([
    for (final t in taskIds) taskPath(projectId, t),
  ], size: batchSize),
  [projectPath(projectId)],
];

/// A project delete that stopped part-way ([cause] is the original error).
/// [projectRemoved] is false: the project doc is always the last write.
class ProjectDeleteException implements Exception {
  const ProjectDeleteException(this.cause, {required this.deletedSome});

  final Object cause;

  /// Some tasks / comments / history were already removed.
  final bool deletedSome;

  @override
  String toString() => 'ProjectDeleteException($cause)';
}

/// Deletes project [projectId] and everything under it through [store]
/// ([projectDeletePlan]). Safe to repeat: each run re-reads what's left.
/// [onProgress] gets (done, total) batch counts.
Future<void> cascadeDeleteProject(
  ProjectDeleteStore store,
  String projectId, {
  void Function(int done, int total)? onProgress,
}) async {
  var committed = 0;
  try {
    final tasks = await store.taskIds(projectId);
    final children = <String>[];
    // A few task subcollection reads at a time.
    for (var i = 0; i < tasks.length; i += 10) {
      final group = tasks.skip(i).take(10);
      for (final paths in await Future.wait([
        for (final t in group) store.taskChildPaths(projectId, t),
      ])) {
        children.addAll(paths);
      }
    }
    final plan = projectDeletePlan(
      projectId,
      taskIds: tasks,
      childPaths: children,
    );
    onProgress?.call(0, plan.length);
    for (final batch in plan) {
      await store.deleteBatch(batch);
      committed++;
      onProgress?.call(committed, plan.length);
    }
  } catch (e) {
    throw ProjectDeleteException(e, deletedSome: committed > 0);
  }
}

/// A short, clear message for a failed delete (never the raw error).
String projectDeleteErrorMessage(Object error) {
  final cause = error is ProjectDeleteException ? error.cause : error;
  final partial = error is ProjectDeleteException && error.deletedSome
      ? ' Some tasks were already removed; tap Delete again to finish.'
      : '';
  final base = switch (cause) {
    FirebaseException(code: 'permission-denied') =>
      "You don't have permission to delete this project. Only its Admin "
          'can.',
    FirebaseException(code: 'unavailable' || 'deadline-exceeded') ||
    TimeoutException() =>
      'No connection to the server. Check your internet and try again.',
    FirebaseException(code: 'not-found') => 'This project was already deleted.',
    _ => "Couldn't delete the project. Please try again.",
  };
  return '$base$partial';
}

/// The Firestore side of [ProjectDeleteStore].
class FirestoreProjectDeleteStore implements ProjectDeleteStore {
  FirestoreProjectDeleteStore(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<List<String>> taskIds(String projectId) async {
    final snap = await _firestore.collection('projects/$projectId/tasks').get();
    return [for (final d in snap.docs) d.id];
  }

  @override
  Future<List<String>> taskChildPaths(String projectId, String taskId) async {
    final task = taskPath(projectId, taskId);
    final snaps = await Future.wait([
      _firestore.collection('$task/comments').get(),
      _firestore.collection('$task/history').get(),
    ]);
    return [
      for (final s in snaps)
        for (final d in s.docs) d.reference.path,
    ];
  }

  @override
  Future<void> deleteBatch(List<String> paths) {
    final batch = _firestore.batch();
    for (final p in paths) {
      batch.delete(_firestore.doc(p));
    }
    return batch.commit();
  }
}
