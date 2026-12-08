import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/role_pill.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/chat/presentation/chat_routes.dart';
import 'package:team_project_manager/features/chat/presentation/chats_list_body.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/group_avatar.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/messages_list.dart';
import 'package:team_project_manager/features/leader/screens/chat_screen.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_chat.dart';
import '../support/people.dart';

final _now = DateTime(2026, 11, 9, 10);

/// ThemeData.light() / .dark() with the app's color extension (the
/// avatars need `appColors`), so the divider uses the plain Material
/// colorScheme.
ThemeData _plain(Brightness b) {
  final base = b == Brightness.light ? ThemeData.light() : ThemeData.dark();
  final app = b == Brightness.light ? AppTheme.lightTheme : AppTheme.darkTheme;
  return base.copyWith(extensions: app.extensions.values);
}

Future<PreviewChatRepository> _pump(
  WidgetTester tester, {
  String uid = 'admin',
  String location = '/leader/chat',
  List<Conversation> conversations = const [],
  Map<String, List<ChatMessage>> messages = const {},
  bool canCreateGroups = true,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = const Size(390, 884);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final chat = fakeChat(
    uid: uid,
    conversations: conversations,
    messages: messages,
  );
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
        canCreateGroupsProvider.overrideWithValue(canCreateGroups),
      ],
      child: MaterialApp.router(
        theme: theme ?? AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return chat;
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
    testMessage('g2', 'admin', 'Hi Mo', DateTime(2026, 11, 9, 9, 10)),
    testMessage(
      'g3',
      'member2',
      'Mockups are up',
      DateTime(2026, 11, 9, 9, 40),
    ),
  ];
  final design = testGroup(
    'grpDesign',
    'Design Team',
    ['admin', 'member1', 'member2'],
    designMessages,
    readCount: {'admin': 2, 'member1': 3, 'member2': 3},
  );
  final qa = testGroup(
    'grpQa',
    'QA Sync',
    ['admin', 'member2'],
    const [],
    createdAt: DateTime(2026, 11, 7, 12),
  );
  final all = [dm, design, readDm, qa];

  group('WhatsApp-style list', () {
    testWidgets(
      'flat rows: no Card or tint, a hairline divider between chats',
      (tester) async {
        await _pump(tester, conversations: all);
        final list = find.byType(ChatsListBody);
        expect(
          find.descendant(of: list, matching: find.byType(Card)),
          findsNothing,
        );
        expect(find.byType(ConversationTile), findsNWidgets(4));
        // No per-row background: nothing decorated / colored spans a whole
        // row (only the round avatars and the small unread badges are).
        for (final tile in find.byType(ConversationTile).evaluate()) {
          final rowSize = tile.size!;
          final painted = find.descendant(
            of: find.byWidget(tile.widget),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox ||
                  w is ColoredBox ||
                  w is Material ||
                  w is Ink,
            ),
          );
          for (final e in painted.evaluate()) {
            expect(
              e.size!.width,
              lessThan(rowSize.width / 2),
              reason: 'a background spans the row',
            );
          }
        }
        final dividers = tester.widgetList<Divider>(find.byType(Divider));
        expect(dividers, hasLength(3)); // between 4 rows
        final d = dividers.first;
        expect(d.thickness, 0.5);
        expect(d.indent, chatDividerIndent);
      },
    );

    for (final b in Brightness.values) {
      testWidgets('divider color comes from the theme (${b.name})', (
        tester,
      ) async {
        final theme = _plain(b);
        await _pump(tester, conversations: all, theme: theme);
        final color = tester.widget<Divider>(find.byType(Divider).first).color!;
        expect(color, theme.colorScheme.onSurface.withValues(alpha: 0.12));
        // A dark line in the light theme, a light line in the dark theme.
        final opaque = color.withValues(alpha: 1);
        if (b == Brightness.light) {
          expect(opaque.computeLuminance(), lessThan(0.5));
        } else {
          expect(opaque.computeLuminance(), greaterThan(0.5));
        }
      });
    }

    testWidgets('a group row: group avatar, "Sender: text", unread count', (
      tester,
    ) async {
      await _pump(tester, conversations: all);
      expect(find.text('Design Team'), findsOneWidget);
      expect(find.text('Mia: Mockups are up'), findsOneWidget);
      expect(find.text('QA Sync'), findsOneWidget);
      expect(find.text('Group created'), findsOneWidget);
      expect(find.byType(GroupAvatar), findsNWidgets(2));
      // Unread: Mo's DM (1) and Design Team (3 - 2 = 1).
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('You: Thanks'), findsOneWidget);
    });
  });

  group('header and filters', () {
    testWidgets('Admin: "Chat" left, 3-dot right with "Create group"', (
      tester,
    ) async {
      await _pump(tester, conversations: all);
      final title = tester.getTopLeft(find.text('Chat'));
      final menu = tester.getTopLeft(find.byTooltip('More options'));
      expect(menu.dx, greaterThan(title.dx));
      // The chips sit directly below the header.
      final chipsY = tester.getTopLeft(_chip('all')).dy;
      expect(chipsY, greaterThan(title.dy));
      expect(chipsY, lessThan(tester.getTopLeft(find.text('Design Team')).dy));

      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      expect(find.text('Create group'), findsOneWidget);
      await tester.tap(find.text('Create group'));
      await tester.pumpAndSettle();
      expect(find.text('Add members'), findsOneWidget);
    });

    testWidgets('Member: header and chips, but no 3-dot / Create group', (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'member1',
        location: '/member/chat',
        canCreateGroups: false,
        conversations: [
          testGroup('grpDesign', 'Design Team', [
            'admin',
            'member1',
          ], designMessages),
        ],
      );
      expect(find.text('Chat'), findsOneWidget);
      // Labels carry counts now ("Unread (1)"), so find the chips by key.
      expect(_chip('all'), findsOneWidget);
      expect(_chip('unread'), findsOneWidget);
      expect(_chip('groups'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Groups (1)'), findsOneWidget);
      expect(find.byTooltip('More options'), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(find.text('Create group'), findsNothing);
      expect(find.text('Design Team'), findsOneWidget);
    });

    testWidgets('All / Unread / Groups, with empty states', (tester) async {
      await _pump(tester, conversations: all);
      expect(find.byType(ConversationTile), findsNWidgets(4));

      await _tapChip(tester, 'unread');
      await tester.pumpAndSettle();
      expect(find.byType(ConversationTile), findsNWidgets(2));
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Design Team'), findsOneWidget);

      await _tapChip(tester, 'groups');
      await tester.pumpAndSettle();
      expect(find.byType(ConversationTile), findsNWidgets(2));
      expect(find.text('Design Team'), findsOneWidget);
      expect(find.text('QA Sync'), findsOneWidget);

      await _tapChip(tester, 'all');
      await tester.pumpAndSettle();
      expect(find.byType(ConversationTile), findsNWidgets(4));
    });

    testWidgets('"No unread chats" and "No groups yet"', (tester) async {
      await _pump(tester, conversations: [readDm]);
      await _tapChip(tester, 'unread');
      await tester.pumpAndSettle();
      expect(find.text('No unread chats'), findsOneWidget);
      await _tapChip(tester, 'groups');
      await tester.pumpAndSettle();
      expect(find.text('No groups yet'), findsOneWidget);
    });
  });

  group('Create group (Admin)', () {
    testWidgets('pick members → name → Create opens the empty group', (
      tester,
    ) async {
      final chat = await _pump(tester, location: '/leader/chat/new-group');
      expect(find.text('Add members'), findsOneWidget);
      // Me is never in the picker (added automatically).
      expect(find.text('Ada Admin'), findsNothing);
      FilledButton button() =>
          tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button().onPressed, isNull); // nobody picked

      await tester.tap(find.text('Mo Member'));
      await tester.tap(find.text('Mia Member'));
      await tester.pump();
      expect(find.text('2 of 29 selected'), findsOneWidget);
      expect(button().onPressed, isNotNull);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(find.text('New group'), findsOneWidget);
      expect(find.text('Members: you + 2'), findsOneWidget);
      expect(button().onPressed, isNull); // no name yet
      await tester.enterText(find.byKey(const ValueKey('group-name')), '   ');
      await tester.pump();
      expect(button().onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('group-name')),
        '  Design Team ',
      );
      await tester.pump();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(chat.calls.single, startsWith('createGroup:'));
      final id = chat.calls.single.split(':').last;
      final g = chat.conversation(id)!;
      expect(g.name, 'Design Team');
      expect(g.memberIds, ['admin', 'member1', 'member2']);
      expect(find.text('Design Team'), findsOneWidget);
      expect(find.text('3 members'), findsOneWidget);
      expect(find.text('No messages yet'), findsOneWidget);
    });
  });

  group('group conversation', () {
    testWidgets("sender names (colored) on others' bubbles, none on mine", (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/leader/chat/g/grpDesign',
        conversations: [design],
        messages: {design.id: designMessages},
      );
      expect(find.text('Design Team'), findsOneWidget);
      expect(find.text('3 members'), findsOneWidget);
      final senders = tester
          .widgetList<Text>(find.byKey(const ValueKey('bubble-sender')))
          .map((t) => t.data)
          .toList();
      // Oldest at the top: Mo, (me: no name), Mia.
      expect(senders, unorderedEquals(['Mo', 'Mia']));
      expect(senders, hasLength(2));
      final context = tester.element(find.byType(MessagesList));
      final mo = tester.widget<Text>(
        find.descendant(
          of: find
              .ancestor(
                of: find.text('Hello team'),
                matching: find.byType(Column),
              )
              .first,
          matching: find.byKey(const ValueKey('bubble-sender')),
        ),
      );
      expect(mo.data, 'Mo');
      expect(mo.style!.color, senderColor(context, 'member1'));
      // Mine on the right.
      expect(tester.getCenter(find.text('Hi Mo')).dx, greaterThan(390 / 2));
      expect(tester.getCenter(find.text('Hello team')).dx, lessThan(390 / 2));
    });

    testWidgets('opening it marks it read (my readCount = the count)', (
      tester,
    ) async {
      final chat = await _pump(
        tester,
        location: '/leader/chat/g/grpDesign',
        conversations: [design],
        messages: {design.id: designMessages},
      );
      expect(chat.calls, ['readGroup:grpDesign']);
      expect(chat.conversation('grpDesign')!.unreadFor('admin'), 0);
    });

    testWidgets('tapping the AppBar opens the members (read-only, pills)', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/leader/chat/g/grpDesign',
        conversations: [design],
        messages: {design.id: designMessages},
      );
      await tester.tap(find.text('3 members'));
      await tester.pumpAndSettle();
      expect(find.text('Ada Admin (You)'), findsOneWidget);
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsOneWidget);
      expect(find.byType(RolePill), findsNWidgets(3));
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });

    testWidgets('a Member reads and sends in a group', (tester) async {
      final chat = await _pump(
        tester,
        uid: 'member1',
        location: '/member/chat/g/grpDesign',
        canCreateGroups: false,
        conversations: [design],
        messages: {design.id: designMessages},
      );
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        'On it',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(chat.calls, contains('sendGroup:grpDesign'));
      expect(find.text('On it'), findsOneWidget);
      final g = chat.conversation('grpDesign')!;
      expect(g.messageCount, 4);
      expect(g.unreadFor('admin'), 2);
      expect(g.unreadFor('member1'), 0);
    });

    testWidgets("a non-member gets the error state, not the group", (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'admin2',
        location: '/leader/chat/g/grpDesign',
        conversations: [design],
        messages: {design.id: designMessages},
      );
      expect(find.text("We couldn't load this group."), findsOneWidget);
      expect(find.text('Hello team'), findsNothing);
    });
  });
}

/// A Chat tab filter chip, by key (its label may carry a count).
Finder _chip(String name) => find.byKey(ValueKey('chat-filter-$name'));

/// Scrolls the chip row so the chip is visible (the row scrolls
/// sideways on narrow screens), then taps it.
Future<void> _tapChip(WidgetTester tester, String name) async {
  await tester.ensureVisible(_chip(name));
  await tester.pumpAndSettle();
  await tester.tap(_chip(name));
}
