import '../../features/meetings/data/meeting_recording.dart';
import '../../features/meetings/data/meeting_recording_repository.dart';
import 'live_store.dart';
import 'preview_meeting_repository.dart' show PreviewPermissionDenied;

/// In-memory recordings metadata for the dev preview and tests. Reading
/// follows `firestore.rules`: only an Admin ([isAdmin]), only recordings
/// whose own organizerId is them. Writes happen only through the fake
/// recorder ([PreviewRecorderServer]), like the real service.
class PreviewMeetingRecordingRepository implements MeetingRecordingRepository {
  PreviewMeetingRecordingRepository({
    required this.isAdmin,
    Iterable<MeetingRecording> recordings = const [],
  }) {
    for (final r in recordings) {
      _byId[r.id] = r;
    }
  }

  final bool Function(String uid) isAdmin;
  final _byId = <String, MeetingRecording>{};
  final _store = LiveStore();

  /// Test hook: make [watch] fail like a rules / network error.
  bool failReads = false;

  Iterable<MeetingRecording> get all => _byId.values;

  MeetingRecording? byId(String id) => _byId[id];

  @override
  Stream<List<MeetingRecording>> watch(String meetingId, String uid) {
    if (failReads) {
      return Stream.error(const PreviewPermissionDenied('reads fail'));
    }
    if (!isAdmin(uid)) {
      return Stream.error(const PreviewPermissionDenied('Admins only'));
    }
    return _store.watch(
      () => sortRecordings([
        for (final r in _byId.values)
          if (r.meetingId == meetingId && r.organizerId == uid) r,
      ]),
    );
  }

  /// The recorder service's writes (server side: no rules check).
  void put(MeetingRecording r) {
    _byId[r.id] = r;
    _store.notify();
  }

  void remove(String id) {
    _byId.remove(id);
    _store.notify();
  }
}
