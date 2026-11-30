import 'package:team_project_manager/dev_preview/fakes/preview_meeting_repository.dart';
import 'package:team_project_manager/features/meetings/data/meeting.dart';
import 'package:team_project_manager/features/projects/data/project.dart';

/// An in-memory meetings repository for widget tests: the dev preview's
/// fake, which refuses what the Firestore rules refuse. With no arguments
/// it has no meetings (for screens that only show a meetings entry).
PreviewMeetingRepository fakeMeetings({
  Iterable<Meeting> meetings = const [],
  Iterable<Project> projects = const [],
  String? uid,
}) {
  final byId = {for (final p in projects) p.id: p};
  return PreviewMeetingRepository(
    projectOf: (id) => byId[id],
    currentUid: () => uid,
    meetings: meetings,
  );
}
