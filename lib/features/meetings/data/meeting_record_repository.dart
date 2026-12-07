import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/user_repository.dart';
import 'meeting_record.dart';

final meetingRecordRepositoryProvider = Provider<MeetingRecordRepository>(
  (ref) => MeetingRecordRepository(ref.watch(firestoreProvider)),
);

/// `meetingRecords/{meetingId}`. The rules let only the hosting Admin read
/// or write a record (others are refused even as participants).
class MeetingRecordRepository {
  MeetingRecordRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection('meetingRecords');

  /// Every record I host (a single equality: no composite index).
  Stream<List<MeetingRecord>> watchMine(String uid) => _records
      .where('organizerId', isEqualTo: uid)
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs)
            MeetingRecord.fromMap(doc.id, doc.data()),
        ],
      );

  /// `null` until the first save.
  Stream<MeetingRecord?> watch(String meetingId) =>
      _records.doc(meetingId).snapshots().map((doc) {
        final data = doc.data();
        return data == null ? null : MeetingRecord.fromMap(doc.id, data);
      });

  /// Creates or updates the record (a transaction, so the first save and
  /// an edit from another device can't overwrite each other's createdAt).
  /// An update also deletes [MeetingRecord.legacyFields], which records
  /// from the removed live transcription may still hold (the rules refuse
  /// them).
  Future<void> save({
    required String meetingId,
    required String me,
    required String transcript,
    required String notes,
  }) {
    final ref = _records.doc(meetingId);
    return _firestore.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final write = meetingRecordWrite(
        meetingId: meetingId,
        me: me,
        transcript: transcript,
        notes: notes,
        exists: snap.exists,
        now: FieldValue.serverTimestamp(),
      );
      if (snap.exists) {
        tx.update(ref, {
          ...write,
          for (final field in MeetingRecord.legacyFields)
            field: FieldValue.delete(),
        });
      } else {
        tx.set(ref, write);
      }
    });
  }

  Future<void> delete(String meetingId) => _records.doc(meetingId).delete();
}
