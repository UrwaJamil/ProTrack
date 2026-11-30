import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/state_views.dart';
import '../../auth/application/auth_controller.dart';
import '../../calendar/application/calendar_providers.dart';
import '../../projects/application/projects_providers.dart';
import '../../projects/data/project.dart';
import '../application/meeting_permissions.dart';
import '../application/meetings_providers.dart';
import '../data/meeting.dart';
import 'widgets/meeting_form_body.dart';

/// Schedule (no [meetingId]) or edit a meeting (Phase 13). Scheduling
/// needs an active project you lead; editing needs you to be the
/// organizer of a meeting that isn't cancelled or over. Rules enforce the
/// same.
class MeetingFormScreen extends ConsumerWidget {
  const MeetingFormScreen({super.key, this.meetingId});

  final String? meetingId;

  String get _title => meetingId == null ? 'Schedule meeting' : 'Edit meeting';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider) ?? '';
    final id = meetingId;
    final projects = ref.watch(ledProjectsProvider);
    final meeting = id == null
        ? const AsyncData<Meeting?>(null)
        : ref.watch(meetingProvider(id));
    final organizerName =
        ref.watch(authControllerProvider.select((s) => s.profile?.name)) ?? '';

    Widget shell(Widget body) => Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: body,
    );

    if (projects.hasError || meeting.hasError) {
      return shell(
        ErrorState(
          message: "We couldn't load this meeting.",
          onRetry: () {
            ref.invalidate(myProjectsProvider);
            if (id != null) ref.invalidate(meetingProvider(id));
          },
        ),
      );
    }
    if (!projects.hasValue || !meeting.hasValue) {
      return shell(const Center(child: CircularProgressIndicator()));
    }

    final m = meeting.value;
    if (id != null) {
      if (m == null) {
        return shell(
          const EmptyState(
            icon: Icons.search_off,
            title: 'Meeting not found',
            message: 'It may have been deleted.',
          ),
        );
      }
      final now = ref.watch(meetingClockProvider)();
      if (!MeetingPermissions(m, uid, now: now).canEdit) {
        return shell(
          const EmptyState(
            icon: Icons.lock_outline,
            title: "Can't edit this meeting",
            message:
                'Only the organizer can edit a meeting, and only before it '
                'ends or is cancelled.',
          ),
        );
      }
    }

    // Create: active projects I lead. Edit: the meeting's own project
    // (fixed — the rules don't allow moving a meeting).
    final options = <Project>[
      for (final p in projects.value!)
        if (m == null ? canScheduleIn(p, uid) : p.id == m.projectId) p,
    ];
    if (options.isEmpty) {
      return shell(
        EmptyState(
          icon: Icons.folder_off_outlined,
          title: m == null ? 'No projects you lead' : 'Project unavailable',
          message: m == null
              ? 'You can schedule meetings for active projects you lead.'
              : "This meeting's project is archived or no longer yours.",
        ),
      );
    }
    return shell(
      MeetingFormBody(
        meeting: m,
        projects: options,
        organizerUid: uid,
        organizerName: organizerName,
      ),
    );
  }
}
