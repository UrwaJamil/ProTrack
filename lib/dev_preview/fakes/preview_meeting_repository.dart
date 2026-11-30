import 'package:flutter/foundation.dart' show listEquals;

import '../../features/auth/data/app_user.dart';
import '../../features/meetings/data/meeting.dart';
import '../../features/meetings/data/meeting_payloads.dart';
import '../../features/meetings/data/meeting_repository.dart';
import '../../features/projects/data/project.dart';
import 'live_store.dart';
import 'preview_notification_repository.dart';

/// Thrown where the real Firestore rules would refuse the write.
class PreviewPermissionDenied implements Exception {
  const PreviewPermissionDenied(this.reason);

  final String reason;

  @override
  String toString() => 'permission-denied: $reason';
}

/// In-memory [MeetingRepository] for the dev preview and widget tests. It
/// refuses what `firestore.rules` refuses (non-leader / archived-project
/// create, participants outside the project, no one invited besides the
/// organizer on create or on an edit that changes the list, bad fields,
/// edits by anyone but the organizer, RSVPs other than your own, any
/// change once cancelled) and writes the same notices, with the same ids,
/// into [sink].
class PreviewMeetingRepository implements MeetingRepository {
  PreviewMeetingRepository({
    required this.projectOf,
    required this.currentUid,
    Iterable<Meeting> meetings = const [],
    this.sink,
  }) {
    for (final m in meetings) {
      _meetings[m.id] = m;
    }
  }

  /// The project a meeting belongs to, as the rules' `get()` sees it.
  final Project? Function(String projectId) projectOf;

  /// The signed-in user (`request.auth.uid`).
  final String? Function() currentUid;

  /// Where notices also go, so the preview's notification center shows
  /// them.
  final PreviewNotificationRepository? sink;

  final _meetings = <String, Meeting>{};
  final _store = LiveStore();
  var _nextId = 0;

  /// Notices written by this fake, keyed by id (like the batch writes).
  final notifications = <String, Map<String, dynamic>>{};

  /// Every meeting, for test assertions.
  Map<String, Meeting> get meetings => Map.unmodifiable(_meetings);

  String _me() {
    final uid = currentUid();
    if (uid == null) throw const PreviewPermissionDenied('signed out');
    return uid;
  }

  void _notify(String id, Map<String, dynamic> data) {
    if (notifications.containsKey(id)) {
      // A fixed id can only be created once (rules: update = read only).
      throw PreviewPermissionDenied('notice $id already exists');
    }
    notifications[id] = {...data, 'createdAt': DateTime.now()};
    sink?.write(id, data);
  }

  /// The rules' field validation for a create or an organizer update.
  void _validate(MeetingDraft d, String organizer) {
    final project = projectOf(d.projectId);
    if (project == null) throw const PreviewPermissionDenied('no project');
    final title = d.title.trim();
    final link = d.link.trim();
    final participants = d.participantsWith(organizer);
    if (title.isEmpty || title.length > meetingTitleMaxLength) {
      throw const PreviewPermissionDenied('title');
    }
    if (d.agenda.trim().length > meetingAgendaMaxLength ||
        d.location.trim().length > meetingLocationMaxLength) {
      throw const PreviewPermissionDenied('length');
    }
    if (!d.endAt.isAfter(d.startAt)) {
      throw const PreviewPermissionDenied('endAt must be after startAt');
    }
    if (link.isNotEmpty &&
        (link.length > meetingLinkMaxLength ||
            !RegExp(r'^https?://\S+$').hasMatch(link))) {
      throw const PreviewPermissionDenied('link');
    }
    if (participants.length > meetingMaxParticipants ||
        participants.any((id) => !project.members.containsKey(id))) {
      throw const PreviewPermissionDenied('participants');
    }
  }

  Meeting _open(String id) {
    final m = _meetings[id];
    if (m == null) throw const MeetingClosedException();
    if (m.isCancelled) throw const PreviewPermissionDenied('cancelled');
    return m;
  }

  @override
  Stream<List<Meeting>> watchMine(String uid) => _store.watch(
    () => [
      for (final m in _meetings.values)
        if (m.isParticipant(uid)) m,
    ],
  );

  @override
  Stream<Meeting?> watchMeeting(String id) =>
      _store.watch(() => _meetings[id]).map((m) {
        final uid = currentUid();
        // The rules refuse reads by non-participants (a stream error, as
        // with a Firestore snapshot listener).
        if (m != null && (uid == null || !m.isParticipant(uid))) {
          throw const PreviewPermissionDenied('not invited');
        }
        return m;
      });

