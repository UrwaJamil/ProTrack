import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../meetings/application/meeting_join.dart';
import '../../meetings/application/meetings_providers.dart';
import '../../meetings/data/meeting.dart';
import '../../meetings/data/meeting_repository.dart';
import '../../projects/application/projects_providers.dart';
import '../application/notification_center_providers.dart';
import '../data/app_notification.dart';
import '../data/notification_repository.dart';
import 'widgets/notification_tile.dart';

/// The notification center (mocks 01 / 03), shown by the
/// `NotificationsScreen` placeholder for both roles: "Notifications" with
/// an "n new" chip, Mark all as read, the list, and a caught-up footer.
class NotificationCenterBody extends ConsumerWidget {
  const NotificationCenterBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(myNotificationsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ErrorState(
            message: "We couldn't load your notifications.",
            onRetry: () => ref.invalidate(myNotificationsProvider),
          ),
          data: (list) => list.isEmpty
              ? const EmptyState(
                  icon: Icons.notifications_none,
                  title: 'No notifications yet',
                  message:
                      'Help requests, comments, leave updates and meetings '
                      'show up here.',
                )
              : _List(items: list),
        );
  }
}

class _List extends ConsumerStatefulWidget {
  const _List({required this.items});

  final List<AppNotification> items;

  @override
  ConsumerState<_List> createState() => _ListState();
}

class _ListState extends ConsumerState<_List> {
  bool _markingAll = false;

  Future<void> _markAll() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationRepositoryProvider).markAllRead(uid);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't update. Please try again.")),
      );
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _open(AppNotification n) async {
    final router = GoRouter.of(context);
    final role = ref.read(notificationRoleProvider);
    var target = notificationTarget(n, role);
    if (!n.read) {
      // Best effort: opening the target matters more than the flag.
      ref
          .read(notificationRepositoryProvider)
          .markRead(n.id)
          .catchError((Object _) {});
    }
    if (n.type == NotificationType.meetingCancelled) {
      // The meeting was deleted with this notice: nothing to open.
      final title = n.meetingTitle;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            title == null || title.isEmpty
                ? 'This meeting was cancelled'
                : '"$title" was cancelled',
          ),
        ),
      );
      return;
    }
    if (n.type == NotificationType.meetingStarted && n.meetingId != null) {
      // Straight into the call while it's open, else the detail.
      final mid = n.meetingId!;
      final uid = ref.read(currentUidProvider) ?? '';
      final now = ref.read(meetingClockProvider)();
      // One read of the meeting (a provider nobody listens to would stay
      // paused); errors and timeouts fall back to the detail.
      final meeting = await _firstMeeting(
        ref.read(meetingRepositoryProvider).watchMeeting(mid),
      );
      if (!mounted) return;
      target = meetingStartedTarget(
        n,
        role,
        meeting: meeting,
        uid: uid,
        now: now,
      );
    }
    if (target != null) router.push(target);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final unread = items.where((n) => !n.read).length;
    final now = ref.watch(todayProvider);
    final projectNames = ref.watch(projectNamesProvider);
    // A `meeting_started` notice of a meeting that has ended (for everyone,
    // or expired) says "Ended" instead of "Tap to join now".
    final meetingNow = ref.watch(meetingClockProvider)();
    final meetings = {
      for (final m in ref.watch(myMeetingsProvider).value ?? const <Meeting>[])
        m.id: m,
    };
    bool meetingEnded(AppNotification n) {
      if (n.type != NotificationType.meetingStarted) return false;
      final m = meetings[n.meetingId];
      return m != null && isMeetingEnded(m, now: meetingNow);
    }

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _Header(
              unread: unread,
              busy: _markingAll,
              onMarkAll: unread == 0 ? null : _markAll,
            ),
            const SizedBox(height: 12),
            for (final (i, n) in items.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              NotificationTile(
                key: ValueKey(n.id),
                notification: n,
                now: now,
                meetingEnded: meetingEnded(n),
                projectName: _nameOrNull(
                  projectLabel(projectNames, n.projectId),
                ),
                onTap: () => _open(n),
              ),
            ],
            if (unread == 0) const _CaughtUp(),
          ],
        ),
      ),
    );
  }
}

/// The meeting's current value, once (`null` when gone, refused or not
/// there within 10 s). Listens and cancels without waiting on the cancel,
/// unlike `Stream.first`.
Future<Meeting?> _firstMeeting(Stream<Meeting?> stream) {
  final done = Completer<Meeting?>();
  late final StreamSubscription<Meeting?> sub;
  void finish(Meeting? m) {
    if (done.isCompleted) return;
    done.complete(m);
    unawaited(sub.cancel());
  }

  sub = stream.listen(
    (m) => finish(visibleMeeting(m)),
    onError: (Object _) => finish(null),
    onDone: () => finish(null),
  );
  return done.future.timeout(
    const Duration(seconds: 10),
    onTimeout: () {
      unawaited(sub.cancel());
      return null;
    },
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.unread,
    required this.busy,
    required this.onMarkAll,
  });

  final int unread;
  final bool busy;
  final VoidCallback? onMarkAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Title and chip wrap under each other on narrow phones, so the
    // button always fits.
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Notifications',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (unread > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.appColors.chipBackground,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$unread new',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.appColors.chipText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
        TextButton.icon(
          onPressed: busy ? null : onMarkAll,
          icon: const Icon(Icons.done_all, size: 18),
          label: const Text('Mark all as read'),
        ),
      ],
    );
  }
}

class _CaughtUp extends StatelessWidget {
  const _CaughtUp();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          Icon(Icons.done_all, color: muted),
          const SizedBox(height: 6),
          Text(
            "You're completely caught up with your team.",
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}

String? _nameOrNull(String name) => name.isEmpty ? null : name;
