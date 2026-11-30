import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/chat_payloads.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';

import '../support/fake_chat.dart';

void main() {
  group('deterministic DM id', () {
    test('"dm_" + both uids sorted, the same from either side', () {
      expect(dmConversationId('bob', 'alice'), 'dm_alice_bob');
      expect(dmConversationId('alice', 'bob'), 'dm_alice_bob');
      expect(dmMemberIds('zed', 'amy'), ['amy', 'zed']);
    });

    test('"Message yourself": dm_<me>_<me>, a single member', () {
      expect(dmConversationId('a', 'a'), 'dm_a_a');
      expect(dmMemberIds('a', 'a'), ['a']);
      final self = Conversation(
        id: 'dm_a_a',
        memberIds: const ['a'],
        lastMessage: 'Note',
        lastSenderId: 'a',
        lastMessageId: 'm1',
      );
      expect(self.isSelf, isTrue);
      expect(self.otherMember('a'), 'a');
      expect(
        Conversation(
          id: 'dm_a_b',
          memberIds: const ['a', 'b'],
          lastMessage: '',
          lastSenderId: 'a',
          lastMessageId: 'm1',
        ).isSelf,
        isFalse,
      );
    });
  });

  group('Conversation', () {
    final at = DateTime(2026, 11, 9, 9, 30);
    final map = {
      'type': 'dm',
      'memberIds': ['a', 'b'],
      'createdAt': Timestamp.fromDate(at),
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.fromDate(at),
      'lastSenderId': 'a',
      'lastMessageId': 'm1',
      'readAt': {'a': Timestamp.fromDate(at)},
      'unreadCounts': {'a': 0, 'b': 3},
    };

    test('fromMap / toMap round trip', () {
      final c = Conversation.fromMap('dm_a_b', map);
      expect(c.memberIds, ['a', 'b']);
      expect(c.lastMessageAt, at);
      expect(c.readAt, {'a': at});
      expect(c.toMap(), map);
    });

    test('unread count per member (missing = 0) and the other member', () {
      final c = Conversation.fromMap('dm_a_b', map);
      expect(c.unreadFor('b'), 3);
      expect(c.unreadFor('a'), 0);
      expect(c.unreadFor('zz'), 0);
      expect(c.otherMember('a'), 'b');
      expect(c.otherMember('b'), 'a');
    });

    test('pending server timestamps read as null', () {
      final c = Conversation.fromMap('dm_a_b', {
        ...map,
        'lastMessageAt': null,
        'readAt': {'a': null},
      });
      expect(c.lastMessageAt, isNull);
      expect(c.readAt, isEmpty);
    });
  });

  group('ChatMessage', () {
    test('fromMap / toMap round trip; pending time is null', () {
      final at = DateTime(2026, 11, 9, 9);
      final m = ChatMessage.fromMap('m1', {
        'senderId': 'a',
        'text': 'Hi',
        'createdAt': Timestamp.fromDate(at),
      });
      expect(m.toMap(), {
        'senderId': 'a',
        'text': 'Hi',
        'createdAt': Timestamp.fromDate(at),
      });
      expect(
        ChatMessage.fromMap('m2', {'senderId': 'a', 'text': 'x'}).createdAt,
        isNull,
      );
    });

    test('text: trimmed, 1–2000 characters', () {
      expect(normalizeMessageText('  hi \n'), 'hi');
      expect(validateMessageText(normalizeMessageText('   ')), isNotNull);
      expect(validateMessageText('x' * 2000), isNull);
      expect(validateMessageText('x' * 2001), isNotNull);
    });

    test('preview: short text as is, long text cut at 200 code points', () {
      expect(messagePreview('Hello'), 'Hello');
      expect(messagePreview('x' * 200), 'x' * 200);
      expect(messagePreview('x' * 201), 'x' * 200);
      // An emoji (2 UTF-16 units) is never cut in half.
      final emoji = '😀' * 201;
      expect(messagePreview(emoji).runes.length, 200);
      expect(messagePreview(emoji), '😀' * 200);
    });
  });

  group('send / read writes (what the rules check)', () {
    const now = 'NOW';
    const inc = 'INC';

    test('first message: the full conversation, counts me 0 / other 1', () {
      final w = sendWrites(
        me: 'b',
        other: 'a',
        messageId: 'm1',
        text: 'Hello',
        conversationExists: false,
        now: now,
        increment: inc,
      );
      expect(w.createsConversation, isTrue);
      expect(w.message, {'senderId': 'b', 'text': 'Hello', 'createdAt': now});
      expect(w.conversation, {
        'type': 'dm',
        'memberIds': ['a', 'b'],
        'createdAt': now,
        'lastMessage': 'Hello',
        'lastMessageAt': now,
        'lastSenderId': 'b',
        'lastMessageId': 'm1',
        'readAt': {'b': now},
        'unreadCounts': {'b': 0, 'a': 1},
      });
    });

    test('later message: last*, my readAt / count, the other +1', () {
      final w = sendWrites(
        me: 'a',
        other: 'b',
        messageId: 'm2',
        text: 'x' * 300,
        conversationExists: true,
        now: now,
        increment: inc,
      );
      expect(w.createsConversation, isFalse);
      expect(w.conversation, {
        'lastMessage': 'x' * 200,
        'lastMessageAt': now,
        'lastSenderId': 'a',
        'lastMessageId': 'm2',
        'readAt.a': now,
        'unreadCounts.a': 0,
        'unreadCounts.b': inc,
      });
    });

    test('self chat, first note: memberIds [me], counts {me: 0} only', () {
      final w = sendWrites(
        me: 'a',
        other: 'a',
        messageId: 'm1',
        text: 'Note',
        conversationExists: false,
        now: now,
        increment: inc,
      );
      expect(w.createsConversation, isTrue);
      expect(w.conversation, {
        'type': 'dm',
        'memberIds': ['a'],
        'createdAt': now,
        'lastMessage': 'Note',
        'lastMessageAt': now,
        'lastSenderId': 'a',
        'lastMessageId': 'm1',
        'readAt': {'a': now},
        'unreadCounts': {'a': 0},
      });
    });

    test('self chat, later note: no increment, no other key', () {
      final w = sendWrites(
        me: 'a',
        other: 'a',
        messageId: 'm2',
        text: 'Note 2',
        conversationExists: true,
        now: now,
        increment: inc,
      );
      expect(w.conversation, {
        'lastMessage': 'Note 2',
        'lastMessageAt': now,
        'lastSenderId': 'a',
        'lastMessageId': 'm2',
        'readAt.a': now,
        'unreadCounts.a': 0,
      });
      expect(w.conversation.values, isNot(contains(inc)));
    });

    test('mark read touches only my own keys', () {
      expect(markReadUpdate(me: 'a', now: now), {
        'readAt.a': now,
        'unreadCounts.a': 0,
      });
    });
  });

  group('directory search helpers', () {
    test('title-cases each word for the name prefix', () {
      expect(titleCaseQuery('mo mem'), 'Mo Mem');
      expect(titleCaseQuery('  ada  '), 'Ada');
      expect(titleCaseQuery(''), '');
    });

    test('merged results: one per uid, sorted by name', () {
      final people = directoryPeople();
      final merged = mergePeople([...people.reversed, ...people]);
      expect(merged.map((u) => u.name), [
        'Abe Admin',
        'Ada Admin',
        'Mia Member',
        'Mo Member',
      ]);
    });
  });
}
