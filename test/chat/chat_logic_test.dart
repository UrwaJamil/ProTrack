import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart'
    show PreviewPermissionDenied;
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_chat.dart';

final _deny = throwsA(isA<PreviewPermissionDenied>());

/// A chat repository whose conversation list is [stream] (for the dot).
class _StreamChat implements ChatRepository {
  _StreamChat(this.stream);

  final Stream<List<Conversation>> stream;

  @override
  Stream<List<Conversation>> watchMyConversations(String uid) => stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final t0 = DateTime(2026, 11, 9, 9);
  final ab = testConversation(
    'admin',
    'member1',
    [testMessage('m0', 'admin', 'Hi', t0)],
    unread: {'member1': 1},
  );

  group('repository (preview fake, refuses what the rules refuse)', () {
    test(
      'first message creates the conversation: counts me 0 / other 1',
      () async {
        final chat = fakeChat(uid: 'admin');
        await chat.send(me: 'admin', other: 'member2', text: 'Hello');
        final c = await chat
            .watchConversation(dmConversationId('admin', 'member2'))
            .first;
        expect(c!.memberIds, ['admin', 'member2']);
        expect(c.lastMessage, 'Hello');
        expect(c.lastSenderId, 'admin');
        expect(c.unreadFor('member2'), 1);
        expect(c.unreadFor('admin'), 0);
        final messages = await chat.watchMessages(c.id, limit: 30).first;
        expect(messages.single.id, c.lastMessageId);
      },
    );

    test("a later message adds 1 to the other's count, resets mine", () async {
      final chat = fakeChat(
        uid: 'member1',
        conversations: [
          ab.copyWith(unreadCounts: {'admin': 2, 'member1': 1}),
        ],
        messages: {
          ab.id: [testMessage('m0', 'admin', 'Hi', t0)],
        },
      );
      await chat.send(me: 'member1', other: 'admin', text: 'Hey');
      final c = await chat.watchConversation(ab.id).first;
      expect(c!.unreadFor('admin'), 3);
      expect(c.unreadFor('member1'), 0);
      expect(c.lastMessage, 'Hey');
    });

    test('mark read: my own count to 0 and my readAt only', () async {
      final chat = fakeChat(uid: 'member1', conversations: [ab]);
      await chat.markRead(ab.id, 'member1');
      final c = await chat.watchConversation(ab.id).first;
      expect(c!.unreadFor('member1'), 0);
      expect(c.readAt.keys, contains('member1'));
      expect(c.readAt.keys, isNot(contains('admin')));
      // Someone else's readAt is refused.
      await expectLater(chat.markRead(ab.id, 'admin'), _deny);
    });

    test('refused: impersonation, unknown user, bad text', () async {
      final chat = fakeChat(uid: 'admin');
      await expectLater(
        chat.send(me: 'member1', other: 'admin', text: 'x'),
        _deny,
      );
      await expectLater(
        chat.send(me: 'member1', other: 'member1', text: 'x'),
        _deny,
      );
      await expectLater(
        chat.send(me: 'admin', other: 'ghost', text: 'x'),
        _deny,
      );
      await expectLater(
        chat.send(me: 'admin', other: 'member1', text: ''),
        _deny,
      );
      await expectLater(
        chat.send(me: 'admin', other: 'member1', text: 'x' * 2001),
        _deny,
      );
      expect(chat.calls, isEmpty);
    });

    test('self chat: memberIds [me], counts stay {me: 0}', () async {
      var minute = 0;
      final chat = fakeChat(
        uid: 'admin',
        now: () => DateTime(2026, 11, 9, 10, minute++),
      );
      await chat.send(me: 'admin', other: 'admin', text: 'Note 1');
      await chat.send(me: 'admin', other: 'admin', text: 'Note 2');
      final c = chat.conversation('dm_admin_admin')!;
      expect(c.memberIds, ['admin']);
      expect(c.isSelf, isTrue);
      expect(c.unreadCounts, {'admin': 0});
      expect(c.lastMessage, 'Note 2');
      final notes = await chat.watchMessages(c.id, limit: 30).first;
      expect(notes.map((m) => m.text), ['Note 2', 'Note 1']);
    });

    test("someone else can't read or write my self chat", () async {
      final mine = fakeChat(uid: 'admin');
      await mine.send(me: 'admin', other: 'admin', text: 'Note');
      final theirs = PreviewChatRepository(
        currentUid: () => 'member1',
        userExists: knownUids.contains,
        conversations: [mine.conversation('dm_admin_admin')!],
      );
      await expectLater(
        theirs.watchConversation('dm_admin_admin').first,
        _deny,
      );
      await expectLater(
        theirs.watchMessages('dm_admin_admin', limit: 30).first,
        _deny,
      );
      await expectLater(theirs.markRead('dm_admin_admin', 'member1'), _deny);
      await expectLater(
        theirs.send(me: 'admin', other: 'admin', text: 'x'),
        _deny,
      );
    });

    test('a non-member cannot read the chat or its messages', () async {
      final chat = fakeChat(uid: 'member2', conversations: [ab]);
      await expectLater(chat.watchConversation(ab.id).first, _deny);
      await expectLater(chat.watchMessages(ab.id, limit: 30).first, _deny);
      await expectLater(chat.markRead(ab.id, 'member2'), _deny);
      // My own (missing) DM with someone is readable: null.
      expect(
        await chat
            .watchConversation(dmConversationId('member2', 'admin'))
            .first,
        isNull,
      );
      // Someone else's list is refused.
      await expectLater(chat.watchMyConversations('admin').first, _deny);
    });

    test('messages are newest first, limited', () async {
      final messages = [
        for (var i = 0; i < 35; i++)
          testMessage(
            'm$i',
            'admin',
            'Message $i',
            t0.add(Duration(minutes: i)),
          ),
      ];
      final chat = fakeChat(
        conversations: [testConversation('admin', 'member1', messages)],
        messages: {ab.id: messages},
      );
      final page = await chat.watchMessages(ab.id, limit: 30).first;
      expect(page, hasLength(30));
      expect(page.first.text, 'Message 34');
      expect(page.last.text, 'Message 5');
    });
  });

