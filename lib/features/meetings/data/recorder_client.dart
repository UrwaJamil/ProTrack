import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// What went wrong talking to the meeting recorder (`server/recorder/`).
enum RecorderErrorKind {
  /// No `RECORDER_URL` in this build.
  notConfigured('Recording service is not set up'),

  /// Network error / timeout: the laptop is off, asleep, or not on this
  /// network.
  unreachable('Recorder service is not reachable'),

  /// 401 / 403: not the organizer, not an Admin, outside the window, or
  /// not an in-app meeting.
  notAllowed('Not allowed'),

  /// 429: MAX_JOBS recordings are already running on the laptop.
  tooMany('Too many recordings running'),

  /// 409: the recording is still in progress.
  stillRecording('This recording is still in progress'),

  /// 404 / 410: no such recording, or its file is gone from the laptop.
  notFound('The audio file is not on the recorder laptop'),

  /// Anything else (5xx, bad response).
  failed('The recorder had a problem. Try again.');

  const RecorderErrorKind(this.message);

  /// Shown to the user as is.
  final String message;
}

class RecorderException implements Exception {
  const RecorderException(this.kind, {this.code});

  final RecorderErrorKind kind;

  /// The service's error code (e.g. `outside-window`), for logs only.
  final String? code;

  String get message => kind.message;

  @override
  String toString() => 'RecorderException(${kind.name}, ${code ?? '-'})';
}

/// The reply to `POST /recording/start`.
class RecorderStart {
  const RecorderStart({
    required this.recordingId,
    required this.elapsed,
    required this.alreadyRunning,
  });

  final String recordingId;

  /// How much the recorder has already recorded (non-zero when the host
  /// re-presses Record while it's running).
  final Duration elapsed;
  final bool alreadyRunning;
}

/// Talks to the meeting recorder on the host's laptop with the signed-in
/// user's Firebase ID token. [client] is the HTTP client abstraction
/// (`MockClient` in tests). A null [baseUri] (no `RECORDER_URL`) makes
/// every call fail with [RecorderErrorKind.notConfigured].
class RecorderClient {
  RecorderClient({
    required this.baseUri,
    required this._client,
    required this._idToken,
    this.timeout = const Duration(seconds: 15),
    this.downloadTimeout = const Duration(minutes: 5),
  });

  final Uri? baseUri;
  final http.Client _client;
  final Future<String?> Function() _idToken;
  final Duration timeout;
  final Duration downloadTimeout;

  bool get isConfigured => baseUri != null;

  Uri _uri(List<String> segments, [Map<String, String>? query]) {
    final base = baseUri;
    if (base == null) {
      throw const RecorderException(RecorderErrorKind.notConfigured);
    }
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        ...segments,
      ],
      queryParameters: query,
    );
  }

  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await _idToken();
    if (token == null) {
      throw const RecorderException(RecorderErrorKind.notAllowed);
    }
    return {
      'Authorization': 'Bearer $token',
      if (json) 'Content-Type': 'application/json',
    };
  }

  /// Whether the recorder answers `GET /health` (no token needed).
  /// Throws [RecorderErrorKind.notConfigured] without a URL.
  Future<bool> health() async {
    final uri = _uri(['health']);
    try {
      final res = await _client.get(uri).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Starts (or rejoins) the recording of [meetingId].
  Future<RecorderStart> start(String meetingId) async {
    final body = await _post(['recording', 'start'], {'meetingId': meetingId});
    final id = body['recordingId'];
    if (id is! String || id.isEmpty) {
      throw const RecorderException(
        RecorderErrorKind.failed,
        code: 'bad-reply',
      );
    }
    final elapsed = body['elapsedSec'];
    return RecorderStart(
      recordingId: id,
      elapsed: Duration(seconds: elapsed is num ? elapsed.toInt() : 0),
      alreadyRunning: body['alreadyRunning'] == true,
    );
  }

  /// Stops [meetingId]'s recording (a no-op if nothing is running).
  Future<void> stop(String meetingId) async {
    await _post(['recording', 'stop'], {'meetingId': meetingId});
  }

  /// The whole audio file. [onProgress] gets (received, total?) bytes.
  Future<Uint8List> download(
    String meetingId,
    String recordingId, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final request = http.Request(
      'GET',
      _uri(['recordings', meetingId, recordingId, 'file']),
    )..headers.addAll(await _headers());
    return _guard(() async {
      final response = await _client.send(request).timeout(timeout);
      if (response.statusCode != 200) {
        final text = await response.stream.bytesToString();
        throw _errorFor(response.statusCode, text);
      }
      final total = response.contentLength;
      final bytes = BytesBuilder(copy: false);
      await response.stream
          .forEach((chunk) {
            bytes.add(chunk);
            onProgress?.call(bytes.length, total);
          })
          .timeout(downloadTimeout);
      return bytes.takeBytes();
    });
  }

  /// Deletes the file on the laptop and its Firestore doc.
  Future<void> delete(String meetingId, String recordingId) async {
    final uri = _uri(['recordings', meetingId, recordingId]);
    final headers = await _headers();
    await _guard(() async {
      final res = await _client.delete(uri, headers: headers).timeout(timeout);
      if (res.statusCode != 200) throw _errorFor(res.statusCode, res.body);
    });
  }

  Future<Map<String, Object?>> _post(
    List<String> segments,
    Map<String, Object?> body,
  ) async {
    final uri = _uri(segments);
    final headers = await _headers(json: true);
    return _guard(() async {
      final res = await _client
          .post(uri, headers: headers, body: jsonEncode(body))
          .timeout(timeout);
      if (res.statusCode != 200) throw _errorFor(res.statusCode, res.body);
      final decoded = jsonDecode(res.body);
      return decoded is Map ? decoded.cast<String, Object?>() : const {};
    });
  }

  /// Network errors / timeouts become [RecorderErrorKind.unreachable].
  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on RecorderException {
      rethrow;
    } on TimeoutException {
      throw const RecorderException(
        RecorderErrorKind.unreachable,
        code: 'timeout',
      );
    } on http.ClientException {
      throw const RecorderException(RecorderErrorKind.unreachable);
    } on FormatException {
      throw const RecorderException(
        RecorderErrorKind.failed,
        code: 'bad-reply',
      );
    } catch (e) {
      // dart:io SocketException / HandshakeException (not imported: web).
      final type = e.runtimeType.toString();
      if (type.contains('Socket') || type.contains('Handshake')) {
        throw const RecorderException(RecorderErrorKind.unreachable);
      }
      rethrow;
    }
  }

  static RecorderException _errorFor(int status, String body) {
    String? code;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is String) {
        code = decoded['error'] as String;
      }
    } catch (_) {}
    final kind = switch (status) {
      401 || 403 => RecorderErrorKind.notAllowed,
      429 => RecorderErrorKind.tooMany,
      409 => RecorderErrorKind.stillRecording,
      404 || 410 => RecorderErrorKind.notFound,
      _ => RecorderErrorKind.failed,
    };
    return RecorderException(kind, code: code ?? 'http-$status');
  }
}
