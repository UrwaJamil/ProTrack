import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/core/widgets/role_pill.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/chat/application/chat_providers.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/chat/data/conversation.dart';
import 'package:team_project_manager/features/chat/data/user_directory_repository.dart';
import 'package:team_project_manager/features/chat/presentation/chat_routes.dart';
import 'package:team_project_manager/features/chat/presentation/widgets/message_bubble.dart';
import 'package:team_project_manager/features/leader/screens/chat_screen.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';

import '../support/fake_chat.dart';
import '../support/people.dart';

final _now = DateTime(2026, 11, 9, 10);

typedef _Fakes = ({PreviewChatRepository chat, PreviewUserDirectory people});

/// The chat fake, but its conversation list fails [failures] times with
/// [error] first (rules / index not deployed yet), or never answers.
class _ListTrouble extends PreviewChatRepository {
  _ListTrouble({this.error, this.silent = false})
    : super(currentUid: () => 'admin', userExists: knownUids.contains);

  final Object? error;
  int failures = 1;
  final bool silent;
  int listens = 0;

  /// Never emits (a stalled listen).
  final _silence = StreamController<List<Conversation>>.broadcast();

  @override
  Stream<List<Conversation>> watchMyConversations(String uid) {
    listens++;
    if (silent) return _silence.stream;
    if (failures > 0) {
      failures--;
      return Stream.error(error!);
    }
    return super.watchMyConversations(uid);
  }
}

/// Every conversation read fails (e.g. rules not deployed).
class _ConversationTrouble extends PreviewChatRepository {
  _ConversationTrouble()
    : super(currentUid: () => 'member2', userExists: knownUids.contains);

  @override
  Stream<Conversation?> watchConversation(String cid) =>
      Stream.error(_firestoreError('permission-denied'));
}

