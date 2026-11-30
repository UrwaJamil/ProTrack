import 'package:cloud_firestore/cloud_firestore.dart';

/// Longest transcript / notes (rules: 50,000 / 2,000).
const maxTranscriptLength = 50000;
const maxRecordNotesLength = 2000;

/// `meetingRecords/{meetingId}`: the host Admin's private transcript and
/// notes for one meeting (v1: pasted or typed; no audio, no automatic
/// transcription).
class MeetingRecord {
  const MeetingRecord({
    required this.meetingId,
    required this.organizerId,
    required this.transcript,
    required this.notes,
    this.createdAt,
    this.updatedAt,
  });

  final String meetingId;
  final String organizerId;
  final String transcript;
  final String notes;

  /// Null while the server timestamp is pending.
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasTranscript => transcript.trim().isNotEmpty;

  factory MeetingRecord.fromMap(String id, Map<String, dynamic> map) =>
      MeetingRecord(
        meetingId: map['meetingId'] as String? ?? id,
        organizerId: map['organizerId'] as String? ?? '',
        transcript: map['transcript'] as String? ?? '',
        notes: map['notes'] as String? ?? '',
        createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
        updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      );
}

/// The write behind "Save": the full record on the first save (with
/// `createdAt`), else the edited fields + `updatedAt`. [now] stands for
/// the server timestamp.
Map<String, Object?> meetingRecordWrite({
  required String meetingId,
  required String me,
  required String transcript,
  required String notes,
  required bool exists,
  required Object now,
}) => {
  if (!exists) ...{
    'meetingId': meetingId,
    'organizerId': me,
    'createdAt': now,
  },
  'transcript': transcript,
  'notes': notes,
  'updatedAt': now,
};

/// `null` when [transcript] / [notes] fit the limits, else the reason.
String? validateRecord({required String transcript, required String notes}) {
  if (transcript.length > maxTranscriptLength) {
    return 'The transcript can be at most $maxTranscriptLength characters';
  }
  if (notes.length > maxRecordNotesLength) {
    return 'Notes can be at most $maxRecordNotesLength characters';
  }
  return null;
}
