import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/meetings/application/meeting_leave_warnings.dart';
import 'package:team_project_manager/features/meetings/application/meeting_permissions.dart';
import 'package:team_project_manager/features/meetings/application/meeting_timing.dart';
import 'package:team_project_manager/features/meetings/application/meeting_validation.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_payloads.dart';
import 'package:team_project_manager/features/meetings/data/meeting_repository.dart';
import 'package:team_project_manager/features/projects/data/project.dart';

import '../support/project_fixtures.dart';

Meeting _meeting({
  String id = 'mt1',
  DateTime? start,
  int minutes = 60,
  String organizer = 'admin',
  List<String> participants = const ['admin', 'member1'],
  Map<String, Rsvp> rsvp = const {},
  MeetingStatus status = MeetingStatus.scheduled,
  int version = 0,
}) {
  final s = start ?? DateTime(2026, 11, 17, 15);
  return Meeting(
    id: id,
    title: 'Sprint review',
    agenda: '',
    projectId: 'abcd1234',
    organizerId: organizer,
    startAt: s,
    endAt: s.add(Duration(minutes: minutes)),
    participantIds: participants,
    rsvp: rsvp,
    status: status,
    scheduleVersion: version,
    createdAt: DateTime(2026, 11, 1),
  );
}

void main() {
  final now = DateTime(2026, 11, 17, 14, 30); // Tue, 17 Nov 2026

  group('timing', () {
    test('past is computed from endAt', () {
      expect(isMeetingPast(_meeting(), now: now), isFalse);
      expect(
        isMeetingPast(_meeting(), now: DateTime(2026, 11, 17, 16)),
        isTrue,
      );
      // In progress still counts as upcoming.
      expect(
        isMeetingPast(_meeting(), now: DateTime(2026, 11, 17, 15, 30)),
        isFalse,
      );
    });

    test('starting soon = starts within the next 60 minutes', () {
      expect(isStartingSoon(_meeting(), now: now), isTrue);
      expect(
        isStartingSoon(_meeting(), now: DateTime(2026, 11, 17, 13, 59)),
        isFalse,
      );
      expect(
        isStartingSoon(_meeting(), now: DateTime(2026, 11, 17, 14)),
        isTrue,
      );
      // Already started.
      expect(
        isStartingSoon(_meeting(), now: DateTime(2026, 11, 17, 15, 1)),
        isFalse,
      );
      expect(
        isStartingSoon(_meeting(status: MeetingStatus.cancelled), now: now),
        isFalse,
      );
    });

    test('today = starts today and not over', () {
      expect(isMeetingToday(_meeting(), now: now), isTrue);
      expect(
        isMeetingToday(_meeting(start: DateTime(2026, 11, 18, 9)), now: now),
        isFalse,
      );
      expect(
        isMeetingToday(_meeting(), now: DateTime(2026, 11, 17, 20)),
        isFalse,
      );
    });

    test('upcoming soonest first, past latest first, next skips cancelled', () {
      final all = [
        _meeting(id: 'later', start: DateTime(2026, 11, 20, 9)),
        _meeting(
          id: 'cancelled',
          start: DateTime(2026, 11, 17, 15),
          status: MeetingStatus.cancelled,
        ),
        _meeting(id: 'soon', start: DateTime(2026, 11, 17, 16)),
        _meeting(id: 'old', start: DateTime(2026, 11, 10, 9)),
        _meeting(id: 'older', start: DateTime(2026, 11, 3, 9)),
      ];
      expect(upcomingMeetings(all, now: now).map((m) => m.id), [
        'cancelled',
        'soon',
        'later',
      ]);
      expect(pastMeetings(all, now: now).map((m) => m.id), ['old', 'older']);
      expect(nextMeeting(all, now: now)?.id, 'soon');
      expect(nextMeeting(const [], now: now), isNull);
    });

    test('meetingsByDay groups by local start day', () {
      final byDay = meetingsByDay([
        _meeting(id: 'b', start: DateTime(2026, 11, 17, 15)),
        _meeting(id: 'a', start: DateTime(2026, 11, 17, 9)),
        _meeting(id: 'c', start: DateTime(2026, 11, 18, 9)),
      ]);
      expect(byDay[DateTime(2026, 11, 17)]!.map((m) => m.id), ['a', 'b']);
      expect(byDay[DateTime(2026, 11, 18)]!.single.id, 'c');
    });

    test('formats', () {
      expect(
        formatMeetingShort(DateTime(2026, 11, 17, 15), now: now),
        'Today 3:00 PM',
      );
      expect(
        formatMeetingShort(DateTime(2026, 11, 18, 9, 5), now: now),
        'Tomorrow 9:05 AM',
      );
      expect(
        formatMeetingShort(DateTime(2026, 11, 20, 0, 15), now: now),
        'Fri, 20 Nov 12:15 AM',
      );
    });
  });

  group('validation', () {
    test('title', () {
      expect(validateMeetingTitle('  '), 'Enter a title');
      expect(validateMeetingTitle('x' * 101), isNotNull);
      expect(validateMeetingTitle('Standup'), isNull);
    });

    test('participants', () {
      expect(
        validateMeetingParticipants(const []),
        'Select at least one participant',
      );
      expect(validateMeetingParticipants(const ['a']), isNull);
      // An edit that keeps an older organizer-only list.
      expect(validateMeetingParticipants(const [], requireOne: false), isNull);
      expect(
        validateMeetingParticipants(List.generate(50, (i) => 'u$i')),
        isNotNull,
      );
    });

    test('link', () {
      expect(validateMeetingLink(''), isNull);
      expect(validateMeetingLink('https://meet.example.com/abc'), isNull);
      expect(validateMeetingLink('http://x.io'), isNull);
      for (final bad in [
        'meet.example.com',
        'ftp://x.io',
        'https://',
        'https://a b.com',
        'https://${'x' * 300}',
      ]) {
        expect(validateMeetingLink(bad), isNotNull, reason: bad);
      }
    });

    test('combineDateAndTime', () {
      expect(
        combineDateAndTime(DateTime(2026, 11, 17), (hour: 15, minute: 30)),
        DateTime(2026, 11, 17, 15, 30),
      );
      expect(combineDateAndTime(null, (hour: 1, minute: 0)), isNull);
    });
  });

  group('permissions', () {
    final m = _meeting(participants: const ['admin', 'member1']);

    test('organizer edits and cancels, but does not RSVP', () {
      final p = MeetingPermissions(m, 'admin', now: now);
      expect(p.canEdit, isTrue);
      expect(p.canCancel, isTrue);
      expect(p.canRsvp, isFalse);
    });

    test('participant only RSVPs', () {
      final p = MeetingPermissions(m, 'member1', now: now);
      expect(p.canRsvp, isTrue);
      expect(p.canEdit, isFalse);
      expect(p.canCancel, isFalse);
    });

    test('a non-participant can do nothing', () {
      final p = MeetingPermissions(m, 'member2', now: now);
      expect(p.canRsvp || p.canEdit || p.canCancel, isFalse);
    });

    test('cancelled and past meetings are read-only', () {
      for (final p in [
        MeetingPermissions(
          _meeting(status: MeetingStatus.cancelled),
          'admin',
          now: now,
        ),
        MeetingPermissions(m, 'admin', now: DateTime(2026, 11, 18)),
        MeetingPermissions(m, 'member1', now: DateTime(2026, 11, 18)),
      ]) {
        expect(p.isReadOnly, isTrue);
        expect(p.canEdit || p.canCancel || p.canRsvp, isFalse);
      }
    });

    test('scheduling needs a leader of an active project', () {
      final project = testProject();
      expect(canScheduleIn(project, 'admin'), isTrue);
      expect(canScheduleIn(project, 'member1'), isFalse);
      expect(
        canScheduleIn(testProject(status: ProjectStatus.archived), 'admin'),
        isFalse,
      );
      // Role comes from the project, not the default role.
      expect(
        canScheduleIn(
          testProject(
            members: {'owner': UserRole.leader, 'admin': UserRole.member},
            createdBy: 'owner',
          ),
          'admin',
        ),
        isFalse,
      );
    });
  });

  group('fixed duration', () {
    test('meetingDuration is 60 minutes', () {
      expect(meetingDuration, const Duration(minutes: 60));
    });

    test('a new meeting ends 60 minutes after it starts', () {
      expect(
        meetingEndFor(DateTime(2026, 11, 17, 15)),
        DateTime(2026, 11, 17, 16),
      );
    });

    test(
      'an edit that keeps the start keeps its end (other durations stay)',
      () {
        final m = _meeting(minutes: 15);
        expect(meetingEndFor(m.startAt, existing: m), m.endAt);
      },
    );

    test('an edit that moves the start moves the end to start + 60', () {
      final m = _meeting(minutes: 15);
      expect(
        meetingEndFor(DateTime(2026, 11, 18, 9), existing: m),
        DateTime(2026, 11, 18, 10),
      );
    });

    test('start-only format', () {
      expect(
        formatMeetingStart(DateTime(2026, 11, 17, 15)),
        'Tue, 17 Nov · 3:00 PM',
      );
    });
  });

  group('edits', () {
    final current = _meeting(
      participants: const ['admin', 'member1', 'member2'],
      rsvp: const {'member1': Rsvp.yes, 'member2': Rsvp.no},
      version: 3,
    );

    test('a reschedule raises scheduleVersion by exactly 1', () {
      final edit = meetingEditChange(
        current,
        MeetingDraft(
          title: 'x',
          projectId: 'abcd1234',
          startAt: DateTime(2026, 11, 18, 15),
          endAt: DateTime(2026, 11, 18, 16),
          participantIds: const ['member1', 'member2'],
        ),
      );
      expect(edit.rescheduled, isTrue);
      expect(edit.scheduleVersion, 4);
    });

    test('other edits keep the version; removed people lose their reply', () {
      final edit = meetingEditChange(
        current,
        MeetingDraft(
          title: 'Renamed',
          projectId: 'abcd1234',
          startAt: current.startAt,
          endAt: current.endAt,
          participantIds: const ['member1'],
        ),
      );
      expect(edit.rescheduled, isFalse);
      expect(edit.scheduleVersion, 3);
      expect(edit.participantIds, ['admin', 'member1']);
      expect(edit.rsvp, {'member1': 'yes'});
    });
  });

  group('notices', () {
    test('ids are fixed per cause, version and recipient', () {
      expect(
        meetingScheduledNotificationId('mt1', 'u1'),
        'meeting_scheduled_mt1_u1',
      );
      expect(
        meetingUpdatedNotificationId('mt1', 2, 'u1'),
        'meeting_updated_mt1_2_u1',
      );
      expect(
        meetingCancelledNotificationId('mt1', 'u1'),
        'meeting_cancelled_mt1_u1',
      );
    });

    test('everyone but the organizer is notified', () {
      expect(meetingRecipients(['admin', 'm1', 'm1', 'm2'], 'admin'), [
        'm1',
        'm2',
      ]);
    });

    test('messages', () {
      Map<String, dynamic> n(String type) => meetingNotification(
        type: type,
        recipient: 'm1',
        organizerUid: 'admin',
        organizerName: 'Tariq Khan',
        meetingTitle: 'Sprint review',
        projectId: 'p1',
        meetingId: 'mt1',
        detail: 'Tue, 17 Nov · 3:00 – 4:00 PM',
      );
      expect(
        n(meetingScheduledType)['message'],
        'Tariq Khan scheduled Sprint review',
      );
      expect(n(meetingUpdatedType)['message'], 'Sprint review was rescheduled');
      expect(n(meetingCancelledType)['message'], 'Sprint review was cancelled');
      expect(n(meetingUpdatedType), containsPair('meetingId', 'mt1'));
      expect(n(meetingUpdatedType), containsPair('read', false));
      expect(n(meetingUpdatedType).containsKey('taskId'), isFalse);
    });
  });

  group('on-leave warning', () {
    final leave = [
      LeaveDays(
        id: 'l1',
        userId: 'member1',
        fromDate: DateTime(2026, 11, 16),
        toDate: DateTime(2026, 11, 18),
      ),
      LeaveDays(
        id: 'l2',
        userId: 'member3',
        fromDate: DateTime(2026, 11, 17),
        toDate: DateTime(2026, 11, 17),
      ),
    ];

    test('only selected people on leave that day', () {
      expect(
        participantsOnLeave(
          ['member1', 'member2'],
          leave,
          DateTime(2026, 11, 17),
        ),
        ['member1'],
      );
      expect(
        participantsOnLeave(['member1'], leave, DateTime(2026, 11, 19)),
        isEmpty,
      );
    });

    test('messages', () {
      expect(onLeaveWarning(const []), isNull);
      expect(
        onLeaveWarning(const ['Ayesha Noor']),
        'Ayesha Noor is on leave on this day',
      );
      expect(
        onLeaveWarning(const ['A', 'B', 'C', 'D']),
        'A, B and 2 others are on leave on this day',
      );
    });
  });
}
