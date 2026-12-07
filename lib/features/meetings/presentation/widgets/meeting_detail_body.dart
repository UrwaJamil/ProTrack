import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/status_pill.dart';
import '../../../auth/data/app_user.dart';
import '../../../projects/application/projects_providers.dart';
import '../../application/meeting_permissions.dart';
import '../../application/meeting_timing.dart';
import '../../data/meeting.dart';
import 'meeting_actions.dart';
import 'meeting_info_card.dart';
import 'meeting_join_button.dart';
import 'meeting_participants_list.dart';
import 'meeting_pills.dart';

/// Meeting detail: summary (pills, title, info card), participants, and
/// your response (participant) or the organizer's actions.
class MeetingDetailBody extends ConsumerWidget {
  const MeetingDetailBody({
    super.key,
    required this.meeting,
    required this.permissions,
  });

  final Meeting meeting;
  final MeetingPermissions permissions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final m = meeting;
    final now = permissions.now;
    final profiles =
        ref.watch(userProfilesProvider(profilesKey(m.participantIds))).value ??
        const <String, AppUser>{};
    final project = (ref.watch(myProjectsProvider).value ?? const [])
        .where((p) => p.id == m.projectId)
        .firstOrNull;
    final soon = isStartingSoon(m, now: now);
    final today = isMeetingToday(m, now: now);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (soon || today) MeetingTimingPill(startingSoon: soon),
                if (permissions.isPast) const LabelPill(label: 'Ended'),
                if (m.inApp) const InAppMeetingPill(),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              m.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            MeetingInfoCard(
              meeting: m,
              projectName: project?.name ?? '',
              organizerName: profiles[m.organizerId]?.name ?? 'Unknown user',
            ),
            if (m.inApp) ...[
              const SizedBox(height: 16),
              MeetingJoinButton(meeting: m, uid: permissions.uid, now: now),
            ],
            const SizedBox(height: 24),
            MeetingParticipantsList(meeting: m, profiles: profiles),
            const SizedBox(height: 24),
            MeetingActions(meeting: m, permissions: permissions),
          ],
        ),
      ),
    );
  }
}
