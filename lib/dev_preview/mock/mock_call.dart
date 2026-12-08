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
  );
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
