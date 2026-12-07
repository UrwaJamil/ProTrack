import 'package:flutter/foundation.dart';

import 'recorder_client.dart';

/// Where the host's audio recording stands in the call.
enum MeetingRecordingState { idle, starting, recording, stopping, error }

/// The host-only Record button's state and actions. The real one
/// ([RecorderMeetingRecordingController]) drives the recorder service on
/// the host's laptop; tests and the dev preview use fakes.
abstract class MeetingRecordingController extends ChangeNotifier {
  /// False when this build has no `RECORDER_URL` (the button then explains
  /// that recording isn't set up).
  bool get isAvailable;

  MeetingRecordingState get state;

  bool get isRecording => state == MeetingRecordingState.recording;

  /// Starting / stopping: the button is busy.
  bool get isBusy =>
      state == MeetingRecordingState.starting ||
      state == MeetingRecordingState.stopping;

  /// When the current recording began (local clock), while recording.
  DateTime? get startedAt;

  /// The current (or just stopped) recording's id.
  String? get recordingId;

  /// The last failure (state [MeetingRecordingState.error], or a stop that
  /// failed while the recording keeps running).
  RecorderException? get error;

  /// Starts recording [meetingId]. Throws [RecorderException] (the state is
  /// then [MeetingRecordingState.error]).
  Future<void> start({required String meetingId});

  /// Stops the recording; returns its id (null if nothing was running).
  /// Throws [RecorderException] (the state goes back to recording).
  Future<String?> stop();
}

/// Starts / stops recordings through [RecorderClient] (POST
/// /recording/start|stop with the Firebase ID token).
class RecorderMeetingRecordingController extends MeetingRecordingController {
  RecorderMeetingRecordingController({
    required this._client,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final RecorderClient? _client;
  final DateTime Function() _now;

  var _state = MeetingRecordingState.idle;
  DateTime? _startedAt;
  String? _recordingId;
  String? _meetingId;
  RecorderException? _error;
  var _disposed = false;

  @override
  bool get isAvailable => _client?.isConfigured ?? false;

  @override
  MeetingRecordingState get state => _state;

  @override
  DateTime? get startedAt => _startedAt;

  @override
  String? get recordingId => _recordingId;

  @override
  RecorderException? get error => _error;

  void _set(MeetingRecordingState s) {
    _state = s;
    if (!_disposed) notifyListeners();
  }

  @override
  Future<void> start({required String meetingId}) async {
    if (isRecording || isBusy) return;
    final client = _client;
    if (client == null || !client.isConfigured) {
      _error = const RecorderException(RecorderErrorKind.notConfigured);
      _set(MeetingRecordingState.error);
      throw _error!;
    }
    _meetingId = meetingId;
    _error = null;
    _set(MeetingRecordingState.starting);
    try {
      final res = await client.start(meetingId);
      _recordingId = res.recordingId;
      _startedAt = _now().subtract(res.elapsed);
      _set(MeetingRecordingState.recording);
    } on RecorderException catch (e) {
      debugPrint('recording start failed: ${e.kind.name} ${e.code ?? ''}');
      _error = e;
      _set(MeetingRecordingState.error);
      rethrow;
    }
  }

  @override
  Future<String?> stop() async {
    if (_state == MeetingRecordingState.error) {
      _error = null;
      _set(MeetingRecordingState.idle);
      return null;
    }
    if (!isRecording) return null;
    final client = _client!;
    _set(MeetingRecordingState.stopping);
    try {
      await client.stop(_meetingId!);
      _startedAt = null;
      _error = null;
      _set(MeetingRecordingState.idle);
      return _recordingId;
    } on RecorderException catch (e) {
      debugPrint('recording stop failed: ${e.kind.name} ${e.code ?? ''}');
      _error = e;
      _set(MeetingRecordingState.recording);
      rethrow;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
