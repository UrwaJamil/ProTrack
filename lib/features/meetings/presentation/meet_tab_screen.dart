import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/speed_dial_fab.dart';
import '../../auth/application/session_role_provider.dart';
import '../../projects/application/projects_providers.dart';
import '../application/meeting_call_providers.dart';
import '../data/livekit_config.dart';
import '../data/meeting_repository.dart';
import 'meeting_paths.dart';
import 'meetings_screen.dart';

/// The Meet tab on both dashboards (`/leader/meet`, `/member/meet`): the
/// Meetings list (Upcoming / Past) under the shell's app bar, with a
/// "Meetings" heading instead of a second app bar. Every Admin account
/// (`users/{uid}.defaultRole == "leader"`) gets one "New" button, on both
/// tabs and with an empty list, that opens a speed-dial with "Start
/// instant meeting" (an in-app call right now) and "Schedule meeting".
/// Both screens explain it when there's no active project to pick
/// ("No projects you lead"), so the button never depends on the projects. Details, the form and notification links keep using
/// `/…/meetings/…` routes.
///
/// On load it also deletes, silently and best effort, my own meetings
/// saved as cancelled (before cancel became delete) that haven't started.
class MeetTabScreen extends ConsumerStatefulWidget {
  const MeetTabScreen({super.key});

  @override
  ConsumerState<MeetTabScreen> createState() => _MeetTabScreenState();
}

class _MeetTabScreenState extends ConsumerState<MeetTabScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final uid = ref.read(currentUidProvider);
      if (uid == null) return;
      unawaited(
        ref
            .read(meetingRepositoryProvider)
            .deleteMyCancelledUpcoming(uid)
            .catchError((Object _) {}),
      );
    });
  }

  void _startInstant() {
    if (!ref.read(meetingsConfiguredProvider)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(meetingsNotConfiguredMessage)),
      );
      return;
    }
    context.push(instantMeetingPath);
  }

  @override
  Widget build(BuildContext context) {
    final adminView = !GoRouterState.of(context).matchedLocation
        .startsWith('/member');
    // The Admin role only. It used to also require an active project I
    // lead, so an Admin whose projects were all completed / archived /
    // deleted lost the button entirely.
    final canSchedule = adminView && ref.watch(isAdminSessionProvider);

    return Scaffold(
      floatingActionButton: canSchedule
          ? SpeedDialFab(
              key: const ValueKey('meet-new'),
              heroTag: 'meet-new',
              label: 'New',
              tooltip: 'New meeting',
              closeTooltip: 'Close',
              actions: [
                SpeedDialAction(
                  key: const ValueKey('meet-start-instant'),
                  label: 'Start instant meeting',
                  icon: Icons.video_call_outlined,
                  onSelected: _startInstant,
                ),
                SpeedDialAction(
                  key: const ValueKey('meet-schedule'),
                  label: 'Schedule meeting',
                  icon: Icons.calendar_month_outlined,
                  onSelected: () => context.push(newMeetingPath),
                ),
              ],
            )
          : null,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  'Meetings',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(child: MeetingsListBody(adminView: adminView)),
            ],
          ),
        ),
      ),
    );
  }
}
