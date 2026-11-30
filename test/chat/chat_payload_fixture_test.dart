import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/chat/data/chat_payloads.dart';

/// The exact writes the app builds (`sendWrites` / `markReadUpdate`, the
/// same functions `ChatRepository` uses), saved for the rules tests in
/// `firestore-tests/test/chat_app_payloads.test.js`, which replay them in
/// a transaction against the emulator. `FieldValue.serverTimestamp()` and
/// `FieldValue.increment(1)` are written as the sentinels below.
///
/// The fixture is checked in; this test fails when the payload code and
/// the fixture drift apart. Regenerate with
/// `flutter test test/chat/chat_payload_fixture_test.dart
///  --dart-define=UPDATE_CHAT_FIXTURES=true`, then rerun `npm test`.
const serverTimestamp = '__serverTimestamp__';
const increment1 = '__increment1__';
const _fixture = 'firestore-tests/fixtures/chat_app_payloads.json';
const _update = bool.fromEnvironment('UPDATE_CHAT_FIXTURES');

Map<String, Object?> _writes({
  required String me,
  required String other,
  required String messageId,
  required String text,
  required bool exists,
}) {
  final w = sendWrites(
    me: me,
    other: other,
    messageId: messageId,
    text: text,
    conversationExists: exists,
    now: serverTimestamp,
    increment: increment1,
  );
  return {
    'me': me,
    'conversationId': me.compareTo(other) <= 0
        ? 'dm_${me}_$other'
        : 'dm_${other}_$me',
    'messageId': messageId,
    'createsConversation': w.createsConversation,
    'message': w.message,
    'conversation': w.conversation,
  };
}

String _build() {
  final payloads = {
    'selfFirst': _writes(
      me: 'c',
      other: 'c',
      messageId: 'app1',
      text: 'Note to self',
      exists: false,
    ),
    'selfFollowUp': _writes(
      me: 'a',
      other: 'a',
      messageId: 'app2',
      text: 'Another note',
      exists: true,
    ),
    'selfLong': _writes(
      me: 'c',
      other: 'c',
      messageId: 'app3',
      text: 'x' * 2000,
      exists: false,
    ),
    'dmFirst': _writes(
      me: 'a',
      other: 'c',
      messageId: 'app4',
      text: 'Hello C',
      exists: false,
    ),
    'dmFollowUp': _writes(
      me: 'b',
      other: 'a',
      messageId: 'app5',
      text: 'Hey A',
      exists: true,
    ),
    'markRead': {
      'me': 'b',
      'conversationId': 'dm_a_b',
      'update': markReadUpdate(me: 'b', now: serverTimestamp),
    },
    // Groups: `lead` (Admin) creates "Design Team" with m1, m2; m1 sends
    // into the seeded g1 (messageCount 1); m2 marks g1 read.
    'groupCreate': {
      'me': 'lead',
      'conversationId': 'grpApp',
      'group': newGroup(
        me: 'lead',
        others: ['m1', 'm2'],
        name: '  Design Team ',
        now: serverTimestamp,
      ),
    },
    'groupSend': () {
      final w = groupSendWrites(
        me: 'm1',
        messageId: 'app6',
        text: 'Hi all',
        currentCount: 1,
        now: serverTimestamp,
      );
      return {
        'me': 'm1',
        'conversationId': 'g1',
        'messageId': 'app6',
        'message': w.message,
        'group': w.group,
      };
    }(),
    'groupMarkRead': {
      'me': 'm2',
      'conversationId': 'g1',
      'update': groupMarkReadUpdate(me: 'm2', messageCount: 1),
    },
  };
  return '${const JsonEncoder.withIndent('  ').convert(payloads)}\n';
}

void main() {
  test('rules-test fixture matches what the app builds', () {
    final json = _build();
    final file = File(_fixture);
    if (_update || !file.existsSync()) {
      file
        ..createSync(recursive: true)
        ..writeAsStringSync(json);
    }
    expect(
      file.readAsStringSync(),
      json,
      reason:
          '$_fixture is out of date: regenerate it with '
          '--dart-define=UPDATE_CHAT_FIXTURES=true and rerun npm test.',
    );
  });

  test('the self first message is exactly what validNewSelfDm allows', () {
    final self = (jsonDecode(_build()) as Map)['selfFirst'] as Map;
    final conv = self['conversation'] as Map;
    expect(conv.keys.toSet(), {
      'type',
      'memberIds',
      'createdAt',
      'lastMessage',
      'lastMessageAt',
      'lastSenderId',
      'lastMessageId',
      'readAt',
      'unreadCounts',
    });
    expect(conv['type'], 'dm');
    expect(conv['memberIds'], ['c']);
    expect(conv['createdAt'], serverTimestamp);
    expect(conv['lastMessageAt'], serverTimestamp);
    expect(conv['readAt'], {'c': serverTimestamp});
    expect(conv['unreadCounts'], {'c': 0});
    expect(conv['lastMessage'], 'Note to self');
    expect(conv['lastSenderId'], 'c');
    expect(conv['lastMessageId'], self['messageId']);
    expect(self['conversationId'], 'dm_c_c');
    expect(self['message'], {
      'senderId': 'c',
      'text': 'Note to self',
      'createdAt': serverTimestamp,
    });
  });
}
