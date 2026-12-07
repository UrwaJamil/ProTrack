import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/meetings/data/meeting_room_controller.dart';

/// An in-memory [MeetingRoomController] for widget tests and the dev
/// preview: no network, no camera. [others] are already "in the room" when
/// you connect; tests can add people, send signals, and read [calls].
class FakeMeetingRoomController extends MeetingRoomController {
  FakeMeetingRoomController({
    List<CallParticipant> others = const [],
    this.failConnect = false,
    this.denyCamera = false,
    this.canSwitchCamera = true,
    this.canScreenShare = false,
    this.signalsAfterConnect = const [],
  }) : _others = [...others];

  /// Dev preview: data messages "sent" by others shortly after you join
  /// (e.g. the host's recording-started).
  final List<CallSignal> signalsAfterConnect;

  /// [connect] fails (the screen shows the error with Retry).
  bool failConnect;

  /// Turning the camera on fails like a refused permission prompt.
  final bool denyCamera;

  @override
  final bool canSwitchCamera;

  @override
  final bool canScreenShare;

  final List<CallParticipant> _others;
  final _signals = StreamController<CallSignal>.broadcast();

  /// Everything sent through [sendSignal].
  final sentSignals =
      <({CallSignalType type, List<String>? to, Map<String, Object?> data})>[];

  /// Everything the screen asked for, in order (e.g. `mic:false`,
  /// `signal:meeting-ended`, `leave`).
  final calls = <String>[];

  CallConnectionState _state = CallConnectionState.idle;
  String? _error;
  bool _mic = true;
  bool _camera = false;
  bool _screen = false;
  bool _left = false;
  String _identity = 'me';
  String _name = 'You';

  /// The url and token [connect] was given.
  String? connectedUrl;
  String? connectedToken;

  bool get hasLeft => _left;

  @override
  CallConnectionState get state => _state;

  @override
  String? get error => _error;

  @override
  bool get micEnabled => _mic;

  @override
  bool get cameraEnabled => _camera;

  @override
  bool get screenSharing => _screen;

  @override
  Stream<CallSignal> get signals => _signals.stream;

  @override
  List<CallParticipant> get participants => _state == CallConnectionState.idle
      ? const []
      : [
          CallParticipant(
            identity: _identity,
            name: _name,
            isLocal: true,
            micOn: _mic,
            cameraOn: _camera,
            screenSharing: _screen,
            video: _camera ? 'fake-video' : null,
          ),
          // You can't be in the room twice (the preview's Member is one of
          // the mock people).
          for (final o in _others)
            if (o.identity != _identity) o,
        ];

  void _changed() {
    if (!_left) notifyListeners();
  }

  /// Someone joins (tests: grid sizes).
  void addRemote(CallParticipant p) {
    _others.add(p);
    _changed();
  }

  /// Delivers a data message as if [CallSignal.from] sent it.
  void emitSignal(CallSignal signal) => _signals.add(signal);

  /// Someone leaves.
  void removeRemote(String identity) {
    _others.removeWhere((p) => p.identity == identity);
    _changed();
  }

  /// Simulates a network drop / recovery.
  void setConnectionState(CallConnectionState state) {
    _state = state;
    _changed();
  }

  @override
  Future<void> setPreviewCamera(bool enabled) async {
    calls.add('preview-camera:$enabled');
    if (enabled && denyCamera) {
      _camera = false;
      _error = const CallPermissionException().toString();
    } else {
      _camera = enabled;
      _error = null;
    }
    _changed();
  }

  @override
  void setPreviewMic(bool enabled) {
    calls.add('preview-mic:$enabled');
    _mic = enabled;
    _changed();
  }

  @override
  Widget? previewView() =>
      _camera ? const _FakeVideo(key: ValueKey('fake-preview-video')) : null;

  @override
  Future<void> connect({
    required String url,
    required String token,
    required String identity,
    required String name,
  }) async {
    calls.add('connect');
    connectedUrl = url;
    connectedToken = token;
    _identity = identity;
    _name = name;
    _state = CallConnectionState.connecting;
    _changed();
    await Future<void>.delayed(Duration.zero);
    if (failConnect) {
      _state = CallConnectionState.failed;
      _error =
          "We couldn't connect to the meeting. Check your connection "
          'and try again.';
    } else {
      _state = CallConnectionState.connected;
      _error = null;
      if (signalsAfterConnect.isNotEmpty) {
        Timer(const Duration(milliseconds: 600), () {
          for (final s in signalsAfterConnect) {
            if (!_signals.isClosed && !_left) _signals.add(s);
          }
        });
      }
    }
    _changed();
  }

  @override
  Future<void> setMic(bool enabled) async {
    calls.add('mic:$enabled');
    _mic = enabled;
    _changed();
  }

  @override
  Future<void> setCamera(bool enabled) async {
    calls.add('camera:$enabled');
    if (enabled && denyCamera) {
      _error = const CallPermissionException().toString();
    } else {
      _camera = enabled;
    }
    _changed();
  }

  @override
  Future<void> switchCamera() async => calls.add('switch-camera');

  @override
  Future<void> setScreenShare(bool enabled) async {
    calls.add('screen:$enabled');
    _screen = enabled;
    _changed();
  }

  @override
  Future<void> sendSignal(
    CallSignalType type, {
    List<String>? to,
    Map<String, Object?> data = const {},
  }) async {
    sentSignals.add((type: type, to: to, data: data));
    calls.add(
      to == null
          ? 'signal:${type.value}'
          : 'signal:${type.value}:${to.join(',')}',
    );
  }

  @override
  Widget videoView(CallParticipant participant, {bool mirror = false}) =>
      _FakeVideo(key: ValueKey('fake-video-${participant.identity}'));

  @override
  Future<void> leave() async {
    if (_left) return;
    calls.add('leave');
    _left = true;
    _state = CallConnectionState.disconnected;
    await _signals.close();
  }
}

/// A soft gradient standing in for a camera picture.
class _FakeVideo extends StatelessWidget {
  const _FakeVideo({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primary, colors.secondary],
        ),
      ),
      child: Center(
        child: Icon(Icons.videocam, color: colors.onPrimary, size: 32),
      ),
    );
  }
}
