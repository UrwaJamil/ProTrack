import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../calendar/application/calendar_providers.dart';
import 'meeting_paths.dart';
import 'meetings_screen.dart';

/// The Meet tab on both dashboards (`/leader/meet`, `/member/meet`): the
/// Meetings list (Upcoming / Past) under the shell's app bar, with a
/// "Meetings" heading instead of a second app bar. Admins who lead an
/// active project get "Schedule meeting", as on the Meetings list. Details,
/// the form and notification links keep using `/…/meetings/…` routes.
class MeetTabScreen extends ConsumerWidget {
  const MeetTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminView =
        !GoRouterState.of(context).matchedLocation.startsWith('/member');
    final canSchedule =
        adminView &&
        (ref.watch(ledProjectsProvider).value?.isNotEmpty ?? false);
    return Scaffold(
      floatingActionButton: canSchedule
          ? FloatingActionButton.extended(
              onPressed: () => context.push(newMeetingPath),
              icon: const Icon(Icons.add),
              label: const Text('Schedule meeting'),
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
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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
