import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/meetings/data/meeting.dart';

void main() {
  group('enums', () {
    test('status values and strict parsing', () {
      expect(MeetingStatus.fromValue('scheduled'), MeetingStatus.scheduled);
      expect(MeetingStatus.fromValue('cancelled'), MeetingStatus.cancelled);
      expect(() => MeetingStatus.fromValue('past'), throwsFormatException);
      expect(() => MeetingStatus.fromValue(null), throwsFormatException);
    });

    test('rsvp values and labels', () {
      expect(Rsvp.yes.value, 'yes');
      expect(Rsvp.yes.label, 'Accepted');
      expect(Rsvp.no.label, 'Declined');
      expect(Rsvp.tryParse('maybe'), isNull);
    });
  });

  group('MeetingDraft.toMap', () {
    final draft = MeetingDraft(
      title: '  Sprint review ',
      agenda: ' Demo ',
      projectId: 'p1',
      startAt: DateTime(2026, 11, 20, 15),
      endAt: DateTime(2026, 11, 20, 16),
      link: ' https://meet.example.com/x ',
      location: '',
      participantIds: const ['m1', 'lead', 'm1'],
    );

    test('trims, stores timestamps, adds the organizer once', () {
      final map = draft.toMap(organizerUid: 'lead');
      expect(map['title'], 'Sprint review');
      expect(map['agenda'], 'Demo');
      expect(map['link'], 'https://meet.example.com/x');
      expect(map.containsKey('location'), isFalse);
      expect(map['participantIds'], ['lead', 'm1']);
      expect(
        (map['startAt'] as Timestamp).toDate(),
        DateTime(2026, 11, 20, 15),
      );
    });

    test('an update deletes an emptied optional field', () {
      final map = draft.toMap(organizerUid: 'lead', forUpdate: true);
      expect(map['location'], FieldValue.delete());
    });
  });

  test('fromMap round-trip, skipping bad rsvp values', () {
    final m = Meeting.fromMap('mt1', {
      'title': 'Sprint review',
      'projectId': 'p1',
      'organizerId': 'lead',
      'startAt': Timestamp.fromDate(DateTime(2026, 11, 20, 15)),
      'endAt': Timestamp.fromDate(DateTime(2026, 11, 20, 16)),
      'participantIds': ['lead', 'm1', 3],
      'rsvp': {'m1': 'yes', 'm2': 'maybe'},
      'status': 'scheduled',
      'scheduleVersion': 2,
      'link': '',
    });
    expect(m.participantIds, ['lead', 'm1']);
    expect(m.rsvp, {'m1': Rsvp.yes});
    expect(m.rsvpOf('m3'), isNull);
    expect(m.scheduleVersion, 2);
    expect(m.link, isNull);
    expect(m.agenda, '');
    expect(m.isOrganizer('lead'), isTrue);
    expect(m.draft.participantIds, ['lead', 'm1']);
  });

  test('fromMap rejects an unknown status', () {
    expect(
      () => Meeting.fromMap('x', {'status': 'done'}),
      throwsFormatException,
    );
  });
}
