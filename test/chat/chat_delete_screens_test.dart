import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/chat/presentation/chat_routes.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:team_project_manager/features/leader/screens/chat_screen.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_chat.dart';
import '../support/people.dart';

final _now = DateTime(2026, 11, 9, 10);

typedef _App = ({PreviewChatRepository chat, GoRouter router});

Future<_App> _pump(
  WidgetTester tester, {
  required List<Conversation> conversations,
  Map<String, List<ChatMessage>> messages = const {},
  ThemeData? theme,
  Size size = const Size(390, 884),
  double textScale = 1,
  String uid = 'admin',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var clock = DateTime(2026, 11, 9, 10, 5);
  final chat = fakeChat(
    uid: uid,
    conversations: conversations,
    messages: messages,
    now: () => clock = clock.add(const Duration(seconds: 1)),
  );
  final location = uid == 'admin' ? '/leader/chat' : '/member/chat';
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: '/leader/chat', builder: (_, _) => const ChatScreen()),
      GoRoute(path: '/member/chat', builder: (_, _) => const ChatScreen()),
      ...chatRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(chat),
        userDirectoryRepositoryProvider.overrideWithValue(
          PreviewUserDirectory(directoryPeople()),
        ),
        userRepositoryProvider.overrideWithValue(testUsers()),
        currentUidProvider.overrideWithValue(uid),
        todayProvider.overrideWithValue(_now),
        canCreateGroupsProvider.overrideWithValue(uid == 'admin'),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (chat: chat, router: router);
}

Finder _tile(String cid) => find.byKey(ValueKey(cid));
final _bar = find.byKey(const ValueKey('chat-selection-bar'));
final _trash = find.byKey(const ValueKey('chat-selection-delete'));
final _dialog = find.byKey(const ValueKey('delete-chats-dialog'));
final _confirm = find.byKey(const ValueKey('delete-chats-confirm'));
Finder _checkOn(String cid) => find.descendant(
  of: _tile(cid),
  matching: find.byKey(const ValueKey('chat-selected-check')),
);