FirebaseException _firestoreError(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

Future<_Fakes> _pump(
  WidgetTester tester, {
  String uid = 'admin',
  String location = '/leader/chat',
  List<Conversation> conversations = const [],
  Map<String, List<ChatMessage>> messages = const {},
  List<AppUser>? people,
  PreviewChatRepository? chat,
  bool settle = true,
  bool canCreateGroups = false,
}) async {
  tester.view.physicalSize = const Size(390, 884);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fakes = (
    chat:
        chat ??
        fakeChat(uid: uid, conversations: conversations, messages: messages),
    people: PreviewUserDirectory(people ?? directoryPeople()),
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
        chatRepositoryProvider.overrideWithValue(fakes.chat),
        userDirectoryRepositoryProvider.overrideWithValue(fakes.people),
        userRepositoryProvider.overrideWithValue(testUsers()),
        currentUidProvider.overrideWithValue(uid),
        todayProvider.overrideWithValue(_now),
        canCreateGroupsProvider.overrideWithValue(canCreateGroups),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return fakes;
}

/// Past the New chat search debounce.
Future<void> _typeSearch(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  final withMo = testConversation(
    'admin',
    'member1',
    [
      testMessage(
        'a1',
        'member1',
        'Are you free at 3?',
        DateTime(2026, 11, 9, 9, 20),
      ),
      testMessage(
        'a2',
        'member1',
        'See you then',
        DateTime(2026, 11, 9, 9, 30),
      ),
    ],
    unread: {'admin': 2},
  );
  final withMia = testConversation('admin', 'member2', [
    testMessage('b1', 'admin', 'Thanks', DateTime(2026, 11, 8, 16)),
  ]);

  group('Chats list', () {
    testWidgets('newest first: name, preview, time, unread badge', (
      tester,
    ) async {
      await _pump(tester, conversations: [withMia, withMo]);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Mo Member')).dy,
        lessThan(tester.getTopLeft(find.text('Mia Member')).dy),
      );
      expect(find.text('See you then'), findsOneWidget);
      expect(find.text('You: Thanks'), findsOneWidget);
      expect(find.text('30m'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('2'), findsOneWidget); // Mo's unread badge
    });

    testWidgets('empty state', (tester) async {
      await _pump(tester);
      expect(find.text('No chats yet'), findsOneWidget);
    });

    for (final code in ['permission-denied', 'failed-precondition']) {
      testWidgets('a $code error shows the error + Retry at once', (
        tester,
      ) async {
        final chat = _ListTrouble(error: _firestoreError(code));
        await _pump(tester, chat: chat, settle: false);
        await tester.pump();
        await tester.pump();
        // No (Riverpod auto-retry) spinner in between.
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text("We couldn't load your chats."), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(chat.listens, 1);

        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(chat.listens, 2);
        expect(find.text('No chats yet'), findsOneWidget);
      });
    }

    testWidgets('a listen that never answers errors after 20 s', (
      tester,
    ) async {
      final chat = _ListTrouble(silent: true);
      await _pump(tester, chat: chat, settle: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 19));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text("We couldn't load your chats."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('"Message yourself": a "You" tile, no badge, opens it', (
      tester,
    ) async {
      final notes = [
        testMessage('n1', 'admin', 'Buy milk', DateTime(2026, 11, 9, 9, 45)),
      ];
      final self = testConversation('admin', 'admin', notes);
      await _pump(
        tester,
        conversations: [withMia, self, withMo],
        messages: {self.id: notes},
      );
      expect(find.text('You'), findsOneWidget);
      // The preview without "You:", sorted by lastMessageAt (9:45 first).
      expect(find.text('Buy milk'), findsOneWidget);
      expect(find.text('You: Buy milk'), findsNothing);
      expect(
        tester.getTopLeft(find.text('You')).dy,
        lessThan(tester.getTopLeft(find.text('Mo Member')).dy),
      );
      expect(find.text('15m'), findsOneWidget);
      // Only Mo's badge.
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'You'), findsOneWidget);
      expect(find.text('Buy milk'), findsOneWidget);
    });

    testWidgets('tapping a row opens the conversation', (tester) async {
      await _pump(
        tester,
        conversations: [withMo],
        messages: {
          withMo.id: [
            testMessage(
              'a1',
              'member1',
              'Are you free at 3?',
              DateTime(2026, 11, 9, 9, 20),
            ),
            testMessage(
              'a2',
              'member1',
              'See you then',
              DateTime(2026, 11, 9, 9, 30),
            ),
          ],
        },
      );
      await tester.tap(find.text('Mo Member'));
      await tester.pumpAndSettle();
      expect(find.text('Are you free at 3?'), findsOneWidget);
    });

    testWidgets('round "+" at the bottom right opens New chat', (tester) async {
      await _pump(tester);
      final fab = find.byTooltip('New chat');
      expect(fab, findsOneWidget);
      final button = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(button.shape, isA<CircleBorder>());
      final center = tester.getCenter(fab);
      expect(center.dx, greaterThan(390 / 2));
      expect(center.dy, greaterThan(884 / 2));
      await tester.tap(fab);
      await tester.pumpAndSettle();
      expect(find.text('New chat'), findsOneWidget);
      expect(find.text('Search by name or email'), findsOneWidget);
    });

    testWidgets('Member: the same list under /member/chat', (tester) async {
      await _pump(
        tester,
        uid: 'member1',
        location: '/member/chat',
        conversations: [withMo],
        messages: {
          withMo.id: [
            testMessage(
              'a2',
              'member1',
              'See you then',
              DateTime(2026, 11, 9, 9, 30),
            ),
          ],
        },
      );
      expect(find.text('Ada Admin'), findsOneWidget);
      expect(find.text('You: See you then'), findsOneWidget);
      await tester.tap(find.text('Ada Admin'));
      await tester.pumpAndSettle();
      expect(find.text('See you then'), findsOneWidget);
    });
  });

  group('New chat', () {
    testWidgets('me pinned on top as "(You)", then everyone else, pills', (
      tester,
    ) async {
      await _pump(tester, location: '/leader/chat/new');
      expect(find.text('Ada Admin (You)'), findsOneWidget);
      expect(find.text('Ada Admin'), findsNothing); // not twice
      expect(find.text('Abe Admin'), findsOneWidget);
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Ada Admin (You)')).dy,
        lessThan(tester.getTopLeft(find.text('Abe Admin')).dy),
      );
      final pills = tester
          .widgetList<RolePill>(find.byType(RolePill))
          .map((p) => p.role.label);
      // My pinned profile comes from `users/{me}` (testUsers(): a Member
      // default role); the rest from the directory.
      expect(pills, ['Member', 'Admin', 'Member', 'Member']);
    });

    testWidgets('the pinned "(You)" row opens my self chat (dm_me_me)', (
      tester,
    ) async {
      final fakes = await _pump(tester, location: '/leader/chat/new');
      await tester.tap(find.text('Ada Admin (You)'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'You'), findsOneWidget);
      expect(
        find.text('Message yourself: notes, links, reminders'),
        findsOneWidget,
      );
      expect(fakes.chat.calls, isEmpty); // nothing written yet
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        'Remember the demo',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(fakes.chat.calls, ['send:dm_admin_admin']);
      final c = fakes.chat.conversation('dm_admin_admin')!;
      expect(c.memberIds, ['admin']);
      expect(c.unreadCounts, {'admin': 0});
      expect(find.text('Remember the demo'), findsOneWidget);
    });

    testWidgets('pages of 30, the next one loading on scroll', (tester) async {
      final fakes = await _pump(
        tester,
        location: '/leader/chat/new',
        people: directoryPeople(count: 50),
      );
      expect(fakes.people.calls, ['page:0']);
      expect(find.text('Person 49'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Person 49'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(fakes.people.calls, ['page:0', 'page:30']);
      expect(find.text('Person 49'), findsOneWidget);
    });

    testWidgets('search by name prefix (any case) and by email', (
      tester,
    ) async {
      final fakes = await _pump(tester, location: '/leader/chat/new');
      await _typeSearch(tester, 'mo');
      expect(find.text('Mo Member'), findsOneWidget);
      expect(find.text('Mia Member'), findsNothing);
      expect(fakes.people.calls.last, 'search:mo');

      await _typeSearch(tester, 'MEMBER2@');
      expect(find.text('Mia Member'), findsOneWidget);
      expect(find.text('Mo Member'), findsNothing);

      // Search finds me too, first, as "(You)": "Ad" matches Ada Admin
      // (me) by name and Abe Admin by email (admin2@…).
      await _typeSearch(tester, 'ad');
      expect(find.text('Ada Admin (You)'), findsOneWidget);
      expect(find.text('Abe Admin'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Ada Admin (You)')).dy,
        lessThan(tester.getTopLeft(find.text('Abe Admin')).dy),
      );

      await _typeSearch(tester, 'zzz');
      expect(find.text('No people found'), findsOneWidget);
    });

    testWidgets('error state with Retry', (tester) async {
      final people = PreviewUserDirectory(directoryPeople())
        ..error = StateError('offline');
      tester.view.physicalSize = const Size(390, 884);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        initialLocation: '/leader/chat/new',
        routes: chatRoutes(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatRepositoryProvider.overrideWithValue(fakeChat()),
            userDirectoryRepositoryProvider.overrideWithValue(people),
            currentUidProvider.overrideWithValue('admin'),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text("We couldn't load people."), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Mo Member'), findsOneWidget);
    });

    testWidgets('tapping a person opens an empty chat, writing nothing', (
      tester,
    ) async {
      final fakes = await _pump(tester, location: '/leader/chat/new');
      await tester.tap(find.text('Mia Member'));
      await tester.pumpAndSettle();
      expect(find.text('Say hello to Mia Member'), findsOneWidget);
      expect(fakes.chat.calls, isEmpty);
    });
  });

  group('Conversation', () {
    final history = [
      testMessage(
        'y1',
        'member1',
        'Yesterday from Mo',
        DateTime(2026, 11, 8, 17),
      ),
      testMessage('t1', 'admin', 'Morning from me', DateTime(2026, 11, 9, 9)),
      testMessage(
        't2',
        'member1',
        'Morning from Mo',
        DateTime(2026, 11, 9, 9, 30),
      ),
    ];
    final conv = testConversation(
      'admin',
      'member1',
      history,
      unread: {'admin': 1},
    );

    testWidgets('header, bubbles (mine right), times and day separators', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [conv],
        messages: {conv.id: history},
      );
      expect(find.widgetWithText(AppBar, 'Mo Member'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Yesterday')).dy,
        lessThan(tester.getTopLeft(find.text('Yesterday from Mo')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Today')).dy,
        lessThan(tester.getTopLeft(find.text('Morning from me')).dy),
      );
      expect(find.text('9:30 AM'), findsOneWidget);
      // The bubble's Align spans the row; measure the text itself.
      Offset centerOf(String text) => tester.getCenter(
        find.descendant(
          of: find.byType(MessageBubble),
          matching: find.text(text),
        ),
      );
      final mine = centerOf('Morning from me');
      final theirs = centerOf('Morning from Mo');
      expect(mine.dx, greaterThan(390 / 2));
      expect(theirs.dx, lessThan(390 / 2));
    });

    testWidgets('opening it marks it read for me', (tester) async {
      final fakes = await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [conv],
        messages: {conv.id: history},
      );
      expect(fakes.chat.calls, ['read:${conv.id}']);
      expect(fakes.chat.conversation(conv.id)!.unreadFor('admin'), 0);
    });

    testWidgets('send: appears live, field cleared; empty is blocked', (
      tester,
    ) async {
      final fakes = await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [conv],
        messages: {conv.id: history},
      );
      final send = find.byTooltip('Send');
      IconButton sendButton() => tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.send),
          matching: find.byType(IconButton),
        ),
      );
      expect(sendButton().onPressed, isNull);
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        '   ',
      );
      await tester.pump();
      expect(sendButton().onPressed, isNull);
      await tester.tap(send);
      await tester.pump();
      expect(fakes.chat.calls.where((c) => c.startsWith('send')), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        '  On my way  ',
      );
      await tester.pump();
      expect(sendButton().onPressed, isNotNull);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(fakes.chat.calls, contains('send:${conv.id}'));
      expect(find.text('On my way'), findsOneWidget); // trimmed
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('chat-composer')),
      );
      expect(field.controller!.text, isEmpty);
    });

    testWidgets('over 2000 characters: error and Send disabled', (
      tester,
    ) async {
      await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [conv],
        messages: {conv.id: history},
      );
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        'x' * 2001,
      );
      await tester.pump();
      expect(find.textContaining('At most 2000 characters'), findsOneWidget);
      final button = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.send),
          matching: find.byType(IconButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('a failed send keeps the text and says so', (tester) async {
      final fakes = await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [conv],
        messages: {conv.id: history},
      );
      fakes.chat.sendError = StateError('offline');
      await tester.enterText(find.byKey(const ValueKey('chat-composer')), 'Hi');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't send. Try again."), findsOneWidget);
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('chat-composer')),
      );
      expect(field.controller!.text, 'Hi');
    });

    testWidgets('no chat yet: "Say hello"; the first message creates it', (
      tester,
    ) async {
      final fakes = await _pump(tester, location: '/leader/chat/member2');
      expect(find.text('Say hello to Mia Member'), findsOneWidget);
      expect(fakes.chat.calls, isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('chat-composer')),
        'Hello Mia',
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      final cid = dmConversationId('admin', 'member2');
      expect(fakes.chat.calls, ['send:$cid']);
      expect(find.text('Hello Mia'), findsOneWidget);
      expect(find.text('Say hello to Mia Member'), findsNothing);
      expect(fakes.chat.conversation(cid)!.unreadFor('member2'), 1);
    });

    testWidgets('scrolling up loads older messages (30 at a time)', (
      tester,
    ) async {
      final many = [
        for (var i = 0; i < 45; i++)
          testMessage(
            'm$i',
            i.isEven ? 'admin' : 'member1',
            'Message $i',
            DateTime(2026, 11, 9, 8).add(Duration(minutes: i)),
          ),
      ];
      await _pump(
        tester,
        location: '/leader/chat/member1',
        conversations: [testConversation('admin', 'member1', many)],
        messages: {dmConversationId('admin', 'member1'): many},
      );
      expect(find.text('Message 44'), findsOneWidget);
      // Only the newest 30 are loaded: the oldest isn't in the list yet.
      expect(find.text('Message 0', skipOffstage: false), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Message 0'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Message 0'), findsOneWidget);
    });

    testWidgets('self chat: "You", its empty state; notes send normally', (
      tester,
    ) async {
      final fakes = await _pump(tester, location: '/leader/chat/admin');
      expect(find.widgetWithText(AppBar, 'You'), findsOneWidget);
      expect(
        find.text('Message yourself: notes, links, reminders'),
        findsOneWidget,
      );
      for (final note in ['First note', 'Second note']) {
        await tester.enterText(
          find.byKey(const ValueKey('chat-composer')),
          note,
        );
        await tester.pump();
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
      }
      expect(fakes.chat.calls, ['send:dm_admin_admin', 'send:dm_admin_admin']);
      expect(fakes.chat.conversation('dm_admin_admin')!.unreadCounts, {
        'admin': 0,
      });
      // Mine, on the right; no mark-read write (the count is always 0).
      expect(find.text('First note'), findsOneWidget);
      expect(find.text('Second note'), findsOneWidget);
    });

    testWidgets('a conversation that fails to load shows error + Retry', (
      tester,
    ) async {
      await _pump(
        tester,
        uid: 'member2',
        location: '/member/chat/member1',
        chat: _ConversationTrouble(),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text("We couldn't load this chat."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
