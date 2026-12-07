import 'package:cloud_firestore/cloud_firestore.dart';

enum MeetingRecordingStatus {
  recording('recording', 'Recording…'),
  ready('ready', 'Ready'),
  failed('failed', 'Failed');

  const MeetingRecordingStatus(this.value, this.label);

  final String value;

  /// Shown in the status badge.
  final String label;

  static MeetingRecordingStatus fromValue(Object? v) => switch (v) {
    'recording' => recording,
    'ready' => ready,
    _ => failed,
  };
}

/// `meetingRecords/{meetingId}/recordings/{recordingId}`: one audio
/// recording's metadata, written only by the recorder service on the
/// host's laptop (the audio file itself stays on that laptop). Readable
/// only by the host Admin (rules).
class MeetingRecording {
  const MeetingRecording({
    required this.id,
    required this.meetingId,
    required this.organizerId,
    required this.status,
    this.startedAt,
    this.endedAt,
    this.durationSec = 0,
    this.sizeBytes = 0,
    this.fileName = '',
    this.format = 'ogg-opus',
    this.errorCode,
  });

  final String id;
  final String meetingId;
  final String organizerId;
  final MeetingRecordingStatus status;

  /// Null while the server timestamp is pending.
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int durationSec;
  final int sizeBytes;
  final String fileName;
  final String format;
  final String? errorCode;

  bool get isReady => status == MeetingRecordingStatus.ready;

  Duration get duration => Duration(seconds: durationSec);

  factory MeetingRecording.fromMap(String id, Map<String, dynamic> map) =>
      MeetingRecording(
        id: id,
        meetingId: map['meetingId'] as String? ?? '',
        organizerId: map['organizerId'] as String? ?? '',
        status: MeetingRecordingStatus.fromValue(map['status']),
        startedAt: (map['startedAt'] as Timestamp?)?.toDate(),
        endedAt: (map['endedAt'] as Timestamp?)?.toDate(),
        durationSec: (map['durationSec'] as num?)?.toInt() ?? 0,
        sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
        fileName: map['fileName'] as String? ?? '',
        format: map['format'] as String? ?? 'ogg-opus',
        errorCode: map['errorCode'] as String?,
      );
}

/// Newest first (pending timestamps first: they were just written).
List<MeetingRecording> sortRecordings(Iterable<MeetingRecording> list) =>
    [...list]..sort((a, b) {
      final x = a.startedAt, y = b.startedAt;
      if (x == null && y == null) return b.id.compareTo(a.id);
      if (x == null) return -1;
      if (y == null) return 1;
      return y.compareTo(x);
    });

/// "12:30" / "1:02:05".
String formatRecordingDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '$m:$ss';
}

/// "5.8 MB" / "640 KB" / "0 KB".
String formatRecordingSize(int bytes) {
  if (bytes >= 1000 * 1000) {
    return '${(bytes / (1000 * 1000)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1000).round()} KB';
}
