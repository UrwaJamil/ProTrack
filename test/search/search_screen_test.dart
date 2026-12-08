import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:team_project_manager/app/theme_mode_controller.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_chat_repository.dart';
import 'package:team_project_manager/dev_preview/mock/mock_chats.dart';
import 'package:team_project_manager/dev_preview/mock/mock_people.dart';
import 'package:team_project_manager/dev_preview/mock/mock_projects.dart';
import 'package:team_project_manager/dev_preview/preview_app.dart';
import 'package:team_project_manager/dev_preview/preview_overrides.dart';
import 'package:team_project_manager/dev_preview/preview_router.dart';
import 'package:team_project_manager/dev_preview/preview_session.dart';
import 'package:team_project_manager/features/auth/application/auth_controller.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/chat/data/chat_repository.dart';
import 'package:team_project_manager/features/meetings/application/meetings_providers.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/search/presentation/search_screen.dart';
import 'package:team_project_manager/features/search/presentation/widgets/search_highlight.dart';

/// Lets streams, timers (the 250 ms debounce) and short animations run;
/// pumpAndSettle never settles with the blinking cursor.
Future<void> _settle(WidgetTester tester, [int frames = 12]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

typedef _App = ({ProviderContainer container, GoRouter router});

/// The dev preview app (real routers, app bar and fakes with the mock
/// data), signed in as Tariq (Admin) or Ayesha (Member), on Home.
Future<_App> _pump(
  WidgetTester tester, {
  UserRole role = UserRole.leader,
  Size size = const Size(390, 884),
  bool dark = false,
  double textScale = 1,
  List<dynamic> extraOverrides = const [],
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final container = ProviderContainer(
    overrides: [...previewOverrides(), ...extraOverrides.cast()],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PreviewApp()),
  );
  await _settle(tester);
  if (dark) {
    await container
        .read(themeModeProvider.notifier)
        .setThemeMode(ThemeMode.dark);
  }
  var switched = false;
  unawaited(
    switchPreviewRole(
      current: container.read(authControllerProvider),
      controller: container.read(authControllerProvider.notifier),
      role: role,
    ).whenComplete(() => switched = true),
  );
  for (var i = 0; i < 50 && !switched; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final router = container.read(previewRouterProvider);
  router.go(role == UserRole.leader ? '/leader/projects' : '/member/projects');
  await _settle(tester);
  return (container: container, router: router);
}

Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Search'));
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const ValueKey('search-field')), text);
  await _settle(tester, 6);
}

/// Tall enough that every section is built (lists are lazy).
const _tall = Size(390, 2400);

Finder _section(String kind) => find.byKey(ValueKey('search-section-$kind'));

Finder _row(String kind, String id) =>
    find.byKey(ValueKey('search-result-$kind-$id'));

Finder _rowsOf(String kind) => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('search-result-$kind-'),
);

Future<void> _tapRow(WidgetTester tester, Finder row) async {
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
  await _settle(tester);
}

