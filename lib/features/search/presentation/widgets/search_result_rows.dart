import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/on_leave_badge.dart';
import '../../../../core/widgets/role_pill.dart';
import '../../../../core/widgets/status_pill.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/data/app_user.dart';
import '../../../chat/application/chat_providers.dart';
import '../../../chat/application/chat_time.dart';
import '../../../chat/presentation/chats_list_body.dart';
import '../../../chat/presentation/widgets/group_avatar.dart';
import '../../../chat/presentation/widgets/unread_count_badge.dart';
import '../../../leave/application/leave_providers.dart';
import '../../../meetings/application/meeting_join.dart';
import '../../../meetings/application/meeting_timing.dart';
import '../../../meetings/application/meetings_providers.dart';
import '../../../meetings/presentation/widgets/meeting_pills.dart';
import '../../../projects/application/project_filters.dart';
import '../../../projects/application/projects_providers.dart';
import '../../../projects/data/project.dart';
import '../../../projects/presentation/widgets/project_status_badge.dart';
import '../../../tasks/application/task_filters.dart';
import '../../../tasks/presentation/widgets/task_status_badge.dart';
import '../../../team/application/team_providers.dart';
import '../../application/search_candidates.dart';
import '../../application/search_engine.dart';
import 'search_highlight.dart';

/// The icon of each section / row kind.
IconData searchKindIcon(SearchKind kind) => switch (kind) {
  SearchKind.projects => Icons.folder_outlined,
  SearchKind.tasks => Icons.task_alt,
  SearchKind.people => Icons.person_outline,
  SearchKind.meetings => Icons.videocam_outlined,
  SearchKind.chats => Icons.chat_bubble_outline,
};

/// The accent of each kind ([SearchColors]).
Color searchKindColor(ThemeData theme, SearchKind kind) {
  final c = theme.searchColors;
  return switch (kind) {
    SearchKind.projects => c.projects,
    SearchKind.tasks => c.tasks,
    SearchKind.people => c.people,
    SearchKind.meetings => c.meetings,
    SearchKind.chats => c.chats,
  };
}

/// The kind's icon in a circle tinted with its accent.
class SearchKindIcon extends StatelessWidget {
  const SearchKindIcon({super.key, required this.kind, this.size = 40});

  final SearchKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = searchKindColor(Theme.of(context), kind);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        shape: BoxShape.circle,
      ),
      child: Icon(searchKindIcon(kind), size: size * 0.5, color: color),
    );
  }
}

