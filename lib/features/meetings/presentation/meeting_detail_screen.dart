import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/state_views.dart';
import '../../auth/application/session_role_provider.dart';
import '../../profile/presentation/settings_paths.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_permissions.dart';
import '../application/meeting_records_providers.dart';
import '../application/meetings_providers.dart';
import 'meeting_paths.dart';
import 'widgets/meeting_detail_body.dart';

/// One meeting, on both dashboards (`/leader/meetings/:id`,
/// `/member/meetings/:id`). What's allowed comes from the meeting
/// ([MeetingPermissions]), never the route: the organizer gets Edit and
/// Cancel meeting, other participants Accept / Decline. Cancelled and past
/// meetings are read-only.
class MeetingDetailScreen extends ConsumerWidget {
  const MeetingDetailScreen({super.key, required this.meetingId});

  final String meetingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider) ?? '';
    final now = ref.watch(meetingClockProvider)();
    final async = ref.watch(meetingProvider(meetingId));
    final meeting = async.value;
    final permissions = meeting == null
        ? null
        : MeetingPermissions(meeting, uid, now: now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Meeting'),
        actions: [
          // The host Admin's private record, once the meeting is over.
          if (meeting != null &&
              meeting.organizerId == uid &&
              ref.watch(isAdminSessionProvider) &&
              canAddRecord(meeting, now: now))
            IconButton(
              tooltip: 'Meeting record',
              icon: const Icon(Icons.description_outlined),
              onPressed: () => context.push(meetingRecordPath(meetingId)),
            ),
          if (permissions?.canEdit ?? false)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context)
                      .appBarTheme
                      .foregroundColor,
                ),
                onPressed: () => context.push(editMeetingPath(meetingId)),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
            ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        // Includes not being invited: the rules refuse the read.
        error: (_, _) => ErrorState(
          message:
              "We couldn't load this meeting. You may not be invited to it.",
          onRetry: () => ref.invalidate(meetingProvider(meetingId)),
        ),
        data: (m) => m == null
            ? const EmptyState(
                icon: Icons.search_off,
                title: 'Meeting not found',
                message: 'It may have been deleted.',
              )
            : MeetingDetailBody(meeting: m, permissions: permissions!),
      ),
    );
  }
}
