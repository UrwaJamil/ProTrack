import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart'
    show PreviewPermissionDenied;
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/application/group_draft_controller.dart';
import 'package:team_project_manager/features/chat/data/chat_payloads.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/presentation/chats_list_body.dart';

import '../support/fake_chat.dart';

final _deny = throwsA(isA<PreviewPermissionDenied>());

void main() {
  final t = DateTime(2026, 11, 9, 9);

  group('group payloads (what the rules check)', () {
    test('new group: me first, others de-duplicated, name trimmed, empty', () {
      expect(
        newGroup(
          me: 'lead',
          others: ['m1', 'lead', 'm2', 'm1'],
          name: '  Design Team ',
          now: 'NOW',
        ),
        {
          'type': 'group',
          'name': 'Design Team',
          'memberIds': ['lead', 'm1', 'm2'],
          'createdBy': 'lead',
          'createdAt': 'NOW',
          'lastMessage': '',
          'lastMessageAt': 'NOW',
          'lastSenderId': 'lead',
          'lastMessageId': '',
          'messageCount': 0,
          'readCount': {'lead': 0, 'm1': 0, 'm2': 0},
        },
      );
    });

    test(
      'group message: count + 1 and my own readCount = it, nothing else',
      () {
        final w = groupSendWrites(
          me: 'm1',
          messageId: 'x1',
          text: 'y' * 250,
          currentCount: 4,
          now: 'NOW',
        );
        expect(w.message, {
          'senderId': 'm1',
          'text': 'y' * 250,
          'createdAt': 'NOW',
        });
        expect(w.group, {
          'lastMessage': 'y' * 200,
          'lastMessageAt': 'NOW',
          'lastSenderId': 'm1',
          'lastMessageId': 'x1',
          'messageCount': 5,
          'readCount.m1': 5,
        });
      },
    );

    test('mark read: only my own readCount', () {
      expect(groupMarkReadUpdate(me: 'm2', messageCount: 7), {
        'readCount.m2': 7,
      });
    });
  });

  group('Conversation (group)', () {
    final map = {
      'type': 'group',
      'name': 'Design Team',
      'memberIds': ['lead', 'm1', 'm2'],
      'createdBy': 'lead',
      'createdAt': Timestamp.fromDate(t),
      'lastMessage': 'Hi',
      'lastMessageAt': Timestamp.fromDate(t),
      'lastSenderId': 'm1',
      'lastMessageId': 'g1',
      'messageCount': 5,
      'readCount': {'lead': 5, 'm1': 5, 'm2': 2},
    };

    test('fromMap / toMap round trip', () {
      final g = Conversation.fromMap('grp1', map);
      expect(g.isGroup, isTrue);
      expect(g.isSelf, isFalse);
      expect(g.name, 'Design Team');
      expect(g.toMap(), map);
    });

    test('unread = messageCount - my readCount, never below 0', () {
      final g = Conversation.fromMap('grp1', map);
      expect(g.unreadFor('m2'), 3);
      expect(g.unreadFor('lead'), 0);
      expect(g.unreadFor('stranger'), 5);
      expect(g.copyWith(readCount: {'m2': 9}).unreadFor('m2'), 0);
    });

    test('an empty group has no messages ("Group created")', () {
      final g = testGroup('grp2', 'QA', ['lead', 'm1'], const []);
      expect(g.hasNoMessages, isTrue);
      expect(chatPreview(g, me: 'lead', names: const {}), 'Group created');
    });

    test('group names: trimmed 1–50', () {
      expect(validateGroupName(''), isNotNull);
      expect(validateGroupName('x' * 50), isNull);
      expect(validateGroupName('x' * 51), isNotNull);
    });
  });

  group('list: filters and previews', () {
    final names = {
      'member1': AppUser(
        uid: 'member1',
        name: 'Mo Member',
        email: 'member1@example.com',
        defaultRole: UserRole.member,
        skillTags: const [],
        createdAt: DateTime(2026),
      ),
    };
    final unreadDm = testConversation(
      'admin',
      'member1',
      [testMessage('a', 'member1', 'Ping', t)],
      unread: {'admin': 1},
    );
    final readDm = testConversation('admin', 'member2', [
      testMessage('b', 'admin', 'Thanks', t),
    ]);
    final unreadGroup = testGroup(
      'g1',
      'Design',
      ['admin', 'member1'],
      [testMessage('c', 'member1', 'Hello team', t)],
      readCount: {'admin': 0, 'member1': 1},
    );
    final emptyGroup = testGroup('g2', 'QA', ['admin', 'member2'], const []);
    final all = [unreadDm, readDm, unreadGroup, emptyGroup];

    test('All / Unread / Groups', () {
      expect(filterConversations(all, ChatFilter.all, me: 'admin'), all);
      expect(filterConversations(all, ChatFilter.unread, me: 'admin'), [
        unreadDm,
        unreadGroup,
      ]);
      expect(filterConversations(all, ChatFilter.groups, me: 'admin'), [
        unreadGroup,
        emptyGroup,
      ]);
    });

    test('previews: "You:", group "Sender:", plain DM text', () {
      expect(chatPreview(readDm, me: 'admin', names: names), 'You: Thanks');
      expect(chatPreview(unreadDm, me: 'admin', names: names), 'Ping');
      expect(
        chatPreview(unreadGroup, me: 'admin', names: names),
        'Mo: Hello team',
      );
      expect(
        chatPreview(unreadGroup, me: 'member1', names: names),
        'You: Hello team',
      );
    });
  });

  group('Create group draft', () {
    AppUser person(int i) => AppUser(
      uid: 'p$i',
      name: 'Person $i',
      email: 'p$i@example.com',
      defaultRole: UserRole.member,
      skillTags: const [],
      createdAt: DateTime(2026),
    );

    test('needs one person and a valid name; at most 29 others', () {
      var d = const GroupDraft();
      expect(d.canContinue, isFalse);
      d = d.copyWith(selected: [person(0)]);
      expect(d.canContinue, isTrue);
      expect(d.canCreate, isFalse);
      expect(d.copyWith(name: '   ').canCreate, isFalse);
      expect(d.copyWith(name: ' Team ').canCreate, isTrue);
      final full = d.copyWith(
        selected: [for (var i = 0; i < 29; i++) person(i)],
      );
      expect(full.isFull, isTrue);
      expect(GroupDraft.maxOthers, 29);
    });
  });

  group('preview fake refuses what the rules refuse', () {
    test('an Admin creates an empty group; a Member cannot', () async {
      final chat = fakeChat(uid: 'admin');
      final id = await chat.createGroup(
        me: 'admin',
        name: 'Design',
        others: ['member1', 'member2'],
      );
      final g = chat.conversation(id)!;
      expect(g.isGroup, isTrue);
      expect(g.memberIds, ['admin', 'member1', 'member2']);
      expect(g.readCount, {'admin': 0, 'member1': 0, 'member2': 0});
      expect(g.hasNoMessages, isTrue);

      final asMember = fakeChat(uid: 'member1');
      await expectLater(
        asMember.createGroup(me: 'member1', name: 'Mine', others: ['member2']),
        _deny,
      );
    });

    test('sizes, duplicates, names and impersonation are refused', () async {
      final chat = fakeChat(uid: 'admin');
      await expectLater(
        chat.createGroup(me: 'admin', name: 'X', others: []),
        _deny,
      );
      await expectLater(
        chat.createGroup(
          me: 'admin',
          name: 'X',
          others: [for (var i = 0; i < 30; i++) 'u$i'],
        ),
        _deny,
      );
      await expectLater(
        chat.createGroup(me: 'admin', name: 'X', others: ['admin', 'member1']),
        _deny,
      );
      await expectLater(
        chat.createGroup(me: 'admin', name: ' X', others: ['member1']),
        _deny,
      );
      await expectLater(
        chat.createGroup(me: 'admin', name: 'x' * 51, others: ['member1']),
        _deny,
      );
      await expectLater(
        chat.createGroup(me: 'admin2', name: 'X', others: ['member1']),
        _deny,
      );
    });

    test(
      'members send (count + 1) and mark read; non-members cannot',
      () async {
        final g = testGroup(
          'g1',
          'Design',
          ['admin', 'member1'],
          [testMessage('c', 'admin', 'Hi', t)],
          readCount: {'admin': 1, 'member1': 0},
        );
        final asMember = fakeChat(uid: 'member1', conversations: [g]);
        expect(asMember.conversation('g1')!.unreadFor('member1'), 1);
        await asMember.sendToGroup(cid: 'g1', me: 'member1', text: 'Hello');
        final after = asMember.conversation('g1')!;
        expect(after.messageCount, 2);
        expect(after.readCount, {'admin': 1, 'member1': 2});
        expect(after.unreadFor('admin'), 1);
        expect(after.unreadFor('member1'), 0);
        await expectLater(
          asMember.sendToGroup(cid: 'g1', me: 'admin', text: 'x'),
          _deny,
        );

        final outsider = fakeChat(uid: 'member2', conversations: [g]);
        await expectLater(outsider.watchConversation('g1').first, _deny);
        await expectLater(outsider.watchMessages('g1', limit: 30).first, _deny);
        await expectLater(
          outsider.sendToGroup(cid: 'g1', me: 'member2', text: 'x'),
          _deny,
        );
        await expectLater(outsider.markGroupRead('g1', 'member2'), _deny);

        final asAdmin = fakeChat(uid: 'admin', conversations: [after]);
        await asAdmin.markGroupRead('g1', 'admin');
        expect(asAdmin.conversation('g1')!.unreadFor('admin'), 0);
      },
    );
  });
}