/// A flat result row (like the chat rows): leading, highlighted title,
/// detail lines, optional trailing; the whole row opens the result.
class SearchResultRow extends StatelessWidget {
  const SearchResultRow({
    super.key,
    required this.leading,
    required this.title,
    required this.query,
    required this.onTap,
    this.lines = const [],
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String query;
  final List<Widget> lines;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(dimension: 40, child: leading),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HighlightedText(
                    title,
                    query: query,
                    maxLines: 2,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  for (final line in lines) ...[
                    const SizedBox(height: 4),
                    line,
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

TextStyle? _muted(ThemeData theme) => theme.textTheme.bodySmall?.copyWith(
  color: theme.colorScheme.onSurfaceVariant,
);

Widget _pills(List<Widget> pills) => Wrap(
  spacing: 6,
  runSpacing: 4,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: pills,
);

/// Project: status pill, PRJ code, progress; opens the project.
class ProjectResultRow extends ConsumerWidget {
  const ProjectResultRow({
    super.key,
    required this.project,
    required this.query,
    required this.onTap,
  });

  final Project project;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = ref.projectProgress(project);
    final overdue = isOverdue(
      project,
      today: ref.watch(todayProvider),
      progress: progress,
    );
    return SearchResultRow(
      leading: const SearchKindIcon(kind: SearchKind.projects),
      title: project.name,
      query: query,
      onTap: onTap,
      lines: [
        _pills([
          ProjectStatusBadge(
            kind: ProjectBadgeKind.of(project, overdue: overdue),
          ),
          LabelPill(label: project.shortId),
          Text('$progress%', style: _muted(theme)),
        ]),
      ],
    );
  }
}

/// Task: project name, status, due date, assignees; opens the task.
class TaskResultRow extends ConsumerWidget {
  const TaskResultRow({
    super.key,
    required this.row,
    required this.people,
    required this.query,
    required this.onTap,
  });

  final TeamTask row;
  final Map<String, AppUser> people;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final task = row.task;
    final overdue = isTaskOverdue(task, today: ref.watch(todayProvider));
    return SearchResultRow(
      leading: const SearchKindIcon(kind: SearchKind.tasks),
      title: task.title,
      query: query,
      onTap: onTap,
      trailing: task.assignedTo.isEmpty
          ? null
          : AvatarStack(
              size: 26,
              people: [
                for (final uid in task.assignedTo)
                  (uid: uid, name: people[uid]?.name ?? ''),
              ],
            ),
      lines: [
        Text(
          row.project.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w700,
          ),
        ),
        _pills([
          TaskStatusBadge(status: task.status),
          if (overdue)
            const OverdueBadge()
          else
            LabelPill(
              key: const ValueKey('search-task-due'),
              label: 'Due ${formatDate(task.deadline)}',
            ),
        ]),
      ],
    );
  }
}

/// Person: photo, name, email, Admin / Member, On leave. Admins get a
/// trailing chat button ([onChat]).
class PersonResultRow extends ConsumerWidget {
  const PersonResultRow({
    super.key,
    required this.row,
    required this.query,
    required this.onTap,
    this.onChat,
  });

  final PersonRow row;
  final String query;
  final VoidCallback onTap;
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final u = row.user;
    final onLeave = ref.watch(onLeaveTodayProvider).contains(u.uid);
    return SearchResultRow(
      leading: UserAvatar.user(u, size: 40),
      title: row.isMe ? '${u.name} (You)' : u.name,
      query: query,
      onTap: onTap,
      trailing: onChat == null
          ? null
          : IconButton(
              key: ValueKey('search-chat-${u.uid}'),
              tooltip: 'Message ${u.name}',
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: onChat,
            ),
      lines: [
        HighlightedText(u.email, query: query, style: _muted(theme)),
        _pills([
          RolePill(role: u.defaultRole),
          if (onLeave) const OnLeaveBadge(),
        ]),
      ],
    );
  }
}

/// Meeting: when, project, In ProTrack / Live now / Starting soon.
class MeetingResultRow extends ConsumerWidget {
  const MeetingResultRow({
    super.key,
    required this.row,
    required this.query,
    required this.onTap,
  });

  final MeetingRow row;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final m = row.meeting;
    final now = ref.watch(meetingClockProvider)();
    final live = isMeetingLive(m, now: now);
    final soon = !live && isStartingSoon(m, now: now);
    final when = formatMeetingShort(m.startAt, now: now);
    return SearchResultRow(
      leading: const SearchKindIcon(kind: SearchKind.meetings),
      title: m.title,
      query: query,
      onTap: onTap,
      lines: [
        Text(
          [when, ?row.projectName].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _muted(theme),
        ),
        if (m.inApp || live || soon)
          _pills([
            if (live) const LiveNowPill(),
            if (soon) const MeetingTimingPill(startingSoon: true),
            if (m.inApp) const InAppMeetingPill(),
          ]),
      ],
    );
  }
}

/// Chat: avatar, name, last message preview, time, unread badge.
class ChatResultRow extends ConsumerWidget {
  const ChatResultRow({
    super.key,
    required this.row,
    required this.people,
    required this.query,
    required this.onTap,
  });

  final ChatRow row;
  final Map<String, AppUser> people;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final me = ref.watch(currentUidProvider) ?? '';
    final c = row.conversation;
    final now = ref.watch(chatClockProvider)();
    final at = c.lastMessageAt;
    final unread = c.isSelf ? 0 : c.unreadFor(me);
    final other = row.otherUid;
    return SearchResultRow(
      leading: other == null
          ? const GroupAvatar(size: 40)
          : UserAvatar.maybeUser(
              people[other],
              uid: other,
              name: row.name,
              size: 40,
            ),
      title: row.name,
      query: query,
      onTap: onTap,
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            at == null ? 'now' : relativeChatTime(at, now: now),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (unread > 0) ...[
            const SizedBox(height: 4),
            UnreadCountBadge(count: unread),
          ],
        ],
      ),
      lines: [
        HighlightedText(
          chatPreview(c, me: me, names: people),
          query: query,
          maxLines: 1,
          style: _muted(theme),
        ),
      ],
    );
  }
}
