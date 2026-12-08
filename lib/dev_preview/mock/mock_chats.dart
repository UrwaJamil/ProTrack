import '../../features/chat/data/chat_message.dart';
import '../../features/chat/data/conversation.dart';
import 'mock_people.dart';

/// Chats around the preview's `mockToday` (Mon, 9 Nov 2026, 10:00):
/// - Tariq ↔ Hamza: yesterday and today, 2 unread for Tariq.
/// - Tariq ↔ Ayesha: read by both, last message from Tariq.
/// - Ayesha ↔ Sara: 1 unread for Ayesha.
/// - Tariq's "Message yourself" chat with 2 notes.
/// - Group "Design Team" (Tariq created it; Ayesha, Sara, Bilal): 4
///   messages, 1 unread for Tariq, all read by Ayesha.
/// - Group "QA Sync" (Tariq, Bilal, Zain): no messages yet.
/// - Tariq ↔ Zain: deleted by Tariq ("Delete chat", for him only) after
///   its last message, so it's hidden from his list; Zain keeps it.
abstract final class MockChats {
  static const designTeam = 'grpDesignTeam';
  static const qaSync = 'grpQaSync';
  static final tariqSelf = dmConversationId(MockPeople.tariq, MockPeople.tariq);
  static final tariqHamza = dmConversationId(
    MockPeople.tariq,
    MockPeople.hamza,
  );
  static final tariqAyesha = dmConversationId(
    MockPeople.tariq,
    MockPeople.ayesha,
  );
  static final tariqZain = dmConversationId(MockPeople.tariq, MockPeople.zain);
  static final ayeshaSara = dmConversationId(
    MockPeople.ayesha,
    MockPeople.sara,
  );

  static final messages = <String, List<ChatMessage>>{
    tariqHamza: [
      _m(
        'th1',
        MockPeople.tariq,
        'Can you review the Phoenix rollout plan?',
        8,
        16,
        40,
      ),
      _m('th2', MockPeople.hamza, 'Sure, I will look at it tonight.', 8, 17, 5),
      _m(
        'th3',
        MockPeople.hamza,
        'Left a few comments on the rollout doc.',
        9,
        9,
        12,
      ),
      _m(
        'th4',
        MockPeople.hamza,
        'Can we move the kickoff to Thursday?',
        9,
        9,
        48,
      ),
    ],
    tariqAyesha: [
      _m(
        'ta1',
        MockPeople.ayesha,
        'The login screen is ready for review.',
        6,
        14,
        20,
      ),
      _m('ta2', MockPeople.tariq, 'Great work, merging it today.', 6, 15, 2),
    ],
    ayeshaSara: [
      _m(
        'as1',
        MockPeople.sara,
        'Do you have the Firebase rules doc?',
        9,
        9,
        30,
      ),
    ],
    tariqZain: [
      _m('tz1', MockPeople.zain, 'Old build notes, ignore.', 5, 11, 0),
      _m('tz2', MockPeople.tariq, 'Noted, thanks.', 5, 11, 10),
    ],
    tariqSelf: [
      _m(
        'ts1',
        MockPeople.tariq,
        'Ask Hamza about the Phoenix budget',
        8,
        18,
        10,
      ),
      _m('ts2', MockPeople.tariq, 'https://meet.protrack.io/standup', 9, 8, 45),
    ],
    designTeam: [
      _m('dt1', MockPeople.tariq, 'Welcome to the Design Team chat!', 8, 10, 0),
      _m(
        'dt2',
        MockPeople.ayesha,
        'Thanks! Sharing the new login mockups here.',
        8,
        10,
        20,
      ),
      _m(
        'dt3',
        MockPeople.sara,
        'Looks great, the dark mode colors work well.',
        8,
        11,
        5,
      ),
      _m(
        'dt4',
        MockPeople.bilal,
        'Can we review the onboarding flow at 11?',
        9,
        9,
        55,
      ),
    ],
  };

