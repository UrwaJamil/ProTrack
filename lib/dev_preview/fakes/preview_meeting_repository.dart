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
/// edits by anyone but the organizer, RSVPs other than your own, deleting
/// (= cancelling) a meeting that has started, or by anyone but its
/// organizer) and writes the same notices, with the same ids,
/// into [sink].
class PreviewMeetingRepository implements MeetingRepository {
  PreviewMeetingRepository({
    required this.projectOf,
    required this.currentUid,
    Iterable<Meeting> meetings = const [],
    this.sink,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now {
    for (final m in meetings) {
      _meetings[m.id] = m;
    }
  }

  /// `request.time` for the delete rule (not started yet); the preview and
  /// tests pass their fixed clock.
  final DateTime Function() now;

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
    final link = d.effectiveLink;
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
        !project.isActive ||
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
      link: draft.effectiveLink.isEmpty ? null : draft.effectiveLink,
      location: draft.location.trim().isEmpty ? null : draft.location.trim(),
      participantIds: draft.participantsWith(me),
      rsvp: const {},
      status: MeetingStatus.scheduled,
      scheduleVersion: 0,
      createdAt: DateTime.now(),
      inApp: draft.inApp,
      instant: draft.instant && draft.inApp,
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
    if (current.endedAt != null) {
      throw const PreviewPermissionDenied('ended meetings are read-only');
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
      link: draft.effectiveLink.isEmpty ? null : draft.effectiveLink,
      location: draft.location.trim().isEmpty ? null : draft.location.trim(),
      participantIds: edit.participantIds,
      rsvp: {for (final e in edit.rsvp.entries) e.key: ?Rsvp.tryParse(e.value)},
      status: current.status,
      scheduleVersion: edit.scheduleVersion,
      createdAt: current.createdAt,
      inApp: current.inApp,
      instant: current.instant,
      startedAt: current.startedAt,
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
    final current = _meetings[meetingId];
    if (current == null) throw const MeetingClosedException();
    _checkDelete(current);
    if (!canCancelMeeting(current, now: now())) {
      throw const MeetingStartedException();
    }
    // Same writes as the real batch: the delete plus the notices.
    final writes = meetingCancelWrites(
      current,
      organizerName: organizerName,
      detail: detail,
    );
    // A deleted project: the meeting goes without notices (the rules
    // need the project for them), like the real transaction.
    if (projectOf(current.projectId) != null) {
      for (final e in writes.notices.entries) {
        _notify(e.key, e.value);
      }
    }
    _meetings.remove(meetingId);
    _store.notify();
  }

  /// The delete rule: the organizer, before the start, never once the host
  /// has started an in-app call.
  void _checkDelete(Meeting m) {
    if (!m.isOrganizer(_me())) {
      throw const PreviewPermissionDenied('organizer only');
    }
    if (!m.startAt.isAfter(now()) || m.startedAt != null) {
      throw const PreviewPermissionDenied('already started');
    }
  }

  @override
  Future<void> deleteMyCancelledUpcoming(String uid) async {
    for (final m in [..._meetings.values]) {
      if (m.organizerId != uid || !m.isCancelled) continue;
      try {
        _checkDelete(m);
        _meetings.remove(m.id);
      } on PreviewPermissionDenied {
        // Best effort, like the real one.
      }
    }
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
    _checkDelete(current);
    _meetings.remove(meetingId);
    _store.notify();
  }

  /// Rules: organizer only, in-app only, once (`startedAt` never changes
  /// after it's set; a second call is a no-op, like the real transaction).
  /// Writes the same `meeting_started` notices as the real transaction.
  @override
  Future<void> markStarted(String meetingId, {required String hostName}) async {
    final current = _meetings[meetingId];
    if (current == null ||
        current.isCancelled ||
        !current.inApp ||
        current.startedAt != null) {
      return;
    }
    if (!current.isOrganizer(_me())) {
      throw const PreviewPermissionDenied('organizer only');
    }
    _meetings[meetingId] = current.copyWith(startedAt: now());
    for (final e in meetingStartedNotices(
      current,
      hostName: hostName,
    ).entries) {
      _notify(e.key, e.value);
    }
    _store.notify();
  }

  /// Tests: a write by someone else (e.g. the host ending the meeting on
  /// their device) that this user's listeners then receive. Bypasses the
  /// rule checks on purpose: it isn't this user's write.
  void serverWrite(Meeting meeting) {
    _meetings[meeting.id] = meeting;
    _store.notify();
  }

  /// Tests: when set, [endForEveryone] throws it (a network error) and
  /// changes nothing.
  Object? endForEveryoneError;

  /// Tests: how many times [endForEveryone] was called.
  int endForEveryoneCalls = 0;

  /// Tests: [endForEveryone] waits for this first (a slow network).
  Future<void>? endForEveryoneGate;

  /// Rules: only the organizer, only once `startedAt` is set, only once
  /// (`endedAt` never changes after it's set), and nothing else in that
  /// write. A second call after it ended is a no-op, like the real
  /// transaction (it reads first).
  @override
  Future<void> endForEveryone(String meetingId) async {
    endForEveryoneCalls++;
    if (endForEveryoneGate case final gate?) await gate;
    final error = endForEveryoneError;
    if (error != null) throw error;
    final current = _meetings[meetingId];
    if (current == null || current.isCancelled) {
      throw const MeetingClosedException();
    }
    if (current.endedAt != null) return;
    if (current.startedAt == null) throw const MeetingNotStartedException();
    if (!current.isOrganizer(_me())) {
      throw const PreviewPermissionDenied('organizer only');
    }
    _meetings[meetingId] = current.copyWith(endedAt: now());
    _store.notify();
  }

  static Meeting _copy(
    Meeting m, {
    MeetingStatus? status,
    Map<String, Rsvp>? rsvp,
  }) => m.copyWith(status: status, rsvp: rsvp);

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
    meetingStartAt: m.startAt,
  );
}
