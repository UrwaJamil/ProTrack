import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart'
    show PreviewPermissionDenied;
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_payloads.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/search/application/search_candidates.dart';

import '../support/fake_chat.dart';
import '../support/people.dart';

final _deny = throwsA(isA<PreviewPermissionDenied>());

void main() {
  final t0 = DateTime(2026, 11, 9, 9);
  final t1 = DateTime(2026, 11, 9, 9, 30);
  final t2 = DateTime(2026, 11, 9, 10);

  Conversation dm({
    Map<String, DateTime?> clearedAt = const {},
    DateTime? last,
  }) => testConversation(
    'admin',
    'member1',
    [testMessage('m0', 'member1', 'Hi', last ?? t1)],
    unread: {'admin': 2},
  ).copyWith(clearedAt: clearedAt);

  group('payloads (what the rules check)', () {
    test('DM / self: my clearedAt and my unread count only', () {
      expect(clearChatUpdate(me: 'a', now: 'NOW'), {
        'clearedAt.a': 'NOW',
        'unreadCounts.a': 0,
      });
    });

    test('group: my clearedAt and my readCount = messageCount', () {
      expect(groupClearChatUpdate(me: 'a', now: 'NOW', messageCount: 7), {
        'clearedAt.a': 'NOW',
        'readCount.a': 7,
      });
    });

    test('undo removes only my clearedAt key', () {
      expect(restoreChatUpdate(me: 'a', delete: 'DEL'), {'clearedAt.a': 'DEL'});
    });

    test('clearUpdateFor picks the shape by type', () {
      expect(
        clearUpdateFor({'type': 'group', 'messageCount': 3}, me: 'a', now: 1),
        {'clearedAt.a': 1, 'readCount.a': 3},
      );
      expect(clearUpdateFor({'type': 'group'}, me: 'a', now: 1), {
        'clearedAt.a': 1,
        'readCount.a': 0,
      });
      expect(
        clearUpdateFor(
          {
            'type': 'dm',
            'memberIds': ['a'],
          },
          me: 'a',
          now: 1,
        ),
        {'clearedAt.a': 1, 'unreadCounts.a': 0},
      );
    });

    test('chunks stay within the 20 access-call budget', () {
      expect(clearChunkSize, lessThanOrEqualTo(20));
    });
  });

  group('visibility (lastMessageAt vs clearedAt[me])', () {
    test('never cleared: visible', () {
      expect(dm().isHiddenFor('admin'), isFalse);
      expect(dm().isClearedBy('admin'), isFalse);
    });

    test('cleared after (or at) the last message: hidden for me only', () {
      expect(dm(clearedAt: {'admin': t2}).isHiddenFor('admin'), isTrue);
      expect(dm(clearedAt: {'admin': t1}).isHiddenFor('admin'), isTrue);
      expect(dm(clearedAt: {'admin': t2}).isHiddenFor('member1'), isFalse);
    });

    test('a newer message makes it reappear', () {
      final c = dm(clearedAt: {'admin': t0});
      expect(c.isHiddenFor('admin'), isFalse);
      expect(c.isClearedBy('admin'), isTrue);
    });

    test('a pending clear (server time not back) hides it at once', () {
      final c = dm(clearedAt: {'admin': null});
      expect(c.isClearPendingFor('admin'), isTrue);
      expect(c.isHiddenFor('admin'), isTrue);
      // ...unless my own message is still pending too (I just wrote).
      final sending = Conversation(
        id: c.id,
        memberIds: c.memberIds,
        lastMessage: 'x',
        lastSenderId: 'admin',
        lastMessageId: 'm9',
        clearedAt: const {'admin': null},
      );
      expect(sending.isHiddenFor('admin'), isFalse);
    });

    test('an empty group I cleared stays hidden until its first message', () {
      final g = testGroup(
        'g',
        'QA',
        ['admin', 'member1'],
        const [],
        createdAt: t0,
      ).copyWith(clearedAt: {'admin': t1});
      expect(g.isHiddenFor('admin'), isTrue);
    });

    test('visibleConversations keeps order, drops hidden ones', () {
      final a = dm(clearedAt: {'admin': t2});
      final b = testConversation('admin', 'member2', [
        testMessage('x', 'member2', 'Yo', t0),
      ]);
      expect(visibleConversations([a, b], me: 'admin').map((c) => c.id), [
        b.id,
      ]);
      expect(visibleConversations([a, b], me: 'member1').length, 2);
    });

    test('fromMap / toMap round-trip clearedAt (pending = null)', () {
      final c = Conversation.fromMap('dm_a_b', {
        'type': 'dm',
        'memberIds': ['a', 'b'],
        'clearedAt': {'a': Timestamp.fromDate(t1), 'b': null},
      });
      expect(c.clearedAt, {'a': t1, 'b': null});
      expect(c.toMap()['clearedAt'], {'a': Timestamp.fromDate(t1)});
      expect(Conversation.fromMap('x', const {}).clearedAt, isEmpty);
      expect(dm().toMap().containsKey('clearedAt'), isFalse);
    });
  });

  group('repository (preview fake mirrors the rules)', () {
    final group = testGroup(
      'grp1',
      'Design',
      ['admin', 'member1'],
      [
        testMessage('g0', 'member1', 'One', t0),
        testMessage('g1', 'member1', 'Two', t1),
      ],
      readCount: {'admin': 0, 'member1': 2},
    );
    final self = Conversation(
      id: dmConversationId('admin', 'admin'),
      memberIds: const ['admin'],
      lastMessage: 'Note',
      lastSenderId: 'admin',
      lastMessageId: 's0',
      lastMessageAt: t0,
      unreadCounts: const {'admin': 0},
    );

    test('DM, self chat and group in one call; others untouched', () async {
      final chat = fakeChat(conversations: [dm(), self, group], now: () => t2);
      await chat.clearChats([dm().id, self.id, group.id], 'admin');
      final d = chat.conversation(dm().id)!;
      expect(d.clearedAt, {'admin': t2});
      expect(d.unreadFor('admin'), 0);
      expect(d.unreadCounts['member1'], 0);
      expect(d.lastMessageId, 'm0');
      expect(chat.conversation(self.id)!.clearedAt, {'admin': t2});
      final g = chat.conversation(group.id)!;
      expect(g.clearedAt, {'admin': t2});
      expect(g.readCount, {'admin': 2, 'member1': 2});
      expect(g.unreadFor('admin'), 0);
      expect(chat.calls, [
        'clear:${dm().id}',
        'clear:${self.id}',
        'clear:grp1',
      ]);
    });

    test('refused: someone else, a non-member; nothing written', () async {
      final chat = fakeChat(uid: 'member2', conversations: [dm()]);
      expect(chat.clearChats([dm().id], 'admin'), _deny);
      expect(chat.clearChats([dm().id], 'member2'), _deny);
      expect(chat.restoreChats([dm().id], 'member2'), _deny);
      expect(chat.conversation(dm().id)!.clearedAt, isEmpty);
    });

    test('undo removes only my key', () async {
      final chat = fakeChat(
        conversations: [
          dm(clearedAt: {'admin': t2, 'member1': t1}),
        ],
      );
      await chat.restoreChats([dm().id], 'admin');
      expect(chat.conversation(dm().id)!.clearedAt, {'member1': t1});
    });

    test('history cut-off: only messages after clearedAt', () async {
      final chat = fakeChat(
        conversations: [group],
        messages: {
          group.id: [
            testMessage('g0', 'member1', 'One', t0),
            testMessage('g1', 'member1', 'Two', t1),
          ],
        },
      );
      final all = await chat.watchMessages(group.id, limit: 30).first;
      expect(all.length, 2);
      final after = await chat
          .watchMessages(group.id, limit: 30, after: t0)
          .first;
      expect(after.map((m) => m.id), ['g1']);
    });

    test('a new message after clearing: back in my list, newer only', () async {
      var now = t2;
      final chat = fakeChat(
        conversations: [dm()],
        messages: {
          dm().id: [testMessage('m0', 'member1', 'Hi', t1)],
        },
        now: () => now,
      );
      await chat.clearChats([dm().id], 'admin');
      final hidden = await chat.watchMyConversations('admin').first;
      expect(visibleConversations(hidden, me: 'admin'), isEmpty);
      now = t2.add(const Duration(minutes: 5));
      await chat.send(me: 'admin', other: 'member1', text: 'Back');
      final back = await chat.watchMyConversations('admin').first;
      expect(
        visibleConversations(back, me: 'admin').single.lastMessage,
        'Back',
      );
      final c = chat.conversation(dm().id)!;
      final shown = await chat
          .watchMessages(c.id, limit: 30, after: c.clearedAt['admin'])
          .first;
      expect(shown.map((m) => m.text), ['Back']);
    });
  });

  group('providers ignore deleted chats', () {
    ProviderContainer containerFor(List<Conversation> conversations) {
      final container = ProviderContainer(
        overrides: [
          chatRepositoryProvider.overrideWithValue(
            fakeChat(conversations: conversations),
          ),
          currentUidProvider.overrideWithValue('admin'),
          userRepositoryProvider.overrideWithValue(testUsers()),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    test('list, unread dot, Unread / Groups counts', () async {
      final unreadGroup = testGroup(
        'grp1',
        'Design',
        ['admin', 'member1'],
        [testMessage('g0', 'member1', 'One', t0)],
        readCount: {'admin': 0, 'member1': 1},
      );
      final container = containerFor([
        dm(clearedAt: {'admin': t2}),
        unreadGroup.copyWith(clearedAt: {'admin': t1}),
      ]);
      final sub = container.listen(myConversationsProvider, (_, _) {});
      addTearDown(sub.close);
      final list = await container.read(myConversationsProvider.future);
      expect(list, isEmpty);
      expect(container.read(hasUnreadChatsProvider), isFalse);
      for (final f in ChatFilter.values) {
        expect(filterConversations(list, f, me: 'admin'), isEmpty);
      }
    });

    test('a chat with a newer message still counts', () async {
      final container = containerFor([
        dm(clearedAt: {'admin': t0}),
      ]);
      final sub = container.listen(myConversationsProvider, (_, _) {});
      addTearDown(sub.close);
      final list = await container.read(myConversationsProvider.future);
      expect(list.single.unreadFor('admin'), 2);
      expect(container.read(hasUnreadChatsProvider), isTrue);
    });

    test('Search builds chat candidates only from visible chats', () {
      final people = {for (final u in directoryPeople()) u.uid: u};
      final visible = visibleConversations([
        dm(clearedAt: {'admin': t2}),
      ], me: 'admin');
      expect(chatCandidates(visible, me: 'admin', people: people), isEmpty);
      expect(
        chatCandidates([dm()], me: 'admin', people: people).single.id,
        dm().id,
      );
    });
  });
}
