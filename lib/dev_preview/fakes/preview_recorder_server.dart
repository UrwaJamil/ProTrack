import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../features/meetings/data/meeting.dart';
import '../../features/meetings/data/meeting_recording.dart';
import '../../features/meetings/data/recording_file_saver.dart';
import '../../features/meetings/data/recording_player.dart';
import 'preview_meeting_recording_repository.dart';

/// An in-memory stand-in for the recorder service (`server/recorder/`) as
/// an [http.Client]: the same endpoints, auth and errors, writing the
/// metadata into [recordings]. Used by the dev preview and widget tests
/// (which also read [calls]).
class PreviewRecorderServer extends http.BaseClient {
  PreviewRecorderServer({
    required this.recordings,
    required this.meetingOf,
    required this.isAdmin,
    required this.uidOfToken,
    DateTime Function()? now,
    this.maxJobs = 2,
  }) : _now = now ?? DateTime.now;

  final PreviewMeetingRecordingRepository recordings;
  final Meeting? Function(String id) meetingOf;
  final bool Function(String uid) isAdmin;

  /// The "verified" uid of a bearer token (null = invalid).
  final String? Function(String token) uidOfToken;
  final DateTime Function() _now;
  final int maxJobs;

  /// False = every call fails like a laptop that's off / elsewhere.
  bool reachable = true;

  /// Test hook: the next start answers this status (e.g. 429).
  int? failNextStartWith;

  /// Every request, e.g. `POST /recording/start mt1`.
  final calls = <String>[];

  /// meetingId -> running recording id.
  final _active = <String, String>{};
  var _n = 0;

  /// What a downloaded "file" contains (a few bytes; nothing is recorded).
  static final fileBytes = Uint8List.fromList(utf8.encode('OggS preview'));

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final body = request is http.Request ? request.body : '';
    final segments = request.url.pathSegments;
    calls.add(
      '${request.method} $path${body.isEmpty ? '' : ' ${_meetingIdOf(body)}'}',
    );
    await Future<void>.value(); // async like a network call (no timer)
    if (!reachable) throw http.ClientException('unreachable', request.url);
    if (path == '/health') return _json(200, {'ok': true});

    final token = (request.headers['Authorization'] ?? '').replaceFirst(
      'Bearer ',
      '',
    );
    final uid = uidOfToken(token);
    if (uid == null) return _json(401, {'error': 'invalid-token'});
    if (!isAdmin(uid)) return _json(403, {'error': 'not-admin'});

