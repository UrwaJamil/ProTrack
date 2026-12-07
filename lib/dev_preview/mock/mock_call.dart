import '../../features/meetings/data/livekit_config.dart';
import '../../features/meetings/data/meeting_room_controller.dart';
import '../../features/meetings/data/meeting_token_provider.dart';
import 'mock_people.dart';

/// The dev preview's video call: three people already in the room
/// (Ayesha speaking, Sara muted, Bilal with the camera on), no network.
abstract final class MockCall {
  static const others = [
    CallParticipant(
      identity: MockPeople.ayesha,
      name: 'Ayesha Noor',
      micOn: true,
      speaking: true,
    ),
    CallParticipant(identity: MockPeople.sara, name: 'Sara Malik'),
    CallParticipant(
      identity: MockPeople.bilal,
      name: 'Bilal Siddiqui',
      micOn: true,
      cameraOn: true,
      video: 'fake-video',
    ),
  ];

  /// Placeholder settings so Join / Start are enabled in the preview
  /// (never real values: the preview never connects).
  static const config = LiveKitConfig(
    url: 'wss://preview.invalid',
    apiKey: 'preview-key',
    apiSecret: 'preview-secret',
    // The in-memory recorder (PreviewRecorderServer) answers here.
    recorderUrl: 'http://recorder.preview.invalid:8082',
  );

  /// The preview's (fake) Firebase ID token for [uid].
  static String idTokenFor(String uid) => 'preview-id-$uid';

  /// The uid behind a preview ID token (null = not one of ours).
  static String? uidOfToken(String token) =>
      token.startsWith('preview-id-') ? token.substring(11) : null;
}

/// Hands out a fixed token; the fake room ignores it.
class PreviewTokenProvider implements MeetingTokenProvider {
  const PreviewTokenProvider();

  @override
  Future<String> tokenFor({
    required String roomName,
    required String identity,
    required String displayName,
  }) async => 'preview-token-$roomName';
}
