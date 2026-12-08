import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/state_views.dart';
import '../../tasks/presentation/widgets/project_tasks_section.dart';
import '../application/project_filters.dart';
import '../application/project_permissions.dart';
import '../application/projects_providers.dart';
import '../data/project.dart';
import 'project_ui_actions.dart';
import 'widgets/assign_member_search.dart';
import 'widgets/delete_project_dialog.dart';
import 'widgets/project_status_badge.dart';
import 'widgets/project_summary_card.dart';
import 'widgets/team_members_section.dart';

/// One project, for both dashboards (`/leader/projects/:id` and
/// `/member/projects/:id`). What's editable comes from the project's own
/// `members` map, not the route: its Admins get Edit, "+ Add", member
/// removal and the email search; everyone else gets the read-only view.
/// [adminView] only says which dashboard's routes to link to.
class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({
    super.key,
    required this.projectId,
    this.adminView = false,
  });

  final String projectId;
  final bool adminView;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider) ?? '';
    final async = ref.watch(projectProvider(projectId));
    final project = async.value;
    final permissions = project == null
        ? null
        : ProjectPermissions(project, uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Project Details'),
        actions: [
          if (permissions?.canEditDetails ?? false)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context)
                      .appBarTheme
                      .foregroundColor,
                ),
                onPressed: () =>
                    context.push('/leader/projects/$projectId/edit'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
            ),
          if (permissions != null &&
              (permissions.canMarkCompleted ||
                  permissions.canReopen ||
                  canDeleteProject(ref, permissions)))
            _StatusMenu(
              project: permissions.project,
              permissions: permissions,
              canDelete: canDeleteProject(ref, permissions),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // Includes losing access (removed from the project): the rules
        // then refuse the read.
        error: (_, _) => ErrorState(
          message:
              "We couldn't load this project. You may no longer have "
              'access to it.',
          onRetry: () => ref.invalidate(projectProvider(projectId)),
        ),
        data: (project) => project == null
            ? const EmptyState(
                icon: Icons.search_off,
                title: 'Project not found',
                message: 'It may have been deleted.',
              )
            : _Details(
                project: project,
                permissions: permissions!,
                adminView: adminView,
              ),
      ),
    );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({
    required this.project,
    required this.permissions,
    required this.adminView,
  });

  final Project project;
  final ProjectPermissions permissions;
  final bool adminView;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final permissions = widget.permissions;
    final today = ref.watch(todayProvider);
    final progress = ref.projectProgress(project);
    final overdue = isOverdue(project, today: today, progress: progress);
    final manage = permissions.canManageMembers;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Row(
              children: [
                ProjectStatusBadge(
                  kind: ProjectBadgeKind.of(project, overdue: overdue),
                ),
                const SizedBox(width: 8),
                LabelPill(label: project.shortId),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              project.name,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (project.isCompleted) ...[
              const SizedBox(height: 6),
              Text(
                key: const ValueKey('project-completed-note'),
                [
                  if (project.completedAt != null)
                    'Completed on ${formatDate(project.completedAt!)}.',
                  'Read-only until an Admin reopens it.',
                ].join(' '),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            ProjectSummaryCard(
              project: project,
              progress: progress,
              today: today,
            ),
            const SizedBox(height: 24),
            ProjectTasksSection(
              project: project,
              uid: permissions.uid,
              adminView: widget.adminView,
            ),
            const SizedBox(height: 24),
            TeamMembersSection(
              project: project,
              permissions: permissions,
              onAdd: manage ? _searchFocus.requestFocus : null,
            ),
            if (manage) ...[
              const SizedBox(height: 24),
              AssignMemberSearch(project: project, focusNode: _searchFocus),
            ],
          ],
        ),
      ),
    );
  }
}

enum _StatusAction { markCompleted, reopen, delete }

/// The app bar's "..." menu for the project's Admins: "Mark as completed"
/// on an active project, "Reopen project" on a completed one. Members never
/// see it.
class _StatusMenu extends ConsumerWidget {
  const _StatusMenu({
    required this.project,
    required this.permissions,
    required this.canDelete,
  });

  final Project project;
  final ProjectPermissions permissions;
  final bool canDelete;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final router = GoRouter.of(context);
    if (await deleteProjectFlow(context, ref, project)) {
      router.go('/leader/projects');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<_StatusAction>(
      key: const ValueKey('project-detail-menu'),
      tooltip: 'More actions for ${project.name}',
      icon: const Icon(Icons.more_vert),
      onSelected: (action) => switch (action) {
        _StatusAction.markCompleted => markProjectCompleted(
          context,
          ref,
          project,
        ),
        _StatusAction.reopen => reopenProject(context, ref, project),
        _StatusAction.delete => _delete(context, ref),
      },
      itemBuilder: (context) => [
        if (permissions.canMarkCompleted)
          const PopupMenuItem(
            value: _StatusAction.markCompleted,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.task_alt),
              title: Text('Mark as completed'),
            ),
          ),
        if (permissions.canReopen)
          const PopupMenuItem(
            value: _StatusAction.reopen,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.replay),
              title: Text('Reopen project'),
            ),
          ),
        if (canDelete) ...[
          if (permissions.canMarkCompleted || permissions.canReopen)
            const PopupMenuDivider(),
          PopupMenuItem(
            key: const ValueKey('project-detail-delete'),
            value: _StatusAction.delete,
            child: Builder(
              builder: (context) {
                final error = Theme.of(context).colorScheme.error;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline, color: error),
                  title: Text('Delete project', style: TextStyle(color: error)),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
