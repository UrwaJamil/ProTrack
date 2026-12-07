import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/date_field.dart';
import '../../../../core/widgets/labeled_field.dart';
import '../../../../core/widgets/pill_toggle.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/time_field.dart';
import '../../../projects/data/project.dart';
import '../../application/meeting_timing.dart';
import '../../application/meeting_validation.dart';
import '../../data/meeting.dart';
import '../../data/meeting_repository.dart';
import '../meeting_paths.dart';
import 'meeting_details_fields.dart';
import 'participant_picker.dart';
import 'participants_leave_warning.dart';

/// The schedule / edit form, in order: Title, Project, Date, Meeting time,
/// Meeting type (In ProTrack / External link), the Meeting link (external
/// only), then Participants last (at least one besides the
/// organizer), just above the button.
class MeetingFormBody extends ConsumerStatefulWidget {
  const MeetingFormBody({
    super.key,
    required this.meeting,
    required this.projects,
    required this.organizerUid,
    required this.organizerName,
  });

  /// Null when scheduling.
  final Meeting? meeting;

  /// Choices for Project; a single fixed one when editing.
  final List<Project> projects;
  final String organizerUid;
  final String organizerName;

  @override
  ConsumerState<MeetingFormBody> createState() => _MeetingFormBodyState();
}

class _MeetingFormBodyState extends ConsumerState<MeetingFormBody> {
  final _formKey = GlobalKey<FormState>();
  late final Meeting? _m = widget.meeting;
  late final _title = TextEditingController(text: _m?.title);
  late final _link = TextEditingController(text: _m?.link);
  late String _projectId = _m?.projectId ?? widget.projects.first.id;

  /// "In ProTrack" for new meetings; fixed once scheduled (rules).
  late bool _inApp = _m?.inApp ?? true;
  late DateTime? _day = _m == null ? null : _dateOnly(_m.startAt.toLocal());
  late TimeOfDay? _start = _m == null
      ? null
      : TimeOfDay.fromDateTime(_m.startAt.toLocal());
  late List<String> _participants = [
    for (final id in _m?.participantIds ?? const <String>[])
      if (id != widget.organizerUid && _project.members.containsKey(id)) id,
  ];
  bool _saving = false;
  String? _error;

  bool get _editing => _m != null;

  /// Scheduling always needs someone besides the organizer. An edit needs
  /// it only once the list differs from the stored one (as in the rules),
  /// so an older meeting without invitees can still be renamed.
  bool get _participantsRequired {
    final m = _m;
    if (m == null) return true;
    final stored = [
      for (final id in m.participantIds)
        if (id != widget.organizerUid) id,
    ];
    return !listEquals(stored, _participants);
  }

  Project get _project => widget.projects.firstWhere((p) => p.id == _projectId);

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime? _at(TimeOfDay? t) => combineDateAndTime(
    _day,
    t == null ? null : (hour: t.hour, minute: t.minute),
  );

  @override
  void dispose() {
    _title.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final start = _at(_start)!;
    // Meetings last [meetingDuration]; an edit that keeps the start keeps
    // the end it had.
    final end = meetingEndFor(start, existing: _m);
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(meetingRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final draft = MeetingDraft(
      title: _title.text,
      // Agenda and location aren't asked any more: an edit passes the
      // stored values back, so they aren't erased.
      agenda: _m?.agenda ?? '',
      projectId: _projectId,
      startAt: start,
      endAt: end,
      // In-app meetings have no link (MeetingDraft.effectiveLink).
      link: _link.text,
      location: _m?.location ?? '',
      participantIds: _participants,
      inApp: _inApp,
    );
    final detail = formatMeetingStart(start);
    try {
      final m = _m;
      if (m == null) {
        final id = await repo.schedule(
          draft,
          organizerUid: widget.organizerUid,
          organizerName: widget.organizerName,
          detail: detail,
        );
        messenger.showSnackBar(
          SnackBar(content: Text('"${draft.title.trim()}" scheduled')),
        );
        if (mounted) {
          context.pushReplacement(meetingDetailPath(id, adminView: true));
        }
      } else {
        final rescheduled = await repo.update(
          m.id,
          draft,
          organizerName: widget.organizerName,
          detail: detail,
        );
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              rescheduled
                  ? 'Saved. Participants were told about the new time.'
                  : 'Changes saved',
            ),
          ),
        );
        if (mounted) context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _editing
              ? "We couldn't save your changes. Please try again."
              : "We couldn't schedule the meeting. Please try again.",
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
                // No heading above Title; only Participants has one.
                _whenFields(enabled),
                const SizedBox(height: 16),
                _typeField(enabled),
                if (!_inApp) ...[
                  const SizedBox(height: 16),
                  MeetingDetailsFields(link: _link, enabled: enabled),
                ],
                const SizedBox(height: 24),
                // Last, just above the button; its error shows under the
                // chips.
                const _Section('Participants'),
                ParticipantPicker(
                  project: _project,
                  organizerUid: widget.organizerUid,
                  selected: _participants,
                  enabled: enabled,
                  requireOne: _participantsRequired,
                  onChanged: (ids) => setState(() => _participants = ids),
                ),
                if (_day != null)
                  ParticipantsLeaveWarning(ids: _participants, day: _day!),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 24),
                PrimaryButton(
                  label: _editing ? 'Save changes' : 'Schedule meeting',
                  busy: _saving,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// "In ProTrack" (a video call inside the app) or "External link" (the
  /// optional link field). Fixed once scheduled: the rules only accept
  /// `inApp` on create.
  Widget _typeField(bool enabled) {
    final theme = Theme.of(context);
    return LabeledField(
      label: 'Meeting type',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PillToggle<bool>(
            key: const ValueKey('meeting-type-toggle'),
            value: _inApp,
            onChanged: (v) {
              if (enabled && !_editing) setState(() => _inApp = v);
            },
            segments: const [
              PillSegment(
                value: true,
                label: 'In ProTrack',
                icon: Icons.videocam_outlined,
              ),
              PillSegment(
                value: false,
                label: 'External link',
                icon: Icons.link,
              ),
            ],
          ),
          if (_editing)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                "The meeting type can't change once scheduled.",
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _whenFields(bool enabled) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: 'Title',
          child: TextFormField(
            controller: _title,
            enabled: enabled,
            maxLength: meetingTitleMaxLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'e.g. Sprint review',
              prefixIcon: Icon(Icons.event_note_outlined),
              counterText: '',
            ),
            validator: validateMeetingTitle,
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Project',
          child: DropdownButtonFormField<String>(
            initialValue: _projectId,
            // Lets a long project name ellipsize instead of overflowing.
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
            // The project is fixed once scheduled.
            onChanged: enabled && !_editing
                ? (id) => setState(() {
                    _projectId = id!;
                    // Keep only people who are in the new project.
                    _participants = [
                      for (final p in _participants)
                        if (_project.members.containsKey(p)) p,
                    ];
                  })
                : null,
          ),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: 'Date',
          child: DateField(
            value: _day,
            enabled: enabled,
            onChanged: (d) => setState(() => _day = d),
            validator: (d) => d == null ? 'Pick a date' : null,
          ),
        ),
        const SizedBox(height: 16),
        // No end time: meetings last [meetingDuration].
        LabeledField(
          label: 'Meeting time',
          child: TimeField(
            value: _start,
            enabled: enabled,
            onChanged: (t) => setState(() => _start = t),
            validator: (t) => t == null ? 'Pick a meeting time' : null,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