    if (request.method == 'POST' && path == '/recording/start') {
      return _start(uid, _meetingIdOf(body));
    }
    if (request.method == 'POST' && path == '/recording/stop') {
      return _stop(uid, _meetingIdOf(body));
    }
    if (segments.length >= 3 && segments.first == 'recordings') {
      final rec = recordings.byId(segments[2]);
      if (rec == null || rec.meetingId != segments[1]) {
        return _json(404, {'error': 'recording-not-found'});
      }
      if (rec.organizerId != uid) return _json(403, {'error': 'not-organizer'});
      if (_active[rec.meetingId] == rec.id) {
        return _json(409, {'error': 'still-recording'});
      }
      if (request.method == 'GET' && segments.length == 4) {
        return http.StreamedResponse(
          Stream.value(fileBytes),
          200,
          contentLength: fileBytes.length,
          headers: {'content-type': 'audio/ogg'},
        );
      }
      if (request.method == 'DELETE' && segments.length == 3) {
        recordings.remove(rec.id);
        return _json(200, {'deleted': true});
      }
    }
    return _json(404, {'error': 'not-found'});
  }

  String _meetingIdOf(String body) {
    try {
      final map = jsonDecode(body);
      return map is Map ? '${map['meetingId']}' : '';
    } catch (_) {
      return '';
    }
  }

  http.StreamedResponse _start(String uid, String meetingId) {
    final m = meetingOf(meetingId);
    if (m == null) return _json(404, {'error': 'meeting-not-found'});
    if (m.organizerId != uid) return _json(403, {'error': 'not-organizer'});
    if (!m.inApp) return _json(403, {'error': 'not-in-app'});
    final fail = failNextStartWith;
    if (fail != null) {
      failNextStartWith = null;
      return _json(fail, {'error': 'test-$fail'});
    }
    final running = _active[meetingId];
    if (running != null) {
      final r = recordings.byId(running)!;
      return _json(200, {
        'recordingId': running,
        'elapsedSec': _now().difference(r.startedAt!).inSeconds,
        'alreadyRunning': true,
      });
    }
    if (_active.length >= maxJobs) {
      return _json(429, {'error': 'too-many-jobs'});
    }
    final id = 'prev-rec-${++_n}';
    _active[meetingId] = id;
    recordings.put(
      MeetingRecording(
        id: id,
        meetingId: meetingId,
        organizerId: uid,
        status: MeetingRecordingStatus.recording,
        startedAt: _now(),
        fileName: '$id.ogg',
      ),
    );
    return _json(200, {
      'recordingId': id,
      'elapsedSec': 0,
      'alreadyRunning': false,
    });
  }

  http.StreamedResponse _stop(String uid, String meetingId) {
    final id = _active[meetingId];
    if (id == null) return _json(200, {'stopped': false});
    final r = recordings.byId(id)!;
    if (r.organizerId != uid) return _json(403, {'error': 'not-organizer'});
    _active.remove(meetingId);
    final secs = _now().difference(r.startedAt!).inSeconds;
    recordings.put(
      MeetingRecording(
        id: id,
        meetingId: meetingId,
        organizerId: uid,
        status: MeetingRecordingStatus.ready,
        startedAt: r.startedAt,
        endedAt: _now(),
        durationSec: secs,
        sizeBytes: secs * 4000, // ~32 kbps
        fileName: r.fileName,
      ),
    );
    return _json(200, {'stopped': true, 'recordingId': id});
  }

  http.StreamedResponse _json(int status, Map<String, Object?> body) {
    final bytes = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(
      Stream.value(bytes),
      status,
      contentLength: bytes.length,
      headers: {'content-type': 'application/json'},
    );
  }
}

/// Every request fails like a recorder laptop that is off or on another
/// network.
class OfflineHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await Future<void>.value(); // async like a network call (no timer)
    throw http.ClientException('unreachable', request.url);
  }
}

/// A silent [RecordingPlayer]: play advances the position on a timer (no
/// audio plugin). Tests read [calls].
class PreviewRecordingPlayer implements RecordingPlayer {
  PreviewRecordingPlayer({
    this.length = const Duration(minutes: 12, seconds: 30),
  });

  final Duration length;
  final calls = <String>[];
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _playing = StreamController<bool>.broadcast();
  Timer? _ticker;
  var _at = Duration.zero;
  var _speed = 1.0;

  @override
  Stream<Duration> get position => _position.stream;

  @override
  Stream<Duration> get duration => _duration.stream;

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Future<void> load(Uint8List bytes) async {
    calls.add('load:${bytes.length}');
    scheduleMicrotask(() {
      if (!_duration.isClosed) _duration.add(length);
    });
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing.add(true);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      _at += Duration(milliseconds: (500 * _speed).round());
      if (_at >= length) {
        _at = length;
        _ticker?.cancel();
        _playing.add(false);
      }
      _position.add(_at);
    });
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _ticker?.cancel();
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration to) async {
    calls.add('seek:${to.inSeconds}');
    _at = to;
    _position.add(_at);
  }

  @override
  Future<void> setSpeed(double speed) async {
    calls.add('speed:$speed');
    _speed = speed;
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    _ticker?.cancel();
    await _position.close();
    await _duration.close();
    await _playing.close();
  }
}

/// "Saves" nothing; reports a fixed place. Tests read [saved].
class PreviewRecordingFileSaver extends RecordingFileSaver {
  PreviewRecordingFileSaver();

  final saved = <String>[];

  @override
  Future<String> save(Uint8List bytes, String fileName) async {
    saved.add(fileName);
    return 'Downloads/$fileName';
  }
}
