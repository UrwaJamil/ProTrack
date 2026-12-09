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
/// (`DevLocalTokenProvider`, development only).
class LiveKitConfig {
  const LiveKitConfig({
    this.url = '',
    this.apiKey = '',
    this.apiSecret = '',
    this.tokenUrl = '',
  });

  /// The values compiled into this build (empty when not supplied).
  const LiveKitConfig.fromEnvironment()
    : url = const String.fromEnvironment('LIVEKIT_URL'),
      apiKey = const String.fromEnvironment('LIVEKIT_API_KEY'),
      apiSecret = const String.fromEnvironment('LIVEKIT_API_SECRET'),
      tokenUrl = const String.fromEnvironment('LIVEKIT_TOKEN_URL');

  /// The LiveKit server, e.g. `wss://<project>.livekit.cloud`.
  final String url;
  final String apiKey;
  final String apiSecret;

  /// Optional token server (`server/livekit-token/`); empty = mint tokens
  /// in the app.
  final String tokenUrl;

  bool get usesTokenServer => tokenUrl.trim().isNotEmpty;

  /// The token server as an absolute URL. A relative [tokenUrl] such as
  /// `/api/token` (the Vercel deployment) is resolved against [base], the
  /// page's own URL on the web (`Uri.base`). Android builds need an
  /// absolute `https://…` URL: there [base] is a `file:` URI, and
  /// `HttpTokenProvider` refuses anything that isn't http(s).
  Uri tokenEndpoint(Uri base) => base.resolve(tokenUrl.trim());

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
      'tokenUrl: ${usesTokenServer ? 'set' : '(none)'})';
}

/// What the Join / Start buttons say when [LiveKitConfig.isConfigured] is
/// false.
const meetingsNotConfiguredMessage = 'Video meetings are not configured';
