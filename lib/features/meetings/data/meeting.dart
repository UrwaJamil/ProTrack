import 'package:cloud_firestore/cloud_firestore.dart';

const meetingTitleMaxLength = 100;
const meetingAgendaMaxLength = 1000;
const meetingLinkMaxLength = 300;
const meetingLocationMaxLength = 100;
const meetingMaxParticipants = 50;

/// `meetings/{mid}.status`. "Past" is computed on read from `endAt`, never
/// stored.
enum MeetingStatus {
  scheduled('scheduled'),
  cancelled('cancelled');

  const MeetingStatus(this.value);

  /// The exact string stored in Firestore.
  final String value;

  static MeetingStatus fromValue(String? value) =>
      MeetingStatus.values.firstWhere(
        (s) => s.value == value,
        orElse: () => throw FormatException('Unknown meeting status: "$value"'),
      );
}

/// A participant's reply in `rsvp{uid: "yes" | "no"}`. A missing key means
/// no reply yet.
enum Rsvp {
  yes('yes', 'Accepted'),
  no('no', 'Declined');

  const Rsvp(this.value, this.label);

  /// The exact string stored in Firestore.
  final String value;

  /// What the UI shows.
  final String label;

  static Rsvp? tryParse(Object? value) {
    for (final r in values) {
      if (r.value == value) return r;
    }
    return null;
  }
}

/// `meetings/{mid}` (Phase 13). Times are stored as UTC timestamps and
/// shown in local time. The organizer is always one of [participantIds].
class Meeting {
  const Meeting({
    required this.id,
    required this.title,
    required this.agenda,
    required this.projectId,
    required this.organizerId,
    required this.startAt,
    required this.endAt,
    required this.participantIds,
    required this.rsvp,
    required this.status,
    required this.scheduleVersion,
    required this.createdAt,
    this.link,
    this.location,
    this.inApp = false,
    this.startedAt,
  });

  final String id;
  final String title;

  /// Empty when there's none.
  final String agenda;
  final String projectId;
  final String organizerId;
  final DateTime startAt;
  final DateTime endAt;
  final String? link;
  final String? location;
  final List<String> participantIds;
  final Map<String, Rsvp> rsvp;
  final MeetingStatus status;

  /// Raised by exactly 1 in each write that changes [startAt] or [endAt];
  /// makes "rescheduled" notification ids unique per reschedule.
  final int scheduleVersion;
  final DateTime createdAt;

  /// An in-app video meeting (LiveKit room = this meeting's id) rather
  /// than one with an optional external [link]. Set only at create; older
  /// meetings without the field are external.
  final bool inApp;

  /// When the host first joined the in-app call (set once); null before.
  final DateTime? startedAt;

  bool get isCancelled => status == MeetingStatus.cancelled;

  bool isOrganizer(String uid) => organizerId == uid;

  bool isParticipant(String uid) => participantIds.contains(uid);

  /// [uid]'s reply; `null` = no reply yet.
  Rsvp? rsvpOf(String uid) => rsvp[uid];

  /// This meeting's editable fields, e.g. to prefill the edit form.
  MeetingDraft get draft => MeetingDraft(
    title: title,
    agenda: agenda,
    projectId: projectId,
    startAt: startAt,
    endAt: endAt,
    link: link ?? '',
    location: location ?? '',
    participantIds: participantIds,
    inApp: inApp,
  );

  /// A copy with [startedAt] set (the host's first join).
  Meeting copyWith({
    MeetingStatus? status,
    Map<String, Rsvp>? rsvp,
    DateTime? startedAt,
  }) => Meeting(
    id: id,
    title: title,
    agenda: agenda,
    projectId: projectId,
    organizerId: organizerId,
    startAt: startAt,
    endAt: endAt,
    link: link,
    location: location,
    participantIds: participantIds,
    rsvp: rsvp ?? this.rsvp,
    status: status ?? this.status,
    scheduleVersion: scheduleVersion,
    createdAt: createdAt,
    inApp: inApp,
    startedAt: startedAt ?? this.startedAt,
  );

