import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import 'meeting_room_controller.dart';

/// [MeetingRoomController] on a LiveKit [lk.Room]. Camera and microphone
/// permissions are asked by the SDK (flutter_webrtc) the first time a track
/// is created: the browser prompt on web, the Android permission dialog on
/// phones; a refusal becomes [CallPermissionException]'s message in
/// [error].
class LiveKitRoomController extends MeetingRoomController {
  lk.Room? _room;
  lk.EventsListener<lk.RoomEvent>? _listener;
  lk.LocalVideoTrack? _preview;
  lk.CameraPosition _position = lk.CameraPosition.front;
  final _signals = StreamController<CallSignal>.broadcast();

  CallConnectionState _state = CallConnectionState.idle;
  String? _error;
  bool _mic = true;
  bool _camera = false;
  bool _left = false;

  @override
  CallConnectionState get state => _state;

  @override
  String? get error => _error;

  @override
  bool get micEnabled => _mic;

  @override
  bool get cameraEnabled => _camera;

  @override
  bool get screenSharing =>
      _room?.localParticipant?.isScreenShareEnabled() ?? false;

  @override
  bool get canSwitchCamera =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool get canScreenShare => kIsWeb;

  @override
  Stream<CallSignal> get signals => _signals.stream;

  @override
  List<CallParticipant> get participants {
    final room = _room;
    if (room == null) return const [];
    return [
      if (room.localParticipant case final me?) _map(me, local: true),
      for (final p in room.remoteParticipants.values) _map(p, local: false),
    ];
  }

  CallParticipant _map(lk.Participant p, {required bool local}) {
    lk.VideoTrack? video;
    var screen = false;
    for (final pub in p.videoTrackPublications) {
      final track = pub.track;
      if (track is! lk.VideoTrack || pub.muted) continue;
      if (pub.source == lk.TrackSource.screenShareVideo) {
        video = track;
        screen = true;
        break;
      }
      video ??= track;
    }
    return CallParticipant(
      identity: p.identity,
      name: p.name.isEmpty ? p.identity : p.name,
      isLocal: local,
      micOn: p.isMicrophoneEnabled(),
      cameraOn: p.isCameraEnabled(),
      speaking: p.isSpeaking,
      screenSharing: screen,
      video: video,
    );
  }

  void _set(CallConnectionState state, {String? error}) {
    _state = state;
    _error = error;
    if (!_left) notifyListeners();
  }

  static String _friendly(Object e) {
    final text = e.toString().toLowerCase();
    if (text.contains('permission') ||
        text.contains('notallowed') ||
        text.contains('denied')) {
      return const CallPermissionException().toString();
    }
    return "We couldn't connect to the meeting. Check your connection and "
        'try again.';
  }

  @override
  Future<void> setPreviewCamera(bool enabled) async {
    if (!enabled) {
      final old = _preview;
      _preview = null;
      _camera = false;
      notifyListeners();
      await old?.stop();
      return;
    }
    try {
      _preview ??= await lk.LocalVideoTrack.createCameraTrack(
        lk.CameraCaptureOptions(cameraPosition: _position),
      );
      await _preview!.start();
      _camera = true;
      _error = null;
    } catch (e) {
      _preview = null;
      _camera = false;
      _error = _friendly(e);
    }
    notifyListeners();
  }

  @override
  void setPreviewMic(bool enabled) {
    _mic = enabled;
    notifyListeners();
  }

  @override
  Widget? previewView() {
    final track = _preview;
    if (track == null || !_camera) return null;
    return lk.VideoTrackRenderer(
      track,
      fit: lk.VideoViewFit.cover,
      mirrorMode: lk.VideoViewMirrorMode.mirror,
    );
  }

