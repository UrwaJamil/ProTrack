import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/auth_controller.dart';
import '../../projects/application/projects_providers.dart';
import '../../projects/data/project.dart';
import '../application/meeting_call_providers.dart';
import '../application/meeting_join.dart';
import '../application/meeting_permissions.dart';
import '../application/meeting_timing.dart';
import '../application/meetings_providers.dart';
import '../data/livekit_config.dart';
import '../data/meeting.dart';
import '../data/meeting_repository.dart';
import 'meeting_paths.dart';
import 'widgets/participant_picker.dart';

/// "Start instant meeting" (Admin, `/leader/meetings/instant`): pick a
/// project you lead and at least one participant, optionally a title
/// ("Instant meeting" by default), then an in-app meeting is created with
/// `instant: true` (`endAt` = now + [meetingDuration] only to satisfy the
/// schema; its call stays open until the host ends it, at most
/// [instantMeetingMaxDuration] after they join), with the usual
/// `meeting_scheduled` notices, and the call opens at once, as host.
class InstantMeetingScreen extends ConsumerWidget {
  const InstantMeetingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUidProvider) ?? '';
    final projects = ref.watch(myProjectsProvider);
    Widget shell(Widget body) => Scaffold(
      appBar: AppBar(title: const Text('Start instant meeting')),
      body: body,
    );

    if (!ref.watch(meetingsConfiguredProvider)) {
      return shell(
        const EmptyState(
          icon: Icons.videocam_off_outlined,
          title: meetingsNotConfiguredMessage,
          message: 'Ask the app owner to add the LiveKit settings.',
        ),
      );
    }
    return shell(
      projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorState(
          message: "We couldn't load your projects.",
          onRetry: () => ref.invalidate(myProjectsProvider),
        ),
        data: (all) {
          final options = [
            for (final p in all)
              if (canScheduleIn(p, uid)) p,
          ];
          if (options.isEmpty) {
            return const EmptyState(
              icon: Icons.folder_off_outlined,
              title: 'No projects you lead',
              message: 'You can start meetings for active projects you lead.',
            );
          }
          return _InstantMeetingForm(projects: options, organizerUid: uid);
        },
      ),
    );
  }
}

class _InstantMeetingForm extends ConsumerStatefulWidget {
  const _InstantMeetingForm({
    required this.projects,
    required this.organizerUid,
  });

  final List<Project> projects;
  final String organizerUid;

  @override
  ConsumerState<_InstantMeetingForm> createState() =>
      _InstantMeetingFormState();
}

class _InstantMeetingFormState extends ConsumerState<_InstantMeetingForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  late String _projectId = widget.projects.first.id;
  List<String> _participants = const [];
  bool _saving = false;
  String? _error;

  Project get _project => widget.projects.firstWhere((p) => p.id == _projectId);

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final now = ref.read(meetingClockProvider)();
    final start = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    final title = _title.text.trim().isEmpty
        ? instantMeetingTitle
        : _title.text.trim();
    final draft = MeetingDraft(
      title: title,
      projectId: _projectId,
      startAt: start,
      endAt: start.add(meetingDuration),
      participantIds: _participants,
      inApp: true,
      // No real schedule: the call stays open until the host ends it
      // (at most instantMeetingMaxDuration after they join).
      instant: true,
    );
    try {
      final id = await ref
          .read(meetingRepositoryProvider)
          .schedule(
            draft,
            organizerUid: widget.organizerUid,
            organizerName: ref.read(authControllerProvider).profile?.name ?? '',
            detail: formatMeetingStart(start),
          );
      if (mounted) context.pushReplacement(meetingCallPath(id));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = "We couldn't start the meeting. Please try again.",
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_saving;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LabeledField(
                  label: 'Title (optional)',
                  child: TextFormField(
                    key: const ValueKey('instant-title'),
                    controller: _title,
                    enabled: enabled,
                    maxLength: meetingTitleMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: instantMeetingTitle,
                      prefixIcon: Icon(Icons.event_note_outlined),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                LabeledField(
                  label: 'Project',
                  child: DropdownButtonFormField<String>(
                    initialValue: _projectId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.folder_outlined),
                    ),
                    items: [
                      for (final p in widget.projects)
                        DropdownMenuItem(
                          value: p.id,
                          child: Text(p.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: enabled
                        ? (id) => setState(() {
                            _projectId = id!;
                            _participants = [
                              for (final p in _participants)
                                if (_project.members.containsKey(p)) p,
                            ];
                          })
                        : null,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Participants',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ParticipantPicker(
                  project: _project,
                  organizerUid: widget.organizerUid,
                  selected: _participants,
                  enabled: enabled,
                  onChanged: (ids) => setState(() => _participants = ids),
                ),
                const SizedBox(height: 12),
                Text(
                  'Starts now and stays open until you end it (at most '
                  '${instantMeetingMaxDuration.inHours} hours). '
                  'Participants are notified.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: 'Start now',
                  busy: _saving,
                  onPressed: _start,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
