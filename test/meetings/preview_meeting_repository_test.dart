import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/dev_preview/fakes/preview_notification_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/projects/data/project.dart';

import '../support/project_fixtures.dart';

/// The preview fake must refuse what the real rules refuse, so screens
/// can't look fine in the preview and fail against Firestore.
void main() {
  late String? me;
  late PreviewNotificationRepository sink;
  late PreviewMeetingRepository repo;
  final projects = {
    'abcd1234': testProject(),
    'arch': testProject(id: 'arch', status: ProjectStatus.archived),
  };

  MeetingDraft draft({
    List<String> participants = const ['member1'],
    String projectId = 'abcd1234',
    DateTime? start,
    DateTime? end,
    String link = '',
    String title = 'Sprint review',
  }) => MeetingDraft(
    title: title,
    projectId: projectId,
    startAt: start ?? DateTime(2026, 11, 20, 15),
    endAt: end ?? DateTime(2026, 11, 20, 16),
    link: link,
    participantIds: participants,
  );

  Future<String> schedule([MeetingDraft? d]) => repo.schedule(
    d ?? draft(),
    organizerUid: me!,
    organizerName: 'Ada Admin',
    detail: 'when',
  );

  setUp(() {
    me = 'admin';
    sink = PreviewNotificationRepository();
    repo = PreviewMeetingRepository(
      projectOf: (id) => projects[id],
      currentUid: () => me,
      sink: sink,
      // Before the meetings below start (cancel = delete needs that).
      now: () => DateTime(2026, 11, 17, 14, 30),
    );
  });

  test(
    'a leader schedules; participants but the organizer are notified',
    () async {
      final id = await schedule();
      expect(repo.meetings[id]!.participantIds, ['admin', 'member1']);
      expect(sink.docs.keys, ['meeting_scheduled_${id}_member1']);
    },
  );

  test('refuses what the rules refuse on create', () async {
    me = 'member1';
    await expectLater(schedule(), throwsA(isA<PreviewPermissionDenied>()));
    me = 'admin';
    for (final bad in [
      draft(projectId: 'arch'),
      draft(participants: const ['outsider']),
      // Only the organizer: someone else must be invited.
      draft(participants: const []),
      draft(participants: const ['admin']),
      draft(end: DateTime(2026, 11, 20, 15)),
      draft(link: 'meet.example.com'),
      draft(title: ' '),
    ]) {
      await expectLater(schedule(bad), throwsA(isA<PreviewPermissionDenied>()));
    }
    expect(repo.meetings, isEmpty);
    expect(sink.docs, isEmpty);
  });

  test('only your own RSVP, only as a participant', () async {
    final id = await schedule();
    me = 'member1';
    await repo.setRsvp(id, 'member1', Rsvp.yes);
    expect(repo.meetings[id]!.rsvpOf('member1'), Rsvp.yes);
    await expectLater(
      repo.setRsvp(id, 'admin', Rsvp.no),
      throwsA(isA<PreviewPermissionDenied>()),
    );
    me = 'member2';
    await expectLater(
      repo.setRsvp(id, 'member2', Rsvp.yes),
      throwsA(isA<PreviewPermissionDenied>()),
    );
  });

  test(
    'only the organizer edits; a reschedule notifies once per version',
    () async {
      final id = await schedule();
      me = 'member1';
      await expectLater(
        repo.update(
          id,
          draft(title: 'Mine'),
          organizerName: '',
          detail: '',
        ),
        throwsA(isA<PreviewPermissionDenied>()),
      );
      me = 'admin';
      // Title only: no notice.
      expect(
        await repo.update(
          id,
          draft(title: 'New'),
          organizerName: '',
          detail: '',
        ),
        isFalse,
      );
      final moved = draft(
        start: DateTime(2026, 11, 21, 15),
        end: DateTime(2026, 11, 21, 16),
      );
      expect(
        await repo.update(id, moved, organizerName: '', detail: ''),
        isTrue,
      );
      expect(repo.meetings[id]!.scheduleVersion, 1);
      final again = draft(
        start: DateTime(2026, 11, 22, 15),
        end: DateTime(2026, 11, 22, 16),
      );
      await repo.update(id, again, organizerName: '', detail: '');
      expect(
        sink.docs.keys,
        containsAll([
          'meeting_updated_${id}_1_member1',
          'meeting_updated_${id}_2_member1',
        ]),
      );
    },
  );

  test('the project is fixed; cancel deletes the meeting', () async {
    final id = await schedule();
    await expectLater(
      repo.update(
        id,
        draft(projectId: 'arch'),
        organizerName: '',
        detail: '',
      ),
      throwsA(isA<PreviewPermissionDenied>()),
    );
    await repo.cancel(id, organizerName: 'Ada Admin', detail: 'when');
    // Gone, not kept as "cancelled".
    expect(repo.meetings.containsKey(id), isFalse);
    expect(await repo.watchMine('admin').first, isEmpty);
    final notice = sink.docs['meeting_cancelled_${id}_member1']!;
    // Self-contained: renders without the meeting doc.
    expect(notice['meetingTitle'], 'Sprint review');
    expect(notice['meetingStartAt'], isNotNull);
    await expectLater(
      repo.update(id, draft(), organizerName: '', detail: ''),
      throwsA(isA<MeetingClosedException>()),
    );
    me = 'member1';
    await expectLater(
      repo.setRsvp(id, 'member1', Rsvp.yes),
      throwsA(isA<MeetingClosedException>()),
    );
  });

  test('only the organizer cancels, and only before the start', () async {
    final id = await schedule();
    me = 'member1';
    await expectLater(
      repo.cancel(id, organizerName: '', detail: ''),
      throwsA(isA<PreviewPermissionDenied>()),
    );
    me = 'admin';
    final started = PreviewMeetingRepository(
      projectOf: (id) => projects[id],
      currentUid: () => me,
      // 15:10 on the day: the 15:00 meeting has started.
      now: () => DateTime(2026, 11, 20, 15, 10),
      meetings: [repo.meetings[id]!],
    );
    await expectLater(
      started.cancel(id, organizerName: '', detail: ''),
      throwsA(
        anyOf(isA<MeetingStartedException>(), isA<PreviewPermissionDenied>()),
      ),
    );
    expect(started.meetings.containsKey(id), isTrue);
  });

  test('an edit may keep, but not create, an organizer-only list', () async {
    final id = await schedule();
    await expectLater(
      repo.update(
        id,
        draft(participants: const []),
        organizerName: '',
        detail: '',
      ),
      throwsA(isA<PreviewPermissionDenied>()),
    );
    // An older meeting with just the organizer can still be edited.
    final solo = PreviewMeetingRepository(
      projectOf: (id) => projects[id],
      currentUid: () => me,
      meetings: [
        Meeting(
          id: 'solo',
          title: 'Old',
          agenda: '',
          projectId: 'abcd1234',
          organizerId: 'admin',
          startAt: DateTime(2026, 11, 20, 15),
          endAt: DateTime(2026, 11, 20, 16),
          participantIds: const ['admin'],
          rsvp: const {},
          status: MeetingStatus.scheduled,
          scheduleVersion: 0,
          createdAt: DateTime(2026, 11, 1),
        ),
      ],
    );
    await solo.update(
      'solo',
      draft(participants: const [], title: 'Renamed'),
      organizerName: '',
      detail: '',
    );
    expect(solo.meetings['solo']!.title, 'Renamed');
  });

  test('scheduled, rescheduled and cancelled notices never go to the '
      'organizer', () async {
    final id = await schedule();
    await repo.update(
      id,
      draft(start: DateTime(2026, 11, 21, 15), end: DateTime(2026, 11, 21, 16)),
      organizerName: '',
      detail: '',
    );
    await repo.cancel(id, organizerName: '', detail: '');
    expect(sink.docs.keys, [
      'meeting_scheduled_${id}_member1',
      'meeting_updated_${id}_1_member1',
      'meeting_cancelled_${id}_member1',
    ]);
    expect(sink.docs.values.map((d) => d['userId']), everyElement('member1'));
  });

  test('non-participants cannot read a meeting', () async {
    final id = await schedule();
    me = 'member2';
    await expectLater(
      repo.watchMeeting(id).first,
      throwsA(isA<PreviewPermissionDenied>()),
    );
    expect(await repo.watchMine('member2').first, isEmpty);
  });
}