  static final conversations = [
    _conversation(
      tariqHamza,
      MockPeople.tariq,
      MockPeople.hamza,
      unread: {MockPeople.tariq: 2, MockPeople.hamza: 0},
      readAt: {
        MockPeople.tariq: DateTime(2026, 11, 8, 18),
        MockPeople.hamza: DateTime(2026, 11, 9, 9, 48),
      },
    ),
    _conversation(
      tariqAyesha,
      MockPeople.tariq,
      MockPeople.ayesha,
      unread: {MockPeople.tariq: 0, MockPeople.ayesha: 0},
      readAt: {
        MockPeople.tariq: DateTime(2026, 11, 6, 15, 2),
        MockPeople.ayesha: DateTime(2026, 11, 6, 16),
      },
    ),
    _conversation(
      ayeshaSara,
      MockPeople.ayesha,
      MockPeople.sara,
      unread: {MockPeople.ayesha: 1, MockPeople.sara: 0},
      readAt: {MockPeople.sara: DateTime(2026, 11, 9, 9, 30)},
    ),
    _conversation(
      tariqZain,
      MockPeople.tariq,
      MockPeople.zain,
      unread: {MockPeople.tariq: 0, MockPeople.zain: 0},
      readAt: {MockPeople.zain: DateTime(2026, 11, 5, 11, 10)},
      clearedAt: {MockPeople.tariq: DateTime(2026, 11, 6, 9)},
    ),
    _conversation(
      tariqSelf,
      MockPeople.tariq,
      MockPeople.tariq,
      unread: {MockPeople.tariq: 0},
      readAt: {MockPeople.tariq: DateTime(2026, 11, 9, 8, 45)},
    ),
    _group(
      designTeam,
      'Design Team',
      [MockPeople.tariq, MockPeople.ayesha, MockPeople.sara, MockPeople.bilal],
      // 4 messages: Tariq read 3 (1 unread), Ayesha all, Sara 3, Bilal his.
      readCount: {
        MockPeople.tariq: 3,
        MockPeople.ayesha: 4,
        MockPeople.sara: 3,
        MockPeople.bilal: 4,
      },
    ),
    Conversation(
      id: qaSync,
      type: 'group',
      name: 'QA Sync',
      memberIds: const [MockPeople.tariq, MockPeople.bilal, MockPeople.zain],
      createdBy: MockPeople.tariq,
      createdAt: DateTime(2026, 11, 7, 12),
      lastMessage: '',
      lastMessageAt: DateTime(2026, 11, 7, 12),
      lastSenderId: MockPeople.tariq,
      lastMessageId: '',
      readCount: const {
        MockPeople.tariq: 0,
        MockPeople.bilal: 0,
        MockPeople.zain: 0,
      },
    ),
  ];

  static Conversation _group(
    String cid,
    String name,
    List<String> memberIds, {
    required Map<String, int> readCount,
  }) {
    final all = messages[cid]!;
    final last = all.last;
    return Conversation(
      id: cid,
      type: 'group',
      name: name,
      memberIds: memberIds,
      createdBy: memberIds.first,
      createdAt: all.first.createdAt,
      lastMessage: messagePreview(last.text),
      lastMessageAt: last.createdAt,
      lastSenderId: last.senderId,
      lastMessageId: last.id,
      messageCount: all.length,
      readCount: readCount,
    );
  }

  static ChatMessage _m(
    String id,
    String sender,
    String text,
    int day,
    int hour,
    int minute,
  ) => ChatMessage(
    id: id,
    senderId: sender,
    text: text,
    createdAt: DateTime(2026, 11, day, hour, minute),
  );

  static Conversation _conversation(
    String cid,
    String a,
    String b, {
    required Map<String, int> unread,
    required Map<String, DateTime> readAt,
    Map<String, DateTime?> clearedAt = const {},
  }) {
    final last = messages[cid]!.last;
    return Conversation(
      id: cid,
      memberIds: dmMemberIds(a, b),
      createdAt: messages[cid]!.first.createdAt,
      lastMessage: messagePreview(last.text),
      lastMessageAt: last.createdAt,
      lastSenderId: last.senderId,
      lastMessageId: last.id,
      readAt: readAt,
      unreadCounts: unread,
      clearedAt: clearedAt,
    );
  }
}
