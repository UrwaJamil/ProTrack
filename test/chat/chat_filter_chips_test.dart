import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/chat/presentation/chat_routes.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/chat_filter_chip.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:team_project_manager/features/leader/screens/chat_screen.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_chat.dart';
import '../support/people.dart';

final _now = DateTime(2026, 11, 9, 10);

Future<void> _pump(
  WidgetTester tester, {
  String uid = 'admin',
  String location = '/leader/chat',
  required List<Conversation> conversations,
  ThemeData? theme,
  Size size = const Size(390, 884),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        chatRepositoryProvider.overrideWithValue(
          fakeChat(uid: uid, conversations: conversations),
        ),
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
}

Finder _chip(String name) => find.byKey(ValueKey('chat-filter-$name'));

Future<void> _tapChip(WidgetTester tester, String name) async {
  await tester.ensureVisible(_chip(name));
  await tester.pumpAndSettle();
  await tester.tap(_chip(name));
  await tester.pumpAndSettle();
}

BoxDecoration _decoration(WidgetTester tester, String name) =>
    tester
            .widget<AnimatedContainer>(
              find.descendant(
                of: _chip(name),
                matching: find.byType(AnimatedContainer),
              ),
            )
            .decoration!
        as BoxDecoration;

Color? _labelColor(WidgetTester tester, String name) => tester
    .widget<Text>(find.descendant(of: _chip(name), matching: find.byType(Text)))
    .style
    ?.color;

/// The kind icon (not the selected check).
Icon _kindIcon(WidgetTester tester, ChatFilter f) => tester.widget<Icon>(
  find.descendant(of: _chip(f.name), matching: find.byIcon(chatFilterIcon(f))),
);

void _expectChip(
  WidgetTester tester,
  ChatFilter f,
  ChatChipColors c, {
  required bool selected,
  required List<BoxShadow> softShadow,
}) {
  final d = _decoration(tester, f.name);
  final fg = selected ? c.onSelected : c.foreground;
  expect(
    d.color,
    selected ? c.selectedBackground : c.background,
    reason: f.name,
  );
  final border = d.border! as Border;
  expect(border.top.color, selected ? c.selectedBackground : c.border);
  expect(border.top.width, 1.2);
  expect(d.boxShadow, selected ? softShadow : isNull);
  expect(_labelColor(tester, f.name), fg);
  expect(_kindIcon(tester, f).color, fg);
  expect(
    find.descendant(
      of: _chip(f.name),
      matching: find.byKey(const ValueKey('chat-filter-check')),
    ),
    selected ? findsOneWidget : findsNothing,
  );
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
  final design = testGroup(
    'grpDesign',
    'Design Team',
    ['admin', 'member1', 'member2'],
    [testMessage('g1', 'member1', 'Hello team', DateTime(2026, 11, 9, 9))],
    readCount: {'admin': 0, 'member1': 1, 'member2': 1},
  );
  final qa = testGroup(
    'grpQa',
    'QA Sync',
    ['admin', 'member2'],
    const [],
    createdAt: DateTime(2026, 11, 7, 12),
  );
  final all = [dm, design, readDm, qa];

  group('ChatColors tokens', () {
    test('light: sky / mint / butter families', () {
      const c = ChatColors.light;
      expect(c.chipBorderWidth, 1.2);
      expect(c.all.background, const Color(0xFFDCEFFC));
      expect(c.all.border, const Color(0xFF3B8FC4));
      expect(c.all.foreground, const Color(0xFF1F5F8F));
      expect(c.all.selectedBackground, const Color(0xFF3B8FC4));
      expect(c.all.onSelected, const Color(0xFFFFFFFF));
      expect(c.unread.background, const Color(0xFFD8F5EA));
      expect(c.unread.border, const Color(0xFF2FA37F));
      expect(c.unread.foreground, const Color(0xFF157A5A));
      expect(c.unread.selectedBackground, const Color(0xFF2FA37F));
      expect(c.unread.onSelected, const Color(0xFFFFFFFF));
      expect(c.groups.background, const Color(0xFFFFF3C4));
      expect(c.groups.border, const Color(0xFFD9A81E));
      expect(c.groups.foreground, const Color(0xFF8A6A00));
      expect(c.groups.selectedBackground, const Color(0xFFFFC93C));
      expect(c.groups.onSelected, const Color(0xFF3A2D00));
    });

    test('dark: deep tints, 55 % accent borders, accent text', () {
      const c = ChatColors.dark;
      expect(c.chipBorderWidth, 1.2);
      expect(c.all.background, const Color(0xFF12243A));
      expect(c.all.border, const Color(0x8C5BB8F0));
      expect(c.all.foreground, const Color(0xFF5BB8F0));
      expect(c.all.selectedBackground, const Color(0xFF5BB8F0));
      expect(c.all.onSelected, const Color(0xFF06223A));
      expect(c.unread.background, const Color(0xFF11271F));
      expect(c.unread.border, const Color(0x8C4CD6A8));
      expect(c.unread.foreground, const Color(0xFF4CD6A8));
      expect(c.unread.selectedBackground, const Color(0xFF4CD6A8));
      expect(c.unread.onSelected, const Color(0xFF06261B));
      expect(c.groups.background, const Color(0xFF2B2112));
      expect(c.groups.border, const Color(0x8CFFC93C));
      expect(c.groups.foreground, const Color(0xFFFFC93C));
      expect(c.groups.selectedBackground, const Color(0xFFFFC93C));
      expect(c.groups.onSelected, const Color(0xFF1A1405));
    });

    test('registered on both app themes', () {
      expect(AppTheme.lightTheme.chatColors, ChatColors.light);
      expect(AppTheme.darkTheme.chatColors, ChatColors.dark);
    });
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
    testWidgets('$mode: each chip uses its tokens, selected and not', (
      tester,
    ) async {
      await _pump(tester, conversations: all, theme: theme);
      final c = theme.chatColors;
      final soft = theme.appShadows.soft;
      final colors = {
        ChatFilter.all: c.all,
        ChatFilter.unread: c.unread,
        ChatFilter.groups: c.groups,
      };
      for (final selected in ChatFilter.values) {
        if (selected != ChatFilter.all) await _tapChip(tester, selected.name);
        for (final f in ChatFilter.values) {
          _expectChip(
            tester,
            f,
            colors[f]!,
            selected: f == selected,
            softShadow: soft,
          );
        }
      }
    });
  }

  testWidgets('icons, pill shape, min height 36 and 8 px gaps', (tester) async {
    await _pump(tester, conversations: all);
    for (final f in ChatFilter.values) {
      expect(_kindIcon(tester, f).icon, chatFilterIcon(f));
      expect(tester.getSize(_chip(f.name)).height, greaterThanOrEqualTo(36));
      final radius = _decoration(tester, f.name).borderRadius!;
      expect(radius, BorderRadius.circular(999));
    }
    expect(chatFilterIcon(ChatFilter.all), Icons.chat_bubble_outline);
    expect(chatFilterIcon(ChatFilter.unread), Icons.mark_chat_unread_outlined);
    expect(chatFilterIcon(ChatFilter.groups), Icons.groups_outlined);
    final gap =
        tester.getTopLeft(_chip('unread')).dx -
        tester.getTopRight(_chip('all')).dx;
    expect(gap, 8);
    // The row scrolls sideways.
    final scroll = tester.widget<SingleChildScrollView>(
      find.byKey(const ValueKey('chat-filters')),
    );
    expect(scroll.scrollDirection, Axis.horizontal);
  });

  group('counts', () {
    testWidgets('"Unread (2)" and "Groups (2)", All has none', (tester) async {
      await _pump(tester, conversations: all);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Unread (2)'), findsOneWidget);
      expect(find.text('Groups (2)'), findsOneWidget);
    });

    testWidgets('hidden at 0', (tester) async {
      await _pump(tester, conversations: [readDm]);
      expect(find.text('Unread'), findsOneWidget);
      expect(find.text('Groups'), findsOneWidget);
      expect(find.textContaining('('), findsNothing);
    });

    testWidgets('follow the list: reading a chat lowers Unread', (
      tester,
    ) async {
      await _pump(tester, conversations: [dm, readDm]);
      expect(find.text('Unread (1)'), findsOneWidget);
      await tester.tap(find.text('Mo Member'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Unread'), findsOneWidget);
    });

    test('label helper', () {
      expect(chatFilterLabel(ChatFilter.all, 4), 'All');
      expect(chatFilterLabel(ChatFilter.unread, 3), 'Unread (3)');
      expect(chatFilterLabel(ChatFilter.unread, 0), 'Unread');
      expect(chatFilterLabel(ChatFilter.groups, null), 'Groups');
    });
  });

  testWidgets('selecting filters the list as before (single-select)', (
    tester,
  ) async {
    await _pump(tester, conversations: all);
    expect(find.byType(ConversationTile), findsNWidgets(4));
    await _tapChip(tester, 'unread');
    expect(find.byType(ConversationTile), findsNWidgets(2));
    expect(find.byKey(const ValueKey('chat-filter-check')), findsOneWidget);
    await _tapChip(tester, 'groups');
    expect(find.byType(ConversationTile), findsNWidgets(2));
    expect(find.text('QA Sync'), findsOneWidget);
    expect(find.text('Mo Member'), findsNothing);
    expect(find.byKey(const ValueKey('chat-filter-check')), findsOneWidget);
    await _tapChip(tester, 'all');
    expect(find.byType(ConversationTile), findsNWidgets(4));
  });

  for (final dark in [false, true]) {
    for (final member in [false, true]) {
      final label = '${dark ? 'dark' : 'light'} ${member ? 'Member' : 'Admin'}';
      testWidgets('$label: no overflow at 320 px, text scale 1.3', (
        tester,
      ) async {
        await _pump(
          tester,
          uid: member ? 'member1' : 'admin',
          location: member ? '/member/chat' : '/leader/chat',
          conversations: member
              ? [
                  testConversation(
                    'admin',
                    'member1',
                    [testMessage('d1', 'admin', 'Hi', _now)],
                    unread: {'member1': 1},
                  ),
                  testGroup('grpDesign', 'Design Team', [
                    'admin',
                    'member1',
                  ], const []),
                ]
              : all,
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          size: const Size(320, 700),
          textScale: 1.3,
        );
        expect(tester.takeException(), isNull);
        for (final f in ChatFilter.values) {
          await _tapChip(tester, f.name);
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(_chip(f.name)).height,
            greaterThanOrEqualTo(36),
          );
        }
        // Admin and Member get the same chips.
        for (final f in ChatFilter.values) {
          expect(_chip(f.name), findsOneWidget);
        }
      });
    }
  }
}
