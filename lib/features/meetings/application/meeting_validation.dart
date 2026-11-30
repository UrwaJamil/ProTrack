import '../data/meeting.dart';

/// The same rules Firestore enforces, as form validators (null = valid).

String? validateMeetingTitle(String? value) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return 'Enter a title';
  if (t.length > meetingTitleMaxLength) {
    return 'Keep the title under $meetingTitleMaxLength characters';
  }
  return null;
}

/// At least one person besides the organizer (who is always added and
/// doesn't count), and no more than [meetingMaxParticipants] in total.
/// [requireOne] is false only for an edit that leaves the list as stored:
/// the rules check the minimum when `participantIds` changes, so an older
/// meeting without invitees stays editable.
String? validateMeetingParticipants(
  List<String> selected, {
  bool requireOne = true,
}) {
  if (requireOne && selected.isEmpty) return 'Select at least one participant';
  if (selected.length + 1 > meetingMaxParticipants) {
    return 'A meeting can have at most $meetingMaxParticipants participants';
  }
  return null;
}

final _linkPattern = RegExp(r'^https?://\S+$');

/// Optional; when given, an http(s) URL of at most 300 characters.
String? validateMeetingLink(String? value) {
  final t = value?.trim() ?? '';
  if (t.isEmpty) return null;
  if (t.length > meetingLinkMaxLength) {
    return 'Keep the link under $meetingLinkMaxLength characters';
  }
  if (!_linkPattern.hasMatch(t)) {
    return 'Links start with http:// or https://';
  }
  return null;
}

/// A date (local midnight) plus a time of day, in local time.
DateTime? combineDateAndTime(DateTime? day, ({int hour, int minute})? time) {
  if (day == null || time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}
