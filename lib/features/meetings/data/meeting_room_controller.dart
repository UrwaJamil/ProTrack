import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

/// Where the call is. The screen shows the lobby in [idle], a spinner in
/// [connecting], a banner in [reconnecting], and an error with Retry in
/// [failed].
enum CallConnectionState {
  idle,
  connecting,
  connected,
  reconnecting,
  disconnected,
  failed,
}

/// One person in the call, as the UI sees them (no SDK types).
@immutable
class CallParticipant {
  const CallParticipant({
    required this.identity,
    required this.name,
    this.isLocal = false,
    this.micOn = false,
    this.cameraOn = false,
    this.speaking = false,
    this.screenSharing = false,
    this.video,
  });

  /// The Firebase uid (the token's identity).
  final String identity;
  final String name;
  final bool isLocal;
  final bool micOn;
  final bool cameraOn;
  final bool speaking;
  final bool screenSharing;

  /// An opaque video handle for [MeetingRoomController.videoView]; null =
  /// no video to show (camera off or not subscribed yet).
  final Object? video;

  bool get hasVideo => video != null;
}

/// The data messages the app sends in a call (topic [callSignalTopic]).
enum CallSignalType {
  /// The host ended the meeting for everyone: clients leave.
  meetingEnded('meeting-ended'),

  /// The host asks one participant to mute (they mute themselves).
  muteRequest('mute-request'),

  /// The host started the audio recording (topic [recordingSignalTopic];
  /// data: `by` = host name, `elapsedSec` = seconds already recorded).
  /// Re-sent to people who join later.
  recordingStarted('recording-started', topic: recordingSignalTopic),

  /// The host stopped the audio recording.
  recordingStopped('recording-stopped', topic: recordingSignalTopic);

  const CallSignalType(this.value, {this.topic = callSignalTopic});

  final String value;

  /// The LiveKit data topic this signal travels on.
  final String topic;

  static CallSignalType? tryParse(Object? value) {
    for (final t in values) {
      if (t.value == value) return t;
    }
    return null;
  }
}

/// The data-message topic for [CallSignalType]s.
const callSignalTopic = 'protrack';

/// The data-message topic for the recording signals.
const recordingSignalTopic = 'recording';

/// Every topic a [CallSignal] may arrive on.
const callSignalTopics = {callSignalTopic, recordingSignalTopic};

/// A received [CallSignalType] and who sent it (their identity / uid).
/// Only the organizer's meeting-ended / mute signals are obeyed.
@immutable
class CallSignal {
  const CallSignal(this.type, {required this.from, this.data = const {}});

  final CallSignalType type;
  final String from;

  /// Small JSON payload (recording signals only; empty otherwise).
  final Map<String, Object?> data;

  List<int> encode() => utf8.encode(
    jsonEncode({'type': type.value, if (data.isNotEmpty) 'data': data}),
  );

  /// Null for anything that isn't one of ours.
  static CallSignal? decode(List<int> bytes, {required String from}) {
    try {
      final map = jsonDecode(utf8.decode(bytes));
      if (map is! Map) return null;
      final type = CallSignalType.tryParse(map['type']);
      if (type == null) return null;
      final data = map['data'];
      return CallSignal(
        type,
        from: from,
        data: data is Map ? data.cast<String, Object?>() : const {},
      );
    } catch (_) {
      return null;
    }
  }
}

/// Camera / microphone access was refused (browser prompt or Android
/// permission dialog).
class CallPermissionException implements Exception {
  const CallPermissionException();

  @override
  String toString() =>
      'Camera or microphone access was denied. Allow it in your browser or '
      'device settings, then try again.';
}

/// One call, behind an interface so screens and tests don't depend on
/// LiveKit: `LiveKitRoomController` in the app, a fake in widget tests and
/// the dev preview. A controller is used for one call: create it, preview,
/// [connect], and [leave] (which also releases the camera and mic).
abstract class MeetingRoomController extends ChangeNotifier {
  CallConnectionState get state;

  /// A short, user-facing reason when [state] is [CallConnectionState.failed]
  /// or a device problem happened (e.g. permission denied).
  String? get error;

  /// The local person first, then everyone else in join order.
  List<CallParticipant> get participants;

  CallParticipant? get local =>
      participants.where((p) => p.isLocal).firstOrNull;

  List<CallParticipant> get remotes => [
    for (final p in participants)
      if (!p.isLocal) p,
  ];

  bool get micEnabled;
  bool get cameraEnabled;
  bool get screenSharing;

  /// Front / back camera (phones only).
  bool get canSwitchCamera;

  /// Screen sharing (web only for now).
  bool get canScreenShare;

  /// Signals from other people (organizer checks are the screen's job).
  Stream<CallSignal> get signals;

  /// The lobby's camera preview; [cameraEnabled] follows it.
  Future<void> setPreviewCamera(bool enabled);

  /// The lobby's mic toggle (nothing is captured until [connect]).
  void setPreviewMic(bool enabled);

  /// The lobby's preview video, or null when the camera is off.
  Widget? previewView();

  /// [identity] and [name] are display hints for fakes; LiveKit takes
  /// both from the token.
  Future<void> connect({
    required String url,
    required String token,
    required String identity,
    required String name,
  });

  Future<void> setMic(bool enabled);
  Future<void> setCamera(bool enabled);
  Future<void> switchCamera();
  Future<void> setScreenShare(bool enabled);

  /// Sends [type] (with [data]) to everyone, or only to [to] (identities).
  Future<void> sendSignal(
    CallSignalType type, {
    List<String>? to,
    Map<String, Object?> data = const {},
  });

  /// The video of [participant] (must have [CallParticipant.hasVideo]).
  Widget videoView(CallParticipant participant, {bool mirror = false});

  /// Leaves the room and releases the camera and microphone. Safe to call
  /// more than once.
  Future<void> leave();
}
