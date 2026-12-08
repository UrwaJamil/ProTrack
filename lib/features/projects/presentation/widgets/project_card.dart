import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../data/project.dart';
import 'project_progress_bar.dart';
import 'project_status_badge.dart';

enum _CardAction { open, edit, markCompleted, reopen, toggleArchive, delete }

/// One project in the overview list: status + short id, overflow menu,
/// name, two-line description, progress, deadline and member avatars.
class ProjectCard extends StatelessWidget {
  const ProjectCard({
    super.key,
    required this.project,
    required this.progress,
    required this.overdue,
    required this.people,
    required this.canManage,
    required this.onOpen,
    this.canReopen = false,
    this.canDelete = false,
    this.onEdit,
    this.onMarkCompleted,
    this.onReopen,
    this.onToggleArchive,
    this.onDelete,
  });

  final Project project;
  final int progress;
  final bool overdue;
  final List<({String uid, String name})> people;

  /// Whether the viewer is an Admin of this project: Edit and Mark as
  /// completed (active projects), Archive / Restore (not completed).
  final bool canManage;

  /// "Reopen project" on a completed project (its Admins only; also
  /// offered on the otherwise read-only Completed projects screen).
  final bool canReopen;

  /// "Delete project" (red, last): an Admin account leading this project,
  /// in any status (active, overdue, completed, archived).
  final bool canDelete;
  final VoidCallback onOpen;
  final VoidCallback? onEdit;
  final VoidCallback? onMarkCompleted;
  final VoidCallback? onReopen;
  final VoidCallback? onToggleArchive;
  final VoidCallback? onDelete;

  ProjectBadgeKind get _badge => ProjectBadgeKind.of(project, overdue: overdue);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const radius = BorderRadius.all(Radius.circular(20));
    // Home style: surface (white in light), 20 px radius, the card shadow
    // ([AppShadows.card]) on the outermost box, following the radius.
    final edge = theme.homeColors.cardBorder ?? theme.appShadows.cardOutline;
    return DecoratedBox(
      key: const ValueKey('project-card-shadow'),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: theme.appShadows.card,
      ),
      child: Material(
        color: colors.surface,
        // Dark: the hairline border; light: the subtle 1 px edge. Material
        // paints the shape's side on top of its content, outside the clip,
        // so the ink / content can't cover it.
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: edge == null
              ? BorderSide.none
              : BorderSide(color: edge, width: theme.homeColors.borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 6, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    // Badge + short id wrap under each other on narrow
                    // screens / large text instead of overflowing.
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          IntrinsicWidth(
                            child: ProjectStatusBadge(kind: _badge),
                          ),
                          Text(
                            project.shortId,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _menu(theme.homeColors),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: _body(theme),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(ThemeData theme) {
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        Text(
          project.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (project.description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            project.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 14),
        ProjectProgressBar(progress: progress, overdue: overdue),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _DueDate(date: project.deadline, overdue: overdue),
              ),
            ),
            AvatarStack(people: people),
          ],
        ),
      ],
    );
  }

  Widget _menu(HomeColors home) {
    // Dark mode: a vertical three-dot icon in the muted text color.
    return PopupMenuButton<_CardAction>(
      tooltip: 'More actions for ${project.name}',
      icon: home.cardMenu == null
          ? const Icon(Icons.more_horiz)
          : Icon(Icons.more_vert, color: home.cardMenu),
      onSelected: (action) => switch (action) {
        _CardAction.open => onOpen(),
        _CardAction.edit => onEdit?.call(),
        _CardAction.markCompleted => onMarkCompleted?.call(),
        _CardAction.reopen => onReopen?.call(),
        _CardAction.toggleArchive => onToggleArchive?.call(),
        _CardAction.delete => onDelete?.call(),
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: _CardAction.open,
          child: Text('View details'),
        ),
        if (canManage && project.isActive) ...[
          const PopupMenuItem(value: _CardAction.edit, child: Text('Edit')),
          const PopupMenuItem(
            value: _CardAction.markCompleted,
            child: Text('Mark as completed'),
          ),
        ],
        if (canReopen && project.isCompleted)
          const PopupMenuItem(
            value: _CardAction.reopen,
            child: Text('Reopen project'),
          ),
        if (canManage && !project.isCompleted)
          PopupMenuItem(
            value: _CardAction.toggleArchive,
            child: Text(project.isArchived ? 'Restore' : 'Archive'),
          ),
        if (canDelete) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            key: const ValueKey('project-card-delete'),
            value: _CardAction.delete,
            child: Text(
              'Delete project',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ],
    );
  }
}

/// The deadline: a calendar icon + date (red and bold when overdue); in
/// dark mode inside a small raised chip (`HomeColors.dueChip*`).
class _DueDate extends StatelessWidget {
  const _DueDate({required this.date, required this.overdue});

  final DateTime date;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final home = theme.homeColors;
    final chip = home.dueChipBackground;
    final color = overdue
        ? colors.error
        : home.dueChipForeground ?? colors.onSurfaceVariant;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.calendar_today_outlined, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            formatDate(date),
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: overdue ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    if (chip == null) return content;
    return Container(
      key: const ValueKey('project-due-chip'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: chip,
        borderRadius: BorderRadius.circular(999),
        border: home.cardBorder == null
            ? null
            : Border.all(color: home.cardBorder!, width: home.borderWidth),
      ),
      child: content,
    );
  }
}
