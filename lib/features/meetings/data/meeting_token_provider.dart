import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Gets a LiveKit access token for one person in one room (the room name
/// is the meeting id, `meetingRoomName`).
abstract interface class MeetingTokenProvider {
  Future<String> tokenFor({
    required String roomName,
    required String identity,
    required String displayName,
  });
}

/// Thrown when a token can't be had (server refused, network, bad reply).
class MeetingTokenException implements Exception {
  const MeetingTokenException(this.message);

  final String message;

  @override
  String toString() => 'MeetingTokenException: $message';
}

/// How long an in-app token is valid.
const meetingTokenTtl = Duration(hours: 2);

/// Mints the token in the app from the API key and secret (HS256 JWT, the
/// format LiveKit expects): identity = uid, name = display name, a
/// `video` grant to join, publish, subscribe and send data in [roomName]
/// only, valid for [meetingTokenTtl].
///
/// **Development only**: the API secret is compiled into the app, so
/// anyone with the app could mint tokens for any room. Use the token
/// server (`HttpTokenProvider`) for anything real.
class DevLocalTokenProvider implements MeetingTokenProvider {
  DevLocalTokenProvider({
    required this.apiKey,
    required this.apiSecret,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final String apiKey;
  final String apiSecret;
  final DateTime Function() _clock;

  static bool _warned = false;

  /// For tests: lets the one-time warning print again.
  @visibleForTesting
  static void resetWarning() => _warned = false;

  /// Whether the one-time warning has been printed.
  @visibleForTesting
  static bool get warned => _warned;

  @override
  Future<String> tokenFor({
    required String roomName,
    required String identity,
    required String displayName,
  }) async {
    if (!_warned) {
      _warned = true;
      debugPrint(
        'LiveKit: using DevLocalTokenProvider. API secret is inside the '
        'app: development only. Set LIVEKIT_TOKEN_URL for real use.',
      );
    }
    final now = _clock().toUtc();
    final seconds = now.millisecondsSinceEpoch ~/ 1000;
    final jwt = JWT(
      {
        'name': displayName,
        'video': {
          'roomJoin': true,
          'room': roomName,
          'canPublish': true,
          'canSubscribe': true,
          'canPublishData': true,
        },
        'iat': seconds,
        'nbf': seconds,
        'exp': seconds + meetingTokenTtl.inSeconds,
      },
      issuer: apiKey,
      subject: identity,
      jwtId: identity,
    );
    return jwt.sign(
      SecretKey(apiSecret),
      algorithm: JWTAlgorithm.HS256,
      noIssueAt: true,
    );
  }
}

/// Asks the token server (`server/livekit-token/`) for a token: `POST`
/// [endpoint] with the Firebase ID token as `Authorization: Bearer …` and
/// `{"meetingId": roomName}`; the reply is `{"token": "…"}`. The server
/// checks that the caller is the meeting's organizer or a participant, so
/// [identity] and [displayName] come from the verified ID token there.
class HttpTokenProvider implements MeetingTokenProvider {
  HttpTokenProvider({
    required this.endpoint,
    required this.idToken,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final Uri endpoint;

  /// The signed-in user's Firebase ID token (null when signed out).
  final Future<String?> Function() idToken;
  final http.Client _client;

  @override
  Future<String> tokenFor({
    required String roomName,
    required String identity,
    required String displayName,
  }) async {
    if (!endpoint.isScheme('https') && !endpoint.isScheme('http')) {
      throw const MeetingTokenException(
        'LIVEKIT_TOKEN_URL must be an absolute https:// URL',
      );
    }
    final bearer = await idToken();
    if (bearer == null || bearer.isEmpty) {
      throw const MeetingTokenException('Not signed in');
    }
    final http.Response res;
    try {
      res = await _client.post(
        endpoint,
        headers: {
          'Authorization': 'Bearer $bearer',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'meetingId': roomName, 'name': displayName}),
      );
    } catch (_) {
      throw const MeetingTokenException('Network error');
    }
    switch (res.statusCode) {
      case 401:
        throw const MeetingTokenException('Please sign in again');
      case 403:
        throw const MeetingTokenException('Not invited to this meeting');
      case 404:
        throw const MeetingTokenException('This meeting no longer exists');
      case 410:
        throw const MeetingTokenException('Meeting ended');
    }
    if (res.statusCode != 200) {
      throw MeetingTokenException('Token server replied ${res.statusCode}');
    }
    try {
      final token = (jsonDecode(res.body) as Map<String, dynamic>)['token'];
      if (token is String && token.isNotEmpty) return token;
    } catch (_) {
      // Falls through to the error below.
    }
    throw const MeetingTokenException('Bad reply from the token server');
  }
}
