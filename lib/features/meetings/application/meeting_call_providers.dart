import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/screen_awake.dart';
import '../../auth/data/auth_repository.dart';
import '../data/livekit_config.dart';
import '../data/livekit_room_controller.dart';
import '../data/meeting_room_controller.dart';
import '../data/meeting_token_provider.dart';

/// The LiveKit settings compiled into this build (`--dart-define-from-file=
/// livekit.local.json`). Tests and the dev preview override it.
final liveKitConfigProvider = Provider<LiveKitConfig>(
  (ref) => const LiveKitConfig.fromEnvironment(),
);

/// Whether Join / Start can work at all in this build.
final meetingsConfiguredProvider = Provider<bool>(
  (ref) => ref.watch(liveKitConfigProvider).isConfigured,
);

/// Tokens from the token server when `LIVEKIT_TOKEN_URL` is set, else
/// minted in the app (development only; prints a warning once).
final meetingTokenProvider = Provider<MeetingTokenProvider>((ref) {
  final config = ref.watch(liveKitConfigProvider);
  if (config.usesTokenServer) {
    return HttpTokenProvider(
      // `/api/token` on the web resolves to the page's own origin.
      endpoint: config.tokenEndpoint(Uri.base),
      idToken: () async =>
          ref.read(firebaseAuthProvider).currentUser?.getIdToken(),
    );
  }
  return DevLocalTokenProvider(
    apiKey: config.apiKey,
    apiSecret: config.apiSecret,
  );
});

/// Makes a new room controller for each call (LiveKit in the app, a fake
/// in tests and the dev preview).
final meetingRoomControllerFactoryProvider =
    Provider<MeetingRoomController Function()>(
      (ref) => LiveKitRoomController.new,
    );

/// Keeps the screen on during a call.
final screenAwakeProvider = Provider<ScreenAwake>((ref) => const ScreenAwake());
