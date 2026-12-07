import '../../auth/data/app_user.dart';
import '../data/project.dart';

/// What [uid] may do with [project]. Decided by the project's own
/// `members` map (CLAUDE.md decision 1), never by the user's default role
/// or the current route — an Admin added as a Member to someone else's
/// project gets the read-only view. Firestore rules enforce the same
/// leader-only writes server-side.
class ProjectPermissions {
  const ProjectPermissions(this.project, this.uid);

  final Project project;
  final String uid;

  bool get isMember => project.members.containsKey(uid);

  /// A project Admin (`leader` in `members`).
  bool get isLeader => project.members[uid] == UserRole.leader;

  /// Edit name/description/dates. Archived and completed projects are
  /// read-only until restored / reopened.
  bool get canEditDetails => isLeader && project.isActive;

  /// Archive an active project or restore an archived one. A completed
  /// project is reopened first (the rules allow no completed ↔ archived
  /// step).
  bool get canArchiveOrRestore => isLeader && !project.isCompleted;

  /// "Mark as completed": a project leader, on an active project.
  bool get canMarkCompleted => isLeader && project.isActive;

  /// "Reopen project": a project leader, on a completed project.
  bool get canReopen => isLeader && project.isCompleted;

  bool get canDelete => isLeader;

  bool get canManageMembers => isLeader && project.isActive;

  bool canAddMember(String targetUid) =>
      canManageMembers && !project.members.containsKey(targetUid);

  /// Only plain Members can be removed — never an Admin, and never the
  /// project's creator.
  bool canRemoveMember(String targetUid) =>
      canManageMembers &&
      targetUid != project.createdBy &&
      project.members[targetUid] == UserRole.member;
}
