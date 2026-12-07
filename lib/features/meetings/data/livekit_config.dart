/// In-app video meetings (LiveKit), configured with compile-time defines
/// that are never committed:
///
/// ```sh
/// flutter run --dart-define-from-file=livekit.local.json
/// ```
///
/// `livekit.local.json` (git-ignored; see `livekit.local.example.json` and
/// docs/MEETING_SETUP.md) holds `LIVEKIT_URL`, `LIVEKIT_API_KEY`,
/// `LIVEKIT_API_SECRET` and, optionally, `LIVEKIT_TOKEN_URL`. With a token
/// URL the app asks that server for tokens (`HttpTokenProvider`); without
/// one it mints them itself from the key and secret
/// (`DevLocalTokenProvider`, development only). The optional
/// `RECORDER_URL` points at the meeting recorder running on the host's
/// laptop (`server/recorder/`, e.g. `http://192.168.0.23:8082`); without
/// it the Record button explains that recording isn't set up.
class LiveKitConfig {
  const LiveKitConfig({
    this.url = '',
    this.apiKey = '',
    this.apiSecret = '',
    this.tokenUrl = '',
    this.recorderUrl = '',
  });

  /// The values compiled into this build (empty when not supplied).
  const LiveKitConfig.fromEnvironment()
    : url = const String.fromEnvironment('LIVEKIT_URL'),
      apiKey = const String.fromEnvironment('LIVEKIT_API_KEY'),
      apiSecret = const String.fromEnvironment('LIVEKIT_API_SECRET'),
      tokenUrl = const String.fromEnvironment('LIVEKIT_TOKEN_URL'),
      recorderUrl = const String.fromEnvironment('RECORDER_URL');

  /// The LiveKit server, e.g. `wss://<project>.livekit.cloud`.
  final String url;
  final String apiKey;
  final String apiSecret;

  /// Optional token server (`server/livekit-token/`); empty = mint tokens
  /// in the app.
  final String tokenUrl;

  /// Optional meeting recorder (`server/recorder/`); empty = recording
  /// is not set up.
  final String recorderUrl;

  bool get usesTokenServer => tokenUrl.trim().isNotEmpty;

  /// The recorder's base URI, or null when [recorderUrl] is empty or not
  /// an http(s) URL.
  Uri? get recorderUri {
    final raw = recorderUrl.trim();
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw,
    );
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return null;
    }
    if (uri.host.isEmpty) return null;
    return uri;
  }

  bool get isRecorderConfigured => recorderUri != null;

  /// Enough to join a call: a server URL plus either a token server or a
  /// key and secret to mint tokens with.
  bool get isConfigured =>
      url.trim().isNotEmpty &&
      (usesTokenServer ||
          (apiKey.trim().isNotEmpty && apiSecret.trim().isNotEmpty));

  /// Never prints the key or secret (only whether they're set).
  @override
  String toString() =>
      'LiveKitConfig(url: ${url.isEmpty ? '(missing)' : 'set'}, '
      'key: ${apiKey.isEmpty ? '(missing)' : 'set'}, '
      'secret: ${apiSecret.isEmpty ? '(missing)' : 'set'}, '
      'tokenUrl: ${usesTokenServer ? 'set' : '(none)'}, '
      'recorder: ${isRecorderConfigured ? 'set' : '(none)'})';
}

/// What the Join / Start buttons say when [LiveKitConfig.isConfigured] is
/// false.
const meetingsNotConfiguredMessage = 'Video meetings are not configured';
