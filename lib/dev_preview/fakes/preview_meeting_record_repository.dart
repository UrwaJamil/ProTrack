import '../../features/meetings/data/meeting.dart';
import '../../features/meetings/data/meeting_record.dart';
import '../../features/meetings/data/meeting_record_repository.dart';
import 'live_store.dart';
import 'preview_meeting_repository.dart' show PreviewPermissionDenied;

/// In-memory [MeetingRecordRepository] for the dev preview and tests. It
/// refuses what `firestore.rules` refuses: anyone but an Admin
/// ([isAdmin]); an existing record of someone else (by its own
/// organizerId, even if the meeting is gone); creating one for a meeting
/// I don't organize, or before it has ended (cancelled meetings are
/// deleted, so they get none); over-long text.
class PreviewMeetingRecordRepository implements MeetingRecordRepository {
  PreviewMeetingRecordRepository({
    required this.currentUid,
    required this.meetingOf,
    required this.isAdmin,
    Iterable<MeetingRecord> records = const [],
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    for (final r in records) {
      _records[r.meetingId] = r;
    }
  }

  final String? Function() currentUid;
  final Meeting? Function(String id) meetingOf;
  final bool Function(String uid) isAdmin;
  final DateTime Function() _now;

  final _records = <String, MeetingRecord>{};
  final _store = LiveStore();

  /// Every write, for tests ("save:mid", "delete:mid").
  final calls = <String>[];

  MeetingRecord? record(String meetingId) => _records[meetingId];

  String _admin() {
    final me = currentUid();
    if (me == null || !isAdmin(me)) {
      throw const PreviewPermissionDenied('Admins only');
    }
    return me;
  }

  /// Existing: by its own organizerId. Missing: the meeting's organizer.
  void _checkAccess(String meetingId, String me) {
    final r = _records[meetingId];
    final owner = r?.organizerId ?? meetingOf(meetingId)?.organizerId;
    if (owner != me) throw const PreviewPermissionDenied('not the host');
  }

  @override
  Stream<List<MeetingRecord>> watchMine(String uid) {
    try {
      if (_admin() != uid) {
        throw const PreviewPermissionDenied('not your records');
      }
    } on PreviewPermissionDenied catch (e) {
      return Stream.error(e);
    }
    return _store.watch(
      () => [
        for (final r in _records.values)
          if (r.organizerId == uid) r,
      ],
    );
  }

  @override
  Stream<MeetingRecord?> watch(String meetingId) {
    try {
      _checkAccess(meetingId, _admin());
    } on PreviewPermissionDenied catch (e) {
      return Stream.error(e);
    }
    return _store.watch(() => _records[meetingId]);
  }

  @override
  Future<void> save({
    required String meetingId,
    required String me,
    required String transcript,
    required String notes,
  }) async {
    if (me != _admin()) throw const PreviewPermissionDenied('not me');
    if (validateRecord(transcript: transcript, notes: notes) != null) {
      throw const PreviewPermissionDenied('too long');
    }
    final now = _now();
    final existing = _records[meetingId];
    if (existing == null) {
      final m = meetingOf(meetingId);
      if (m == null || m.organizerId != me) {
        throw const PreviewPermissionDenied('not the host');
      }
      _checkCreate(m, now);
    } else if (existing.organizerId != me) {
      throw const PreviewPermissionDenied('not the host');
    }
    _records[meetingId] = MeetingRecord(
      meetingId: meetingId,
      organizerId: me,
      transcript: transcript,
      notes: notes,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    calls.add('save:$meetingId');
    _store.notify();
  }

  /// The rules' create window: only once the meeting has ended.
  void _checkCreate(Meeting m, DateTime now) {
    if (m.endAt.isAfter(now)) {
      throw const PreviewPermissionDenied('meeting not over yet');
    }
  }

  @override
  Future<void> delete(String meetingId) async {
    final me = _admin();
    if (_records[meetingId]?.organizerId != me) {
      throw const PreviewPermissionDenied('not the host');
    }
    _records.remove(meetingId);
    calls.add('delete:$meetingId');
    _store.notify();
  }
}