  group('hasUnreadChatsProvider (the Chat tab dot)', () {
    ProviderContainer container({
      String? uid = 'admin',
      required ChatRepository chat,
    }) {
      final c = ProviderContainer(
        overrides: [
          currentUidProvider.overrideWithValue(uid),
          chatRepositoryProvider.overrideWithValue(chat),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    test('signed out: no dot (and no query)', () async {
      final c = container(
        uid: null,
        chat: _StreamChat(Stream.error(StateError('must not query'))),
      );
      c.listen(hasUnreadChatsProvider, (_, _) {});
      await settle();
      expect(c.read(hasUnreadChatsProvider), isFalse);
    });

    test('loading: no dot', () async {
      final never = StreamController<List<Conversation>>();
      addTearDown(never.close);
      final c = container(chat: _StreamChat(never.stream));
      c.listen(hasUnreadChatsProvider, (_, _) {});
      await settle();
      expect(c.read(hasUnreadChatsProvider), isFalse);
    });

    test('error: no dot, never throws', () async {
      final c = container(chat: _StreamChat(Stream.error(StateError('x'))));
      c.listen(hasUnreadChatsProvider, (_, _) {});
      await settle();
      expect(c.read(hasUnreadChatsProvider), isFalse);
    });

    test('a dot only while one of my chats has unread for me', () async {
      final c = container(chat: fakeChat(conversations: [ab]));
      c.listen(hasUnreadChatsProvider, (_, _) {});
      await settle();
      // ab has 1 unread for member1, none for me (admin).
      expect(c.read(hasUnreadChatsProvider), isFalse);

      final c2 = container(
        chat: fakeChat(
          conversations: [
            ab.copyWith(unreadCounts: {'admin': 2, 'member1': 0}),
          ],
        ),
      );
      c2.listen(hasUnreadChatsProvider, (_, _) {});
      await settle();
      expect(c2.read(hasUnreadChatsProvider), isTrue);
    });
  });

  group('firstEventWithin', () {
    test('passes events through; errors only when the first is late', () async {
      final controller = StreamController<int>();
      addTearDown(controller.close);
      final events = <Object>[];
      final sub = firstEventWithin(
        controller.stream,
        const Duration(milliseconds: 50),
      ).listen(events.add, onError: events.add);
      addTearDown(sub.cancel);
      controller.add(1);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      controller.add(2);
      await Future<void>.delayed(Duration.zero);
      // A later silence is fine: no timeout after the first event.
      expect(events, [1, 2]);
    });

    test('a silent stream errors with a TimeoutException', () async {
      final never = StreamController<int>();
      addTearDown(never.close);
      await expectLater(
        firstEventWithin(never.stream, const Duration(milliseconds: 20)).first,
        throwsA(isA<TimeoutException>()),
      );
    });
  });

  test('text limits match the rules', () {
    expect(maxMessageLength, 2000);
    expect(maxPreviewLength, 200);
  });
}
