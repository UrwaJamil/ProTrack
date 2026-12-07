import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/user_repository.dart';
import 'meeting_recording.dart';

final meetingRecordingRepositoryProvider = Provider<MeetingRecordingRepository>(
  (ref) => FirestoreMeetingRecordingRepository(ref.watch(firestoreProvider)),
);

/// Read-only view of `meetingRecords/{meetingId}/recordings` (only the
/// recorder service writes; deleting goes through it too).
abstract class MeetingRecordingRepository {
  /// [meetingId]'s recordings that [uid] organizes, newest first.
  Stream<List<MeetingRecording>> watch(String meetingId, String uid);
}

class FirestoreMeetingRecordingRepository
    implements MeetingRecordingRepository {
  FirestoreMeetingRecordingRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// The rules need the organizerId filter on list; sorted in the app, so
  /// no composite index.
  @override
  Stream<List<MeetingRecording>> watch(String meetingId, String uid) =>
      _firestore
          .collection('meetingRecords')
          .doc(meetingId)
          .collection('recordings')
          .where('organizerId', isEqualTo: uid)
          .snapshots()
          .map(
            (snap) => sortRecordings([
              for (final d in snap.docs)
                MeetingRecording.fromMap(d.id, d.data()),
            ]),
          );
}