void main() {
  group('opening Search', () {
    for (final role in UserRole.values) {
      testWidgets('${role.label}: the magnifier opens /search, focused, '
          'and back returns to Home', (tester) async {
        final app = await _pump(tester, role: role);
        await _openSearch(tester);
        expect(app.router.state.uri.path, '/search');
        expect(find.byType(SearchScreen), findsOneWidget);
        final field = tester.widget<TextField>(
          find.byKey(const ValueKey('search-field')),
        );
        expect(field.autofocus, isTrue);
        expect(field.focusNode!.hasFocus, isTrue);
        expect(
          find.text('Search projects, tasks, people, meetings, chats'),
          findsOneWidget,
        );
        expect(find.text('Search arrives in a later phase.'), findsNothing);
        expect(find.byKey(const ValueKey('search-welcome')), findsOneWidget);
        expect(find.text('Search anything in ProTrack'), findsOneWidget);
        for (final chip in [
          'all',
          'projects',
          'tasks',
          'people',
          'meetings',
          'chats',
        ]) {
          expect(find.byKey(ValueKey('search-chip-$chip')), findsOneWidget);
        }
        await tester.tap(find.byKey(const ValueKey('search-back')));
        await _settle(tester);
        expect(
          app.router.state.uri.path,
          role == UserRole.leader ? '/leader/projects' : '/member/projects',
        );
      });
    }
  });

  group('results', () {
    testWidgets('typing shows grouped sections with counts and highlighted '
        'titles', (tester) async {
      await _pump(tester, size: _tall);
      await _openSearch(tester);
      await _type(tester, 'design');
      expect(_section('projects'), findsOneWidget);
      expect(_section('tasks'), findsOneWidget);
      expect(_section('meetings'), findsOneWidget);
      // Design System (title) and Mobile App v2 ("Redesign" in its
      // description): the title match first.
      expect(find.text('Projects (2)'), findsOneWidget);
      final first = tester.getTopLeft(
        _row('projects', MockProjects.designSystem),
      );
      final second = tester.getTopLeft(
        _row('projects', MockProjects.mobileApp),
      );
      expect(first.dy, lessThan(second.dy));
      expect(_row('projects', MockProjects.designSystem), findsOneWidget);
      // The match is bold in the highlight color.
      final rich = tester.widget<RichText>(
        find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is HighlightedText && w.text == 'Design System',
          ),
          matching: find.byType(RichText),
        ),
      );
      final spans = <TextSpan>[];
      rich.text.visitChildren((s) {
        if (s is TextSpan && s.text != null) spans.add(s);
        return true;
      });
      expect(spans.map((s) => s.text), ['Design', ' System']);
      expect(spans.first.style!.fontWeight, FontWeight.w800);
      expect(spans.last.style, isNull);
    });

    testWidgets('filter chips narrow results; Show all switches chip', (
      tester,
    ) async {
      await _pump(tester, size: _tall);
      await _openSearch(tester);
      await _type(tester, 'e');
      // Under All, tasks are capped at 5 with "Show all".
      expect(_rowsOf('tasks'), findsNWidgets(5));
      final showAll = find.byKey(const ValueKey('search-show-all-tasks'));
      expect(showAll, findsOneWidget);
      await tester.tap(showAll);
      await _settle(tester, 4);
      expect(_section('projects'), findsNothing);
      expect(_section('meetings'), findsNothing);
      expect(_rowsOf('tasks').evaluate().length, greaterThan(5));
      expect(showAll, findsNothing);

      await _type(tester, 'design');
      final meetingsChip = find.byKey(const ValueKey('search-chip-meetings'));
      await tester.ensureVisible(meetingsChip);
      await tester.pump();
      await tester.tap(meetingsChip);
      await _settle(tester, 4);
      expect(_section('tasks'), findsNothing);
      expect(_section('projects'), findsNothing);
      expect(_section('meetings'), findsOneWidget);
      expect(_rowsOf('meetings'), findsWidgets);
    });

    testWidgets('no results', (tester) async {
      await _pump(tester);
      await _openSearch(tester);
      await _type(tester, 'qwxyzq');
      expect(find.byKey(const ValueKey('search-no-results')), findsOneWidget);
      expect(find.text("No results for 'qwxyzq'"), findsOneWidget);
    });

    testWidgets('a source error shows Retry while the others still show', (
      tester,
    ) async {
      var calls = 0;
      await _pump(
        tester,
        extraOverrides: [
          myMeetingsProvider.overrideWith((ref) {
            calls++;
            return calls == 1
                ? Stream<List<Meeting>>.error(StateError('offline'))
                : Stream.value(const <Meeting>[]);
          }),
        ],
      );
      await _openSearch(tester);
      await _type(tester, 'design');
      final error = find.byKey(const ValueKey('search-error-meetings'));
      expect(find.text("Couldn't search meetings."), findsOneWidget);
      expect(error, findsOneWidget);
      expect(_section('projects'), findsOneWidget);
      await tester.tap(
        find.descendant(of: error, matching: find.text('Retry')),
      );
      await _settle(tester);
      expect(error, findsNothing);
    });

    testWidgets('chats I deleted ("Delete chat") are not found', (
      tester,
    ) async {
      final app = await _pump(tester, size: _tall);
      await _openSearch(tester);
      // Tariq deleted his chat with Zain (mock): its last message and
      // Zain's name find no chat (Zain still shows as a person).
      await _type(tester, 'Noted');
      expect(_row('chats', MockChats.tariqZain), findsNothing);
      await _type(tester, 'Zain');
      expect(_row('chats', MockChats.tariqZain), findsNothing);
      // Hamza's chat is found until Tariq deletes it.
      await _type(tester, 'Hamza');
      expect(_row('chats', MockChats.tariqHamza), findsOneWidget);
      final chat =
          app.container.read(chatRepositoryProvider) as PreviewChatRepository;
      await chat.clearChats([MockChats.tariqHamza], MockPeople.tariq);
      await _settle(tester);
      expect(_row('chats', MockChats.tariqHamza), findsNothing);
    });

    testWidgets('Member: never finds projects / tasks they cannot read', (
      tester,
    ) async {
      final app = await _pump(tester, role: UserRole.member);
      await _openSearch(tester);
      // Cloud Migration: Ayesha isn't a member.
      await _type(tester, 'cloud migration');
      expect(_row('projects', MockProjects.cloudMigration), findsNothing);
      await _type(tester, 'schema');
      expect(_section('tasks'), findsNothing);
      // The Admin who leads it does.
      expect(app.router.state.uri.path, '/search');
    });

    testWidgets('Admin finds the same project and task', (tester) async {
      await _pump(tester);
      await _openSearch(tester);
      await _type(tester, 'cloud migration');
      expect(_row('projects', MockProjects.cloudMigration), findsOneWidget);
      await _type(tester, 'schema');
      expect(_section('tasks'), findsOneWidget);
    });
  });

  group('opening a result', () {
    testWidgets('Admin: project, task, meeting, chat, person, chat icon', (
      tester,
    ) async {
      final app = await _pump(tester, size: _tall);
      await _openSearch(tester);

      Future<void> expectOpens(Finder row, bool Function(String) path) async {
        await _tapRow(tester, row);
        final at = app.router.state.uri.path;
        expect(path(at), isTrue, reason: at);
        app.router.pop();
        await _settle(tester, 4);
      }

      await _type(tester, 'design');
      await expectOpens(
        _row('projects', MockProjects.designSystem),
        (p) => p == '/leader/projects/${MockProjects.designSystem}',
      );
      await expectOpens(
        _rowsOf('tasks').first,
        (p) => RegExp(r'^/leader/projects/[^/]+/tasks/[^/]+$').hasMatch(p),
      );
      await expectOpens(
        _rowsOf('meetings').first,
        (p) => RegExp(r'^/leader/meetings/[^/]+$').hasMatch(p),
      );
      await _type(tester, 'sara');
      await expectOpens(
        _row('people', MockPeople.sara),
        (p) => p == '/leader/team/${MockPeople.sara}',
      );
      await expectOpens(
        find.byKey(ValueKey('search-chat-${MockPeople.sara}')),
        (p) => p == '/leader/chat/${MockPeople.sara}',
      );
      await _type(tester, 'hamza');
      await expectOpens(
        _rowsOf('chats').first,
        (p) => p == '/leader/chat/${MockPeople.hamza}',
      );
    });

    testWidgets('Member: project / task / meeting on /member, person opens '
        'the chat (no chat icon)', (tester) async {
      final app = await _pump(tester, role: UserRole.member, size: _tall);
      await _openSearch(tester);

      Future<void> expectOpens(Finder row, bool Function(String) path) async {
        await _tapRow(tester, row);
        final at = app.router.state.uri.path;
        expect(path(at), isTrue, reason: at);
        app.router.pop();
        await _settle(tester, 4);
      }

      await _type(tester, 'design');
      await expectOpens(
        _row('projects', MockProjects.designSystem),
        (p) => p == '/member/projects/${MockProjects.designSystem}',
      );
      await expectOpens(
        _rowsOf('tasks').first,
        (p) => RegExp(r'^/member/projects/[^/]+/tasks/[^/]+$').hasMatch(p),
      );
      if (_rowsOf('meetings').evaluate().isNotEmpty) {
        await expectOpens(
          _rowsOf('meetings').first,
          (p) => p.startsWith('/member/meetings/'),
        );
      }
      await _type(tester, 'hamza');
      expect(
        find.byKey(ValueKey('search-chat-${MockPeople.hamza}')),
        findsNothing,
      );
      await expectOpens(
        _row('people', MockPeople.hamza),
        (p) => p == '/member/chat/${MockPeople.hamza}',
      );
    });

    testWidgets('opening a result saves the query to Recent searches', (
      tester,
    ) async {
      final app = await _pump(tester);
      await _openSearch(tester);
      await _type(tester, 'design');
      await _tapRow(tester, _row('projects', MockProjects.designSystem));
      app.router.pop(); // back to Search
      await _settle(tester, 4);
      await tester.tap(find.byKey(const ValueKey('search-back')));
      await _settle(tester);
      await _openSearch(tester);
      expect(find.text('Recent searches'), findsOneWidget);
      expect(find.byKey(const ValueKey('search-recent-design')), findsOne);
      // Tap re-runs it.
      await tester.tap(find.byKey(const ValueKey('search-recent-design')));
      await _settle(tester, 4);
      expect(_section('projects'), findsOneWidget);
      // Clear empties the list.
      await tester.tap(find.byKey(const ValueKey('search-clear')));
      await _settle(tester, 4);
      await tester.tap(find.byKey(const ValueKey('search-recent-clear')));
      await _settle(tester, 4);
      expect(find.text('Recent searches'), findsNothing);
    });

    testWidgets('a quick search runs its predefined filter', (tester) async {
      await _pump(tester);
      await _openSearch(tester);
      await tester.tap(find.byKey(const ValueKey('search-preset-myProjects')));
      await _settle(tester, 4);
      expect(
        find.byKey(const ValueKey('search-preset-header')),
        findsOneWidget,
      );
      expect(_section('projects'), findsOneWidget);
      // Archived ones are left out.
      expect(_row('projects', MockProjects.legacy), findsNothing);
      expect(_row('projects', MockProjects.mobileApp), findsOneWidget);
    });
  });

  group('layout', () {
    for (final dark in [false, true]) {
      for (final role in UserRole.values) {
        testWidgets('${dark ? 'dark' : 'light'} · ${role.label}: no overflow '
            'at 320 px, text x1.3', (tester) async {
          await _pump(
            tester,
            role: role,
            dark: dark,
            size: const Size(320, 800),
            textScale: 1.3,
          );
          expect(tester.takeException(), isNull, reason: 'home');
          await _openSearch(tester);
          expect(tester.takeException(), isNull);
          for (final q in ['design', 'sara', 'hamza']) {
            await _type(tester, q);
            expect(tester.takeException(), isNull, reason: q);
          }
          final chats = find.byKey(const ValueKey('search-chip-chats'));
          await tester.ensureVisible(chats);
          await tester.pump();
          await tester.tap(chats);
          await _settle(tester, 4);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('wide screens: centered at 720 px', (tester) async {
      await _pump(tester, size: const Size(1200, 900));
      await _openSearch(tester);
      final field = tester.getRect(find.byKey(const ValueKey('search-field')));
      expect(field.right, lessThanOrEqualTo(600 + 360));
      expect(field.left, greaterThanOrEqualTo(600 - 360));
    });
  });
}
