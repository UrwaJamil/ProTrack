import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/utils/screen_awake.dart';
import '../../auth/data/auth_repository.dart';
import '../data/livekit_config.dart';
import '../data/livekit_room_controller.dart';
import '../data/meeting_recording_controller.dart';
import '../data/meeting_room_controller.dart';
import '../data/meeting_token_provider.dart';
import '../data/recorder_client.dart';
import 'meetings_providers.dart';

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
      endpoint: Uri.parse(config.tokenUrl.trim()),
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

/// The HTTP client the recorder calls go through (a `MockClient` in
/// tests).
final recorderHttpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

/// The signed-in user's Firebase ID token, for the recorder service.
final recorderIdTokenProvider = Provider<Future<String?> Function()>(
  (ref) =>
      () async => ref.read(firebaseAuthProvider).currentUser?.getIdToken(),
);

/// The meeting recorder on the host's laptop (`RECORDER_URL`); its calls
/// fail with "Recording service is not set up" when the URL is empty.
final recorderClientProvider = Provider<RecorderClient>(
  (ref) => RecorderClient(
    baseUri: ref.watch(liveKitConfigProvider).recorderUri,
    client: ref.watch(recorderHttpClientProvider),
    idToken: ref.watch(recorderIdTokenProvider),
  ),
);

/// Whether this build knows where the recorder runs.
final recorderConfiguredProvider = Provider<bool>(
  (ref) => ref.watch(liveKitConfigProvider).isRecorderConfigured,
);

/// Makes the host's recording controller for each call (the call screen's
/// host-only "Record" button): the recorder service on the host's laptop.
final meetingRecordingControllerFactoryProvider =
    Provider<MeetingRecordingController Function()>((ref) {
      final client = ref.watch(recorderClientProvider);
      final clock = ref.watch(meetingClockProvider);
      return () =>
          RecorderMeetingRecordingController(client: client, now: clock);
    });

/// Keeps the screen on during a call.
final screenAwakeProvider = Provider<ScreenAwake>((ref) => const ScreenAwake());