  @override
  Future<void> connect({
    required String url,
    required String token,
    required String identity,
    required String name,
  }) async {
    _set(CallConnectionState.connecting);
    await _disposeRoom();
    final room = lk.Room(
      roomOptions: lk.RoomOptions(
        adaptiveStream: true,
        dynacast: true,
        defaultCameraCaptureOptions: lk.CameraCaptureOptions(
          cameraPosition: _position,
        ),
      ),
    );
    final listener = room.createListener();
    _room = room;
    _listener = listener;
    listener.listen(_onEvent);
    try {
      await room.prepareConnection(url, token);
      await room.connect(
        url,
        token,
        fastConnectOptions: lk.FastConnectOptions(
          microphone: lk.TrackOption(enabled: _mic),
          camera: _camera && _preview != null
              ? lk.TrackOption(track: _preview)
              : const lk.TrackOption(enabled: false),
        ),
      );
      // The published preview now belongs to the room.
      _preview = null;
      _set(CallConnectionState.connected);
    } catch (e) {
      await _disposeRoom();
      _set(CallConnectionState.failed, error: _friendly(e));
    }
  }

  void _onEvent(lk.RoomEvent event) {
    switch (event) {
      case lk.RoomReconnectingEvent():
        _set(CallConnectionState.reconnecting);
      case lk.RoomReconnectedEvent():
        _set(CallConnectionState.connected);
      case lk.RoomDisconnectedEvent():
        if (!_left) _set(CallConnectionState.disconnected);
      case lk.DataReceivedEvent(:final data, :final topic):
        final from = event.participant?.identity ?? event.participantIdentity;
        if (callSignalTopics.contains(topic)) {
          final signal = CallSignal.decode(data, from: from);
          if (signal != null && !_signals.isClosed) _signals.add(signal);
        }
      default:
        // Joins, leaves, mutes, speakers, subscriptions: redraw.
        if (!_left) notifyListeners();
    }
  }

  Future<void> _run(Future<void> Function(lk.LocalParticipant me) f) async {
    final me = _room?.localParticipant;
    if (me == null) return;
    try {
      await f(me);
      _error = null;
    } catch (e) {
      _error = _friendly(e);
    }
    if (!_left) notifyListeners();
  }

  @override
  Future<void> setMic(bool enabled) => _run((me) async {
    await me.setMicrophoneEnabled(enabled);
    _mic = enabled;
  });

  @override
  Future<void> setCamera(bool enabled) => _run((me) async {
    await me.setCameraEnabled(
      enabled,
      cameraCaptureOptions: lk.CameraCaptureOptions(cameraPosition: _position),
    );
    _camera = enabled;
  });

  @override
  Future<void> switchCamera() async {
    _position = _position == lk.CameraPosition.front
        ? lk.CameraPosition.back
        : lk.CameraPosition.front;
    final preview = _preview;
    if (preview != null) {
      await preview.setCameraPosition(_position);
      notifyListeners();
      return;
    }
    await _run((me) async {
      final pub = me.videoTrackPublications
          .where((p) => p.source == lk.TrackSource.camera)
          .firstOrNull;
      await pub?.track?.setCameraPosition(_position);
    });
  }

  @override
  Future<void> setScreenShare(bool enabled) => _run(
    (me) => me.setScreenShareEnabled(enabled, captureScreenAudio: false),
  );

  @override
  Future<void> sendSignal(
    CallSignalType type, {
    List<String>? to,
    Map<String, Object?> data = const {},
  }) async {
    final me = _room?.localParticipant;
    if (me == null) return;
    await me.publishData(
      CallSignal(type, from: me.identity, data: data).encode(),
      reliable: true,
      topic: type.topic,
      destinationIdentities: to,
    );
  }

  @override
  Widget videoView(CallParticipant participant, {bool mirror = false}) {
    final track = participant.video;
    if (track is! lk.VideoTrack) return const SizedBox.shrink();
    return lk.VideoTrackRenderer(
      track,
      fit: lk.VideoViewFit.cover,
      mirrorMode: mirror
          ? lk.VideoViewMirrorMode.mirror
          : lk.VideoViewMirrorMode.off,
    );
  }

  Future<void> _disposeRoom() async {
    final room = _room;
    final listener = _listener;
    _room = null;
    _listener = null;
    await listener?.dispose();
    if (room != null) {
      try {
        await room.disconnect();
      } catch (_) {
        // Already gone.
      }
      await room.dispose();
    }
  }

  @override
  Future<void> leave() async {
    if (_left) return;
    _left = true;
    final preview = _preview;
    _preview = null;
    await preview?.stop();
    await _disposeRoom();
    await _signals.close();
  }

  @override
  void dispose() {
    unawaited(leave());
    super.dispose();
  }
}