  @override
  Future<String> schedule(
    MeetingDraft draft, {
    required String organizerUid,
    required String organizerName,
    required String detail,
  }) async {
    final me = _me();
    final project = projectOf(draft.projectId);
    if (organizerUid != me ||
        project == null ||
        project.isArchived ||
        project.members[me] != UserRole.leader) {
      throw const PreviewPermissionDenied('only a project leader');
    }
    _validate(draft, me);
    if (draft.participantsWith(me).length < 2) {
      throw const PreviewPermissionDenied('invite someone besides yourself');
    }
    final id = 'meeting${_nextId++}';
    final meeting = Meeting(
      id: id,
      title: draft.title.trim(),
      agenda: draft.agenda.trim(),
      projectId: draft.projectId,
      organizerId: me,
      startAt: draft.startAt,
      endAt: draft.endAt,
      link: draft.link.trim().isEmpty ? null : draft.link.trim(),
      location: draft.location.trim().isEmpty ? null : draft.location.trim(),
      participantIds: draft.participantsWith(me),
      rsvp: const {},
      status: MeetingStatus.scheduled,
      scheduleVersion: 0,
      createdAt: DateTime.now(),
    );
    for (final uid in meetingRecipients(meeting.participantIds, me)) {
      _notify(
        meetingScheduledNotificationId(id, uid),
        _payload(meetingScheduledType, meeting, uid, organizerName, detail),
      );
    }
    _meetings[id] = meeting;
    _store.notify();
    return id;
  }

  @override
  Future<bool> update(
    String meetingId,
    MeetingDraft draft, {
    required String organizerName,
    required String detail,
  }) async {
    final current = _open(meetingId);
    final me = _me();
    if (!current.isOrganizer(me) || draft.projectId != current.projectId) {
      throw const PreviewPermissionDenied('organizer only; project fixed');
    }
    _validate(draft, me);
    final edit = meetingEditChange(current, draft);
    // The minimum applies only when participantIds changes.
    if (!listEquals(edit.participantIds, current.participantIds) &&
        edit.participantIds.length < 2) {
      throw const PreviewPermissionDenied('invite someone besides yourself');
    }
    final next = Meeting(
      id: current.id,
      title: draft.title.trim(),
      agenda: draft.agenda.trim(),
      projectId: current.projectId,
      organizerId: current.organizerId,
      startAt: draft.startAt,
      endAt: draft.endAt,
      link: draft.link.trim().isEmpty ? null : draft.link.trim(),
      location: draft.location.trim().isEmpty ? null : draft.location.trim(),
      participantIds: edit.participantIds,
      rsvp: {for (final e in edit.rsvp.entries) e.key: ?Rsvp.tryParse(e.value)},
      status: current.status,
      scheduleVersion: edit.scheduleVersion,
      createdAt: current.createdAt,
    );
    if (edit.rescheduled) {
      for (final uid in meetingRecipients(next.participantIds, me)) {
        _notify(
          meetingUpdatedNotificationId(meetingId, next.scheduleVersion, uid),
          _payload(meetingUpdatedType, next, uid, organizerName, detail),
        );
      }
    }
    _meetings[meetingId] = next;
    _store.notify();
    return edit.rescheduled;
  }

  @override
  Future<void> cancel(
    String meetingId, {
    required String organizerName,
    required String detail,
  }) async {
    final current = _open(meetingId);
    final me = _me();
    if (!current.isOrganizer(me)) {
      throw const PreviewPermissionDenied('organizer only');
    }
    final next = _copy(current, status: MeetingStatus.cancelled);
    for (final uid in meetingRecipients(next.participantIds, me)) {
      _notify(
        meetingCancelledNotificationId(meetingId, uid),
        _payload(meetingCancelledType, next, uid, organizerName, detail),
      );
    }
    _meetings[meetingId] = next;
    _store.notify();
  }

  @override
  Future<void> setRsvp(String meetingId, String uid, Rsvp reply) async {
    final current = _open(meetingId);
    if (uid != _me() || !current.isParticipant(uid)) {
      throw const PreviewPermissionDenied('own RSVP only');
    }
    _meetings[meetingId] = _copy(current, rsvp: {...current.rsvp, uid: reply});
    _store.notify();
  }

  @override
  Future<void> delete(String meetingId) async {
    final current = _meetings[meetingId];
    if (current == null) return;
    if (!current.isOrganizer(_me())) {
      throw const PreviewPermissionDenied('organizer only');
    }
    _meetings.remove(meetingId);
    _store.notify();
  }

  static Meeting _copy(
    Meeting m, {
    MeetingStatus? status,
    Map<String, Rsvp>? rsvp,
  }) => Meeting(
    id: m.id,
    title: m.title,
    agenda: m.agenda,
    projectId: m.projectId,
    organizerId: m.organizerId,
    startAt: m.startAt,
    endAt: m.endAt,
    link: m.link,
    location: m.location,
    participantIds: m.participantIds,
    rsvp: rsvp ?? m.rsvp,
    status: status ?? m.status,
    scheduleVersion: m.scheduleVersion,
    createdAt: m.createdAt,
  );

  static Map<String, dynamic> _payload(
    String type,
    Meeting m,
    String recipient,
    String organizerName,
    String detail,
  ) => meetingNotification(
    type: type,
    recipient: recipient,
    organizerUid: m.organizerId,
    organizerName: organizerName,
    meetingTitle: m.title,
    projectId: m.projectId,
    meetingId: m.id,
    detail: detail,
  );
}