Future<void> _longPress(WidgetTester tester, String cid) async {
  await tester.longPress(_tile(cid));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  final dm = testConversation(
    'admin',
    'member1',
    [testMessage('d1', 'member1', 'Ping', DateTime(2026, 11, 9, 9, 50))],
    unread: {'admin': 1},
  );
  final readDm = testConversation('admin', 'member2', [
    testMessage('d2', 'admin', 'Thanks', DateTime(2026, 11, 8, 16)),
  ]);
  final designMessages = [
    testMessage('g1', 'member1', 'Hello team', DateTime(2026, 11, 9, 9)),
  ];
  final design = testGroup(
    'grpDesign',
    'Design Team',
    ['admin', 'member1', 'member2'],
    designMessages,
    readCount: {'admin': 0, 'member1': 1, 'member2': 1},
  );
  final self = Conversation(
    id: dmConversationId('admin', 'admin'),
    memberIds: const ['admin'],
    createdAt: DateTime(2026, 11, 7),
    lastMessage: 'Note to self',
    lastMessageAt: DateTime(2026, 11, 7),
    lastSenderId: 'admin',
    lastMessageId: 's0',
    unreadCounts: const {'admin': 0},
  );
  final all = [dm, design, readDm, self];
  final messages = {
    dm.id: [testMessage('d1', 'member1', 'Ping', DateTime(2026, 11, 9, 9, 50))],
    design.id: designMessages,
  };

  group('selection mode', () {
    testWidgets('long-press selects: "1 selected", x, trash, check badge, '
        'no "+"', (tester) async {
      await _pump(tester, conversations: all);
      expect(_bar, findsNothing);
      expect(find.byTooltip('New chat'), findsOneWidget);
      await _longPress(tester, dm.id);
      expect(_bar, findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byTooltip('Cancel selection'), findsOneWidget);
      expect(find.byTooltip('Delete chat'), findsOneWidget);
      expect(find.text('Chat'), findsNothing);
      expect(find.byTooltip('New chat'), findsNothing);
      expect(_checkOn(dm.id), findsOneWidget);
      expect(_checkOn(readDm.id), findsNothing);
      // Screen readers hear the selected state.
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.text('Mo Member')),
        isSemantics(isSelected: true, hasSelectedState: true),
      );
      semantics.dispose();
      // The trash is red (destructive).
      final icon = tester.widget<Icon>(
        find.descendant(of: _trash, matching: find.byType(Icon)),
      );
      expect(icon.color, AppTheme.lightTheme.colorScheme.error);
    });

    testWidgets('taps toggle rows; the last untick (or x) leaves', (
      tester,
    ) async {
      await _pump(tester, conversations: all);
      await _longPress(tester, dm.id);
      await _tap(tester, _tile(readDm.id));
      await _tap(tester, _tile(design.id));
      expect(find.text('3 selected'), findsOneWidget);
      expect(find.byTooltip('Delete chats'), findsOneWidget);
      await _tap(tester, _tile(readDm.id));
      expect(find.text('2 selected'), findsOneWidget);
      // Selected rows get a soft highlight; unselected ones none.
      Material? wash(String cid) => tester
          .widgetList<Material>(
            find.descendant(of: _tile(cid), matching: find.byType(Material)),
          )
          .firstOrNull;
      expect(
        wash(dm.id)!.color,
        AppTheme.lightTheme.colorScheme.secondary.withValues(alpha: 0.14),
      );
      expect(wash(readDm.id), isNull);
      await _tap(tester, find.byTooltip('Cancel selection'));
      expect(_bar, findsNothing);
      expect(find.byTooltip('New chat'), findsOneWidget);
      await _longPress(tester, dm.id);
      await _tap(tester, _tile(dm.id));
      expect(_bar, findsNothing);
    });

    testWidgets('a tap while selecting never opens the chat', (tester) async {
      final app = await _pump(tester, conversations: all);
      await _longPress(tester, dm.id);
      await _tap(tester, _tile(readDm.id));
      expect(
        app.router.routerDelegate.currentConfiguration.uri.path,
        '/leader/chat',
      );
    });

    testWidgets('back leaves the selection first', (tester) async {
      await _pump(tester, conversations: all);
      await _longPress(tester, dm.id);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_bar, findsNothing);
      expect(find.byType(ChatScreen), findsOneWidget);
    });

    testWidgets('works with the chips: keeps the selection across filters', (
      tester,
    ) async {
      final app = await _pump(tester, conversations: all);
      await _longPress(tester, readDm.id);
      await _tap(tester, find.byKey(const ValueKey('chat-filter-unread')));
      // readDm is filtered out but stays selected; select the unread DM.
      expect(find.text('1 selected'), findsOneWidget);
      await _tap(tester, _tile(dm.id));
      expect(find.text('2 selected'), findsOneWidget);
      await _tap(tester, _trash);
      expect(find.text('Delete 2 chats?'), findsOneWidget);
      await _tap(tester, _confirm);
      expect(
        app.chat.calls,
        unorderedEquals(['clear:${readDm.id}', 'clear:${dm.id}']),
      );
      expect(find.text('No unread chats'), findsNothing);
      // Unread count drops to the group only.
      expect(find.text('Unread (1)'), findsOneWidget);
    });
  });

  group('delete from the list', () {
    testWidgets('trash → Cancel keeps everything', (tester) async {
      final app = await _pump(tester, conversations: all);
      await _longPress(tester, dm.id);
      await _tap(tester, _trash);
      expect(_dialog, findsOneWidget);
      expect(find.text('Delete 1 chat?'), findsOneWidget);
      expect(
        find.text(
          'Messages are removed from your list only. The other person '
          'keeps their copy.',
        ),
        findsOneWidget,
      );
      // A red Delete.
      final delete = tester.widget<FilledButton>(_confirm);
      expect(
        delete.style!.backgroundColor!.resolve({}),
        AppTheme.lightTheme.colorScheme.error,
      );
      await _tap(tester, find.text('Cancel'));
      expect(_dialog, findsNothing);
      expect(find.byType(ConversationTile), findsNWidgets(4));
      expect(app.chat.calls, isEmpty);
      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('trash → Delete: gone for me, "N chats deleted", counts '
        'follow; the other side keeps theirs', (tester) async {
      final app = await _pump(tester, conversations: all);
      expect(find.text('Unread (2)'), findsOneWidget);
      expect(find.text('Groups (1)'), findsOneWidget);
      await _longPress(tester, dm.id);
      await _tap(tester, _tile(design.id));
      await _tap(tester, _trash);
      expect(find.text('Delete 2 chats?'), findsOneWidget);
      await _tap(tester, _confirm);
      expect(_bar, findsNothing);
      expect(find.byTooltip('New chat'), findsOneWidget);
      expect(_tile(dm.id), findsNothing);
      expect(_tile(design.id), findsNothing);
      expect(find.byType(ConversationTile), findsNWidgets(2));
      expect(find.text('2 chats deleted'), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);
      expect(find.text('Groups'), findsOneWidget);
      // Only my keys changed; nothing deleted.
      final d = app.chat.conversation(dm.id)!;
      expect(d.clearedAt.keys, ['admin']);
      expect(d.unreadCounts, {'admin': 0, 'member1': 0});
      expect(d.lastMessage, 'Ping');
      final g = app.chat.conversation(design.id)!;
      expect(g.readCount, {'admin': 1, 'member1': 1, 'member2': 1});
    });

    testWidgets('Undo brings them back', (tester) async {
      final app = await _pump(tester, conversations: all);
      await _longPress(tester, readDm.id);
      await _tap(tester, _trash);
      await _tap(tester, _confirm);
      expect(find.text('Chat deleted'), findsOneWidget);
      expect(_tile(readDm.id), findsNothing);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(_tile(readDm.id), findsOneWidget);
      expect(app.chat.calls, ['clear:${readDm.id}', 'restore:${readDm.id}']);
      expect(app.chat.conversation(readDm.id)!.clearedAt, isEmpty);
    });

    testWidgets('a group alone: "the other members", Groups count drops', (
      tester,
    ) async {
      await _pump(tester, conversations: all);
      await _longPress(tester, design.id);
      await _tap(tester, _trash);
      expect(
        find.text(
          'Messages are removed from your list only. The other members '
          'keep their copy.',
        ),
        findsOneWidget,
      );
      await _tap(tester, _confirm);
      expect(_tile(design.id), findsNothing);
      expect(find.text('Groups'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('chat-filter-groups')));
      expect(find.text('No groups yet'), findsOneWidget);
    });

    testWidgets('my self chat alone: no "other person" note', (tester) async {
      await _pump(tester, conversations: all);
      await _longPress(tester, self.id);
      await _tap(tester, _trash);
      expect(
        find.text('Messages are removed from your list only.'),
        findsOneWidget,
      );
      await _tap(tester, _confirm);
      expect(_tile(self.id), findsNothing);
    });

    testWidgets('a failed write keeps the chats and says so', (tester) async {
      final app = await _pump(tester, conversations: all);
      app.chat.clearError = StateError('offline');
      await _longPress(tester, dm.id);
      await _tap(tester, _trash);
      await _tap(tester, _confirm);
      expect(find.text("Couldn't delete. Try again."), findsOneWidget);
      expect(_tile(dm.id), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
    });

    testWidgets('a deleted chat comes back with a newer message', (
      tester,
    ) async {
      final app = await _pump(tester, conversations: all);
      await _longPress(tester, readDm.id);
      await _tap(tester, _trash);
      await _tap(tester, _confirm);
      expect(_tile(readDm.id), findsNothing);
      await app.chat.send(me: 'admin', other: 'member2', text: 'Back again');
      await tester.pumpAndSettle();
      expect(_tile(readDm.id), findsOneWidget);
      expect(find.text('You: Back again'), findsOneWidget);
    });
  });

  group('conversation 3-dot "Delete chat"', () {
    testWidgets('1:1: confirm, back to the list, chat gone', (tester) async {
      final app = await _pump(tester, conversations: all, messages: messages);
      await _tap(tester, _tile(dm.id));
      expect(find.text('Ping'), findsOneWidget);
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Delete chat'));
      expect(find.text('Delete 1 chat?'), findsOneWidget);
      await _tap(tester, _confirm);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(_tile(dm.id), findsNothing);
      expect(find.text('Chat deleted'), findsOneWidget);
      expect(app.chat.calls.where((c) => c.startsWith('clear')), [
        'clear:${dm.id}',
      ]);
    });

    testWidgets('Cancel stays in the conversation', (tester) async {
      await _pump(tester, conversations: all, messages: messages);
      await _tap(tester, _tile(dm.id));
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Delete chat'));
      await _tap(tester, find.text('Cancel'));
      expect(find.text('Ping'), findsOneWidget);
      expect(find.byType(ChatScreen), findsNothing);
    });

    testWidgets('group: the same menu', (tester) async {
      final app = await _pump(tester, conversations: all, messages: messages);
      await _tap(tester, _tile(design.id));
      await _tap(tester, find.byTooltip('More options'));
      await _tap(tester, find.text('Delete chat'));
      await _tap(tester, _confirm);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(_tile(design.id), findsNothing);
      expect(app.chat.conversation(design.id)!.clearedAt.keys, ['admin']);
    });

    testWidgets('reopened from New chat: "Say hello", older history hidden; '
        'sending shows only the new message', (tester) async {
      final app = await _pump(tester, conversations: all, messages: messages);
      await app.chat.clearChats([dm.id], 'admin');
      await tester.pumpAndSettle();
      app.router.push('/leader/chat/member1');
      await tester.pumpAndSettle();
      expect(find.text('Say hello to Mo Member'), findsOneWidget);
      expect(find.text('Ping'), findsNothing);
      // Nothing to delete yet: no menu.
      expect(find.byTooltip('More options'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        'Fresh start',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Fresh start'), findsOneWidget);
      expect(find.text('Ping'), findsNothing);
      expect(find.byTooltip('More options'), findsOneWidget);
    });
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: no overflow at 320 px x1.3 '
        '(selection bar, rows, dialog)', (tester) async {
      await _pump(
        tester,
        conversations: all,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        size: const Size(320, 700),
        textScale: 1.3,
      );
      await _longPress(tester, dm.id);
      for (final c in [design, readDm, self]) {
        await _tap(tester, _tile(c.id));
      }
      expect(find.text('4 selected'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, _trash);
      expect(_dialog, findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tap(tester, _confirm);
      expect(find.text('No chats yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Member: the same selection and delete', (tester) async {
    final memberDm = testConversation(
      'admin',
      'member1',
      [testMessage('d1', 'admin', 'Hi Mo', DateTime(2026, 11, 9, 9))],
      unread: {'member1': 1},
    );
    final app = await _pump(tester, uid: 'member1', conversations: [memberDm]);
    await _longPress(tester, memberDm.id);
    expect(find.text('1 selected'), findsOneWidget);
    await _tap(tester, _trash);
    await _tap(tester, _confirm);
    expect(_tile(memberDm.id), findsNothing);
    expect(app.chat.conversation(memberDm.id)!.unreadCounts['admin'], 0);
    expect(app.chat.conversation(memberDm.id)!.clearedAt.keys, ['member1']);
  });
}
