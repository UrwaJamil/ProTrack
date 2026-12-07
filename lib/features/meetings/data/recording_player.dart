import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Plays one downloaded recording (play / pause, seek, speed). Behind an
/// interface so widget tests and the dev preview use a fake (the real one
/// needs the audioplayers platform plugin).
abstract class RecordingPlayer {
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<bool> get playing;

  /// Loads the whole `.ogg` file from memory (web and Android alike).
  Future<void> load(Uint8List bytes);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

/// [RecordingPlayer] on the free audioplayers package.
class AudioplayersRecordingPlayer implements RecordingPlayer {
  final _player = AudioPlayer();

  @override
  Stream<Duration> get position => _player.onPositionChanged;

  @override
  Stream<Duration> get duration => _player.onDurationChanged;

  @override
  Stream<bool> get playing =>
      _player.onPlayerStateChanged.map((s) => s == PlayerState.playing);

  @override
  Future<void> load(Uint8List bytes) async {
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSource(BytesSource(bytes, mimeType: 'audio/ogg'));
  }

  @override
  Future<void> play() => _player.resume();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> setSpeed(double speed) => _player.setPlaybackRate(speed);

  @override
  Future<void> dispose() => _player.dispose();
}
