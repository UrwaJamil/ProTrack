import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:team_project_manager/app/theme.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_leave_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_meeting_record_repository.dart';
import 'package:team_project_manager/features/auth/application/session_role_provider.dart';
import 'package:team_project_manager/features/auth/data/user_repository.dart';
import 'package:team_project_manager/features/leave/data/leave_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_record.dart';
import 'package:team_project_manager/features/meetings/data/meeting_record_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_paths.dart';
import 'package:team_project_manager/features/meetings/presentation/meeting_routes.dart';
import 'package:team_project_manager/features/profile/presentation/settings_paths.dart';
import 'package:team_project_manager/features/profile/presentation/settings_routes.dart';
import 'package:team_project_manager/features/projects/application/projects_providers.dart';
import 'package:team_project_manager/features/projects/data/project_repository.dart';

import '../meetings/meeting_test_harness.dart';
import '../support/fake_meetings.dart';
import '../support/fake_projects.dart';
import '../support/people.dart';
import '../support/project_fixtures.dart';

final _now = meetingTestNow; // Tue 17 Nov 2026, 14:30

/// admin hosts four meetings (one past with a transcript, one past
/// without, one upcoming, one saved as cancelled by an older app, which
/// is hidden); admin2 hosts one admin is invited to.
final _meetings = [
  testMeeting(
    id: 'retro',
    title: 'Sprint retro',
    start: _now.subtract(const Duration(days: 1)),
  ),
  testMeeting(
    id: 'review',
    title: 'Sprint review',
    start: _now.subtract(const Duration(hours: 3)),
  ),
  testMeeting(
    id: 'planning',
    title: 'Planning',
    start: _now.add(const Duration(days: 1)),
  ),
  testMeeting(
    id: 'sync',
    title: 'Design sync',
    start: _now.add(const Duration(hours: 5)),
    status: MeetingStatus.cancelled,
  ),
  testMeeting(
    id: 'theirs',
    title: 'Their meeting',
    organizer: 'admin2',
    invited: const ['admin'],
    start: _now.subtract(const Duration(hours: 4)),
  ),
];

Future<PreviewMeetingRecordRepository> _pump(
  WidgetTester tester, {
  String location = meetingRecordsPath,
  String uid = 'admin',
  bool admin = true,
}) async {
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final byId = {for (final m in _meetings) m.id: m};
  final records = PreviewMeetingRecordRepository(
    currentUid: () => uid,
    meetingOf: (id) => byId[id],
    isAdmin: {'admin', 'admin2'}.contains,
    records: [
      MeetingRecord(
        meetingId: 'retro',
        organizerId: 'admin',
        transcript: 'Old transcript',
        notes: 'Old notes',
        createdAt: DateTime(2026, 11, 16),
        updatedAt: DateTime(2026, 11, 16),
      ),
    ],
    now: () => _now,
  );
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('Home')),
      ),
      ...settingsRoutes(),
      ...meetingRoutes(),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        meetingRepositoryProvider.overrideWithValue(
          fakeMeetings(
            meetings: _meetings,
            projects: [testProject()],
            uid: uid,
          ),
        ),
        meetingRecordRepositoryProvider.overrideWithValue(records),
        projectRepositoryProvider.overrideWithValue(
          FakeProjectRepository([testProject()]),
        ),
        userRepositoryProvider.overrideWithValue(testUsers()),
        leaveRepositoryProvider.overrideWithValue(PreviewLeaveRepository()),
        currentUidProvider.overrideWithValue(uid),
        isAdminSessionProvider.overrideWithValue(admin),
        todayProvider.overrideWithValue(_now),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Push (not go), so screens have a back stack like in the app.
  router.push(location);
  await tester.pumpAndSettle();
  return records;
}

