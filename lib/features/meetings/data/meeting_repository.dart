import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/user_repository.dart';
import 'meeting.dart';
import 'meeting_payloads.dart';

final meetingRepositoryProvider = Provider<MeetingRepository>(
  (ref) => MeetingRepository(ref.watch(firestoreProvider)),
);

/// The organizer's edit applied to [current]: the new `scheduleVersion`
/// (+1 only when the time changed), the replies kept (only people still
/// invited), and whether participants must hear about it.
typedef MeetingEdit = ({
  int scheduleVersion,
  bool rescheduled,
  Map<String, String> rsvp,
  List<String> participantIds,
});

MeetingEdit meetingEditChange(Meeting current, MeetingDraft draft) {
  final participants = draft.participantsWith(current.organizerId);
  final rescheduled = draft.timeDiffers(current.startAt, current.endAt);
  return (
    scheduleVersion: current.scheduleVersion + (rescheduled ? 1 : 0),
    rescheduled: rescheduled,
    rsvp: {
      for (final e in current.rsvp.entries)
        if (participants.contains(e.key)) e.key: e.value.value,
    },
    participantIds: participants,
  );
}

/// Thrown when a meeting can't be changed any more (cancelled or gone).
class MeetingClosedException implements Exception {
  const MeetingClosedException();

  @override
  String toString() => 'This meeting no longer exists.';
}

/// Thrown when cancelling a meeting that has already started (or ended):
/// only meetings that haven't started can be cancelled (= deleted).
class MeetingStartedException implements Exception {
  const MeetingStartedException();

  @override
  String toString() => 'This meeting has already started.';
}

/// Thrown when ending a meeting whose host never joined (`startedAt` not
/// set): the rules only accept `endedAt` after `startedAt`.
class MeetingNotStartedException implements Exception {
  const MeetingNotStartedException();

  @override
  String toString() => "This meeting hasn't started yet.";
}

/// How long "End meeting for everyone" waits for the server before giving
/// up with an error (the host stays in the call).
const endMeetingTimeout = Duration(seconds: 15);

/// `meetings/{mid}`. Permissions are enforced by Firestore rules; callers
/// check `MeetingPermissions` for the UI. Notices go to every participant
/// but the organizer, written in the same batch / transaction as the
/// meeting change that causes them.
class MeetingRepository {
  MeetingRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _meetings =>
      _firestore.collection('meetings');

  DocumentReference<Map<String, dynamic>> _notice(String id) =>
      _firestore.collection('notifications').doc(id);

  /// Every meeting [uid] is invited to (the organizer is always a
  /// participant), unsorted. `array-contains` alone uses Firestore's
  /// automatic index; sorting happens in the app.
  Stream<List<Meeting>> watchMine(String uid) => _meetings
      .where('participantIds', arrayContains: uid)
      .snapshots()
      .map((snap) => [for (final doc in snap.docs) ?_tryParse(doc)]);

  /// `null` once deleted (or never existed).
  Stream<Meeting?> watchMeeting(String id) =>
      _meetings.doc(id).snapshots().map(_tryParse);

