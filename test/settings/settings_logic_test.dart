import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/leave/application/monthly_leave.dart';
import 'package:team_project_manager/features/leave/data/leave_request.dart';
import 'package:team_project_manager/features/leave/data/leave_type.dart';
import 'package:team_project_manager/features/meetings/application/meeting_records_providers.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/meetings/data/meeting_record.dart';
import 'package:team_project_manager/features/profile/presentation/change_password_screen.dart';

import '../meetings/meeting_test_harness.dart';

LeaveRequest leave(
  String id,
  DateTime from,
  DateTime to, {
  String userId = 'member1',
  LeaveStatus status = LeaveStatus.approved,
  bool halfDay = false,
}) => LeaveRequest(
  id: id,
  userId: userId,
  type: LeaveType.casual,
  fromDate: from,
  toDate: to,
  halfDay: halfDay,
  reason: '',
  workingDays: 1,
  status: status,
  approverIds: const ['admin'],
  createdAt: DateTime(2026, 10, 1),
);

void main() {
  final nov = DateTime(2026, 11);

  group('daysInMonth (working days, clipped to the month)', () {
    test('a range inside the month, weekends not counted', () {
      // Fri 6 – Tue 10 Nov 2026: Fri, Mon, Tue = 3.
      expect(
        daysInMonth(
          leave('a', DateTime(2026, 11, 6), DateTime(2026, 11, 10)),
          nov,
        ),
        3,
      );
    });

    test('clipped at the start and at the end of the month', () {
      // Wed 28 Oct – Tue 3 Nov: Nov part = Mon 2, Tue 3.
      expect(
        daysInMonth(
          leave('a', DateTime(2026, 10, 28), DateTime(2026, 11, 3)),
          nov,
        ),
        2,
      );
      // Fri 27 Nov – Wed 2 Dec: Nov part = Fri 27, Mon 30.
      expect(
        daysInMonth(
          leave('a', DateTime(2026, 11, 27), DateTime(2026, 12, 2)),
          nov,
        ),
        2,
      );
    });

    test('a range spanning two months counts in each separately', () {
      final r = leave('a', DateTime(2026, 11, 30), DateTime(2026, 12, 1));
      expect(daysInMonth(r, nov), 1); // Mon 30
      expect(daysInMonth(r, DateTime(2026, 12)), 1); // Tue 1
      expect(daysInMonth(r, DateTime(2026, 10)), 0);
    });

    test('holidays are not counted; a half day is 0.5', () {
      final r = leave('a', DateTime(2026, 11, 9), DateTime(2026, 11, 11));
      expect(daysInMonth(r, nov, holidays: {DateTime(2026, 11, 10)}), 2);
      expect(
        daysInMonth(
          leave(
            'h',
            DateTime(2026, 11, 12),
            DateTime(2026, 11, 12),
            halfDay: true,
          ),
          nov,
        ),
        0.5,
      );
    });

    test('a weekend-only leave has 0 working days', () {
      expect(
        daysInMonth(
          leave('w', DateTime(2026, 11, 7), DateTime(2026, 11, 8)),
          nov,
        ),
        0,
      );
    });
  });

  group('summarizeMonth', () {
    final requests = [
      leave('a1', DateTime(2026, 11, 2), DateTime(2026, 11, 4)), // 3 approved
      leave(
        'a2',
        DateTime(2026, 10, 30),
        DateTime(2026, 11, 2),
        userId: 'member2',
      ), // 1 in Nov
      leave(
        'p1',
        DateTime(2026, 11, 16),
        DateTime(2026, 11, 16),
        status: LeaveStatus.pending,
      ),
      leave(
        'r1',
        DateTime(2026, 11, 18),
        DateTime(2026, 11, 19),
        status: LeaveStatus.rejected,
      ),
      leave('oct', DateTime(2026, 10, 5), DateTime(2026, 10, 6)), // not in Nov
    ];

    test(
      'counts per status and approved days (rejected / pending excluded)',
      () {
        final s = summarizeMonth(requests, nov);
        expect(s.total, 4);
        expect(s.approved, 2);
        expect(s.pending, 1);
        expect(s.rejected, 1);
        expect(s.approvedDays, 4);
      },
    );

    test('per person: most approved days first, with their entries', () {
      final s = summarizeMonth(requests, nov);
      expect(s.people.map((p) => p.uid), ['member1', 'member2']);
      final mo = s.people.first;
      expect(mo.approvedDays, 3);
      expect(mo.entries.map((e) => e.id), ['a1', 'p1', 'r1']);
      expect(mo.count(LeaveStatus.pending), 1);
      expect(s.people.last.approvedDays, 1);
    });

    test('an empty month', () {
      final s = summarizeMonth(requests, DateTime(2026, 9));
      expect(s.total, 0);
      expect(s.approvedDays, 0);
      expect(s.people, isEmpty);
    });
  });

  test('month helpers', () {
    expect(monthStart(DateTime(2026, 11, 17, 9)), DateTime(2026, 11));
    expect(monthEnd(DateTime(2026, 2, 3)), DateTime(2026, 2, 28));
    expect(monthEnd(DateTime(2026, 12, 3)), DateTime(2026, 12, 31));
  });

  group('change password errors', () {
    test('wrong current password goes under that field', () {
      for (final code in ['wrong-password', 'invalid-credential']) {
        final e = changePasswordError(code);
        expect(e.field, PasswordField.current);
        expect(e.message, 'Your current password is incorrect.');
      }
    });

    test('weak, recent login, network, too many, other', () {
      expect(changePasswordError('weak-password').field, PasswordField.next);
      expect(
        changePasswordError('requires-recent-login').message,
        'For security, sign in again and retry.',
      );
      expect(
        changePasswordError('network-request-failed').message,
        'No connection. Try again.',
      );
      expect(
        changePasswordError('too-many-requests').message,
        'Too many attempts. Try again later.',
      );
      expect(changePasswordError('x').field, PasswordField.form);
    });
  });

  group('meeting records', () {
    test('first save writes the full record; later saves only the edits', () {
      expect(
        meetingRecordWrite(
          meetingId: 'm1',
          me: 'admin',
          transcript: 'T',
          notes: 'N',
          exists: false,
          now: 'NOW',
        ),
        {
          'meetingId': 'm1',
          'organizerId': 'admin',
          'createdAt': 'NOW',
          'transcript': 'T',
          'notes': 'N',
          'updatedAt': 'NOW',
        },
      );
      expect(
        meetingRecordWrite(
          meetingId: 'm1',
          me: 'admin',
          transcript: 'T2',
          notes: '',
          exists: true,
          now: 'NOW',
        ),
        {'transcript': 'T2', 'notes': '', 'updatedAt': 'NOW'},
      );
      // Live-transcription leftovers are deleted on update (repository).
      expect(MeetingRecord.legacyFields, ['source', 'languages']);
    });

    test('limits: 200,000 / 2,000', () {
      expect(validateRecord(transcript: 'x' * 200000, notes: ''), isNull);
      expect(validateRecord(transcript: 'x' * 200001, notes: ''), isNotNull);
      expect(validateRecord(transcript: '', notes: 'n' * 2001), isNotNull);
    });

    test('a record can be added once the meeting ended (not if cancelled)', () {
      final now = meetingTestNow;
      final past = testMeeting(start: now.subtract(const Duration(hours: 3)));
      final soon = testMeeting(start: now.add(const Duration(hours: 3)));
      final cancelled = testMeeting(
        start: now.add(const Duration(hours: 3)),
        status: MeetingStatus.cancelled,
      );
      expect(canAddRecord(past, now: now), isTrue);
      expect(canAddRecord(soon, now: now), isFalse);
      // Cancel = delete: an old cancelled doc that hasn't ended gets none.
      expect(canAddRecord(cancelled, now: now), isFalse);
    });

    test('search by title', () {
      final list = [
        testMeeting(id: 'a', title: 'Sprint review'),
        testMeeting(id: 'b', title: 'Design sync'),
      ];
      expect(searchMeetings(list, 'SPRINT').map((m) => m.id), ['a']);
      expect(searchMeetings(list, '  '), list);
    });
  });
}