void main() {
  testWidgets('only my hosted meetings, newest first, with badges', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Their meeting'), findsNothing);
    // The old cancelled "Design sync" is hidden.
    expect(find.text('Design sync'), findsNothing);
    final titles = ['Planning', 'Sprint review', 'Sprint retro'];
    for (final t in titles) {
      expect(find.text(t), findsOneWidget);
    }
    final ys = [for (final t in titles) tester.getTopLeft(find.text(t)).dy];
    expect(ys, orderedEquals([...ys]..sort()));
    expect(find.text('Transcript added'), findsOneWidget);
    expect(find.text('No transcript'), findsNWidgets(2));
    expect(find.textContaining('ancelled'), findsNothing);
    expect(find.textContaining('2 participants'), findsNWidgets(3));
  });

  testWidgets('search by title', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'retro');
    await tester.pumpAndSettle();
    expect(find.text('Sprint retro'), findsOneWidget);
    expect(find.text('Sprint review'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No matching meetings'), findsOneWidget);
  });

  testWidgets('add a transcript to an ended meeting', (tester) async {
    final records = await _pump(tester);
    await tester.tap(find.text('Sprint review'));
    await tester.pumpAndSettle();
    expect(find.text('Only you can see this record.'), findsOneWidget);
    final add = find.widgetWithText(FilledButton, 'Add transcript');
    expect(tester.widget<FilledButton>(add).onPressed, isNull); // empty
    await tester.enterText(
      find.byKey(const ValueKey('record-transcript')),
      'Host: hello',
    );
    await tester.enterText(
      find.byKey(const ValueKey('record-notes')),
      'Ship it',
    );
    await tester.pump();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(records.calls, ['save:review']);
    expect(records.record('review')!.transcript, 'Host: hello');
    expect(records.record('review')!.notes, 'Ship it');
    expect(find.text('Record saved'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Transcript added'), findsNWidgets(2));
  });

  testWidgets('edit, copy and delete an existing transcript', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final records = await _pump(tester, location: meetingRecordPath('retro'));
    expect(find.text('Old transcript'), findsOneWidget);
    expect(find.text('Old notes'), findsOneWidget);
    // Shown as plain text; editing starts with Edit.
    expect(
      find.byKey(const ValueKey('record-transcript-text')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('record-transcript')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('record-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('record-transcript')),
      'New transcript',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save changes'));
    await tester.pumpAndSettle();
    expect(records.record('retro')!.transcript, 'New transcript');
    expect(records.record('retro')!.createdAt, DateTime(2026, 11, 16));

    await tester.tap(find.text('Copy transcript'));
    await tester.pumpAndSettle();
    expect(copied, 'New transcript');
    expect(find.text('Transcript copied'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this record?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(records.calls, ['save:retro', 'delete:retro']);
    expect(records.record('retro'), isNull);
  });

  testWidgets('an upcoming meeting: "Available after the meeting ends"', (
    tester,
  ) async {
    await _pump(tester, location: meetingRecordPath('planning'));
    expect(find.text('Available after the meeting ends'), findsOneWidget);
    expect(find.byKey(const ValueKey('record-transcript')), findsNothing);
  });

  testWidgets('an old cancelled meeting gets no new record', (tester) async {
    await _pump(tester, location: meetingRecordPath('sync'));
    expect(find.byKey(const ValueKey('record-transcript')), findsNothing);
    expect(find.textContaining('ancelled'), findsNothing);
  });

  testWidgets("someone else's meeting: refused", (tester) async {
    await _pump(tester, location: meetingRecordPath('theirs'));
    expect(find.textContaining("Only the meeting's host"), findsOneWidget);
  });

  group('meeting detail shortcut', () {
    testWidgets('the host Admin of an ended meeting sees it', (tester) async {
      await _pump(
        tester,
        location: meetingDetailPath('review', adminView: true),
      );
      expect(find.byTooltip('Meeting record'), findsOneWidget);
      await tester.tap(find.byTooltip('Meeting record'));
      await tester.pumpAndSettle();
      expect(find.text('Only you can see this record.'), findsOneWidget);
    });

    testWidgets('not before it ends, nor for a participant', (tester) async {
      await _pump(
        tester,
        location: meetingDetailPath('planning', adminView: true),
      );
      expect(find.byTooltip('Meeting record'), findsNothing);
      await _pump(
        tester,
        location: meetingDetailPath('theirs', adminView: true),
      );
      expect(find.byTooltip('Meeting record'), findsNothing);
    });
  });
}