  /// Creates the meeting and, in the same batch, a `meeting_scheduled`
  /// notice for each participant but the organizer. [detail] is the
  /// formatted date and time. Returns the new id.
  Future<String> schedule(
    MeetingDraft draft, {
    required String organizerUid,
    required String organizerName,
    required String detail,
  }) async {
    final doc = _meetings.doc();
    final batch = _firestore.batch()
      ..set(doc, {
        ...draft.toMap(organizerUid: organizerUid),
        'organizerId': organizerUid,
        'rsvp': <String, String>{},
        'status': MeetingStatus.scheduled.value,
        'scheduleVersion': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    for (final uid in meetingRecipients(
      draft.participantsWith(organizerUid),
      organizerUid,
    )) {
      batch.set(
        _notice(meetingScheduledNotificationId(doc.id, uid)),
        _payload(
          type: meetingScheduledType,
          recipient: uid,
          organizerUid: organizerUid,
          organizerName: organizerName,
          title: draft.title.trim(),
          projectId: draft.projectId,
          meetingId: doc.id,
          detail: detail,
          startAt: draft.startAt,
        ),
      );
    }
    await batch.commit();
    return doc.id;
  }

  /// The organizer's edit. When the time changes, `scheduleVersion` goes
  /// up by 1 and each participant but the organizer gets a
  /// `meeting_updated` notice for that version; other edits notify no one.
  /// Returns whether it was a reschedule.
  Future<bool> update(
    String meetingId,
    MeetingDraft draft, {
    required String organizerName,
    required String detail,
  }) => _firestore.runTransaction((tx) async {
    final ref = _meetings.doc(meetingId);
    final current = _tryParse(await tx.get(ref));
    if (current == null || current.isCancelled) {
      throw const MeetingClosedException();
    }
    final edit = meetingEditChange(current, draft);
    tx.update(ref, {
      ...draft.toMap(organizerUid: current.organizerId, forUpdate: true),
      'participantIds': edit.participantIds,
      'rsvp': edit.rsvp,
      'scheduleVersion': edit.scheduleVersion,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (edit.rescheduled) {
      for (final uid in meetingRecipients(
        edit.participantIds,
        current.organizerId,
      )) {
        tx.set(
          _notice(
            meetingUpdatedNotificationId(meetingId, edit.scheduleVersion, uid),
          ),
          _payload(
            type: meetingUpdatedType,
            recipient: uid,
            organizerUid: current.organizerId,
            organizerName: organizerName,
            title: draft.title.trim(),
            projectId: current.projectId,
            meetingId: meetingId,
            detail: detail,
            startAt: draft.startAt,
          ),
        );
      }
    }
    return edit.rescheduled;
  });

  /// Cancel = delete, only before the meeting starts: in one transaction,
  /// the meeting doc is deleted and each participant but the organizer gets
  /// a self-contained `meeting_cancelled` notice (title + original start).
  /// Throws [MeetingClosedException] if it's gone, and
  /// [MeetingStartedException] once it has started (rules refuse it too).
  Future<void> cancel(
    String meetingId, {
    required String organizerName,
    required String detail,
  }) => _firestore.runTransaction((tx) async {
    final ref = _meetings.doc(meetingId);
    final current = _tryParse(await tx.get(ref));
    if (current == null) throw const MeetingClosedException();
    if (!canCancelMeeting(current, now: DateTime.now())) {
      throw const MeetingStartedException();
    }
    final writes = meetingCancelWrites(
      current,
      organizerName: organizerName,
      detail: detail,
    );
    // The meeting's project may have been deleted (an Admin can delete
    // any project): notices need it (the rules check both people are in
    // it), so the meeting is then deleted without them.
    final project = await tx.get(
      _firestore.collection('projects').doc(current.projectId),
    );
    tx.delete(ref);
    if (!project.exists) return;
    for (final e in writes.notices.entries) {
      tx.set(_notice(e.key), {
        ...e.value,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  });

  /// Old data: meetings saved as `status: 'cancelled'` (before cancel
  /// became delete) that [uid] organizes and that haven't started are
  /// deleted, without notices (participants were told back then). Best
  /// effort: errors are ignored. Uses the same delete rule.
  Future<void> deleteMyCancelledUpcoming(String uid) async {
    try {
      final snap = await _meetings
          .where('organizerId', isEqualTo: uid)
          .where('status', isEqualTo: MeetingStatus.cancelled.value)
          .get();
      final now = DateTime.now();
      for (final doc in snap.docs) {
        final m = _tryParse(doc);
        if (m == null || !m.startAt.isAfter(now) || m.startedAt != null) {
          continue;
        }
        try {
          await doc.reference.delete();
        } catch (_) {
          // Ignored: the next Meet tab visit tries again.
        }
      }
    } catch (_) {
      // Ignored (offline, rules): the UI already hides cancelled meetings.
    }
  }

  /// The host's first join of an in-app meeting: sets `startedAt` once
  /// (organizer only, in the rules). Does nothing if it's already set, or
  /// the meeting is gone, cancelled or not in-app.
  ///
  /// In the same transaction, each participant but the organizer gets a
  /// `meeting_started` notice ("`<host>` started `<title>`", fixed id
  /// `meeting_started_<mid>_<uid>`); the rules accept it only in this
  /// write.
  Future<void> markStarted(String meetingId, {required String hostName}) =>
      _firestore.runTransaction((tx) async {
        final ref = _meetings.doc(meetingId);
        final current = _tryParse(await tx.get(ref));
        if (current == null ||
            current.isCancelled ||
            !current.inApp ||
            current.startedAt != null) {
          return;
        }
        tx.update(ref, {
          'startedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        for (final e in meetingStartedNotices(
          current,
          hostName: hostName,
        ).entries) {
          tx.set(_notice(e.key), {
            ...e.value,
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });

  /// "End meeting for everyone" (organizer only, in the rules): sets
  /// `endedAt` to the server time, once, and nothing else in that write
  /// (the rules require exactly that, after `startedAt`). Every open call
  /// screen listens to the meeting and leaves when it appears; the Live
  /// card and Join buttons go away.
  ///
  /// A transaction, so it fails fast offline instead of queueing (the host
  /// stays in the call and sees an error). Already ended = done. Throws
  /// [MeetingClosedException] if the meeting is gone or cancelled and
  /// [MeetingNotStartedException] before the host's first join.
  Future<void> endForEveryone(String meetingId) => _firestore
      .runTransaction((tx) async {
        final ref = _meetings.doc(meetingId);
        final current = _tryParse(await tx.get(ref));
        if (current == null || current.isCancelled) {
          throw const MeetingClosedException();
        }
        if (current.endedAt != null) return;
        if (current.startedAt == null) {
          throw const MeetingNotStartedException();
        }
        tx.update(ref, {'endedAt': FieldValue.serverTimestamp()});
      })
      .timeout(endMeetingTimeout);

  /// A participant's own reply: only `rsvp.<uid>` (and `updatedAt`)
  /// change, as the rules require.
  Future<void> setRsvp(String meetingId, String uid, Rsvp reply) =>
      _meetings.doc(meetingId).update({
        FieldPath(['rsvp', uid]): reply.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// A plain delete (organizer only, before the start, in the rules), with
  /// no notices; [cancel] is the user-facing action.
  Future<void> delete(String meetingId) => _meetings.doc(meetingId).delete();

  static Map<String, dynamic> _payload({
    required String type,
    required String recipient,
    required String organizerUid,
    required String organizerName,
    required String title,
    required String projectId,
    required String meetingId,
    required String detail,
    DateTime? startAt,
  }) => meetingNotification(
    type: type,
    recipient: recipient,
    organizerUid: organizerUid,
    organizerName: organizerName,
    meetingTitle: title,
    projectId: projectId,
    meetingId: meetingId,
    detail: detail,
    meetingStartAt: startAt,
  )..['createdAt'] = FieldValue.serverTimestamp();

  /// Skips docs with an unknown status (rules prevent them) instead of
  /// failing the whole list.
  static Meeting? _tryParse(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) return null;
    try {
      return Meeting.fromMap(doc.id, data);
    } on FormatException {
      return null;
    }
  }
}