  /// Throws [FormatException] for an unknown status (rules prevent it; the
  /// repository skips such docs).
  factory Meeting.fromMap(String id, Map<String, dynamic> map) {
    final rawRsvp = map['rsvp'] as Map<String, dynamic>? ?? const {};
    return Meeting(
      id: id,
      title: map['title'] as String? ?? '',
      agenda: map['agenda'] as String? ?? '',
      projectId: map['projectId'] as String? ?? '',
      organizerId: map['organizerId'] as String? ?? '',
      startAt: _date(map['startAt']),
      endAt: _date(map['endAt']),
      link: _optional(map['link']),
      location: _optional(map['location']),
      participantIds: [
        for (final uid in map['participantIds'] as List<dynamic>? ?? const [])
          if (uid is String) uid,
      ],
      rsvp: {for (final e in rawRsvp.entries) e.key: ?Rsvp.tryParse(e.value)},
      status: MeetingStatus.fromValue(map['status'] as String?),
      scheduleVersion: (map['scheduleVersion'] as num?)?.toInt() ?? 0,
      // Null while a just-written server timestamp is pending.
      createdAt: _date(map['createdAt'], fallback: DateTime.now()),
      // Missing on meetings created before in-app meetings existed.
      inApp: map['inApp'] == true,
      startedAt: map['startedAt'] == null ? null : _date(map['startedAt']),
    );
  }

  static String? _optional(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static DateTime _date(Object? value, {DateTime? fallback}) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return fallback ?? DateTime.fromMillisecondsSinceEpoch(0);
  }
}

/// The fields the organizer sets when scheduling or editing. `organizerId`,
/// `status`, `rsvp`, `scheduleVersion` and the timestamps are added by the
/// repository.
class MeetingDraft {
  const MeetingDraft({
    required this.title,
    required this.projectId,
    required this.startAt,
    required this.endAt,
    required this.participantIds,
    this.agenda = '',
    this.link = '',
    this.location = '',
    this.inApp = false,
  });

  final String title;
  final String agenda;
  final String projectId;
  final DateTime startAt;
  final DateTime endAt;

  /// Empty = none (the field is left out of the doc).
  final String link;
  final String location;
  final List<String> participantIds;

  /// "In ProTrack" (a LiveKit call) vs "External link". Written only on
  /// create (the rules make it immutable); an in-app meeting has no link.
  final bool inApp;

  /// The link to store: none for in-app meetings.
  String get effectiveLink => inApp ? '' : link.trim();

  /// [participantIds] with [organizerUid] added first if missing, without
  /// duplicates.
  List<String> participantsWith(String organizerUid) => [
    organizerUid,
    ...{...participantIds}.where((id) => id != organizerUid),
  ];

  /// Whether this draft's time differs from [start] – [end].
  bool timeDiffers(DateTime start, DateTime end) =>
      !start.isAtSameMomentAs(startAt) || !end.isAtSameMomentAs(endAt);

  /// The editable fields for a write. [forUpdate] deletes an emptied link
  /// or location instead of leaving it out, and never writes `inApp`
  /// (fixed at create).
  Map<String, dynamic> toMap({
    required String organizerUid,
    bool forUpdate = false,
  }) {
    final trimmedLink = effectiveLink;
    final trimmedLocation = location.trim();
    return {
      'title': title.trim(),
      'agenda': agenda.trim(),
      'projectId': projectId,
      'startAt': Timestamp.fromDate(startAt.toUtc()),
      'endAt': Timestamp.fromDate(endAt.toUtc()),
      'participantIds': participantsWith(organizerUid),
      if (!forUpdate) 'inApp': inApp,
      if (trimmedLink.isNotEmpty)
        'link': trimmedLink
      else if (forUpdate)
        'link': FieldValue.delete(),
      if (trimmedLocation.isNotEmpty)
        'location': trimmedLocation
      else if (forUpdate)
        'location': FieldValue.delete(),
    };
  }
}
