import '../../auth/data/app_user.dart';
import '../../chat/data/conversation.dart';
import '../../meetings/application/meeting_timing.dart';
import '../../meetings/data/meeting.dart';
import '../../projects/data/project.dart';
import '../../tasks/application/task_filters.dart';
import '../../team/application/team_providers.dart';
import 'search_engine.dart';

/// Builds the searchable rows from data the app already loaded (pure:
/// no providers), and the quick-search presets.

/// Title = name, then the short code (PRJ-XXXX) and description.
List<SearchCandidate<Project>> projectCandidates(Iterable<Project> projects) =>
    [
      for (final p in projects)
        SearchCandidate(
          kind: SearchKind.projects,
          id: p.id,
          item: p,
          fields: [p.name, p.shortId, p.description],
          recency: p.createdAt,
        ),
    ];

/// Title, description, the project's name and the assignees' names.
List<SearchCandidate<TeamTask>> taskCandidates(
  Iterable<TeamTask> tasks,
  Map<String, AppUser> people,
) => [
  for (final t in tasks)
    SearchCandidate(
      kind: SearchKind.tasks,
      id: '${t.project.id}/${t.task.id}',
      item: t,
      fields: [
        t.task.title,
        t.task.description,
        t.project.name,
        for (final uid in t.task.assignedTo) ?people[uid]?.name,
      ],
      recency: t.task.createdAt,
    ),
];

/// A meeting with the name of its project (if I can read it).
typedef MeetingRow = ({Meeting meeting, String? projectName});

/// Title, agenda, the project's and the organizer's names.
List<SearchCandidate<MeetingRow>> meetingCandidates(
  Iterable<Meeting> meetings,
  Map<String, Project> projects,
  Map<String, AppUser> people,
) => [
  for (final m in meetings)
    SearchCandidate(
      kind: SearchKind.meetings,
      id: m.id,
      item: (meeting: m, projectName: projects[m.projectId]?.name),
      fields: [
        m.title,
        m.agenda,
        projects[m.projectId]?.name ?? '',
        people[m.organizerId]?.name ?? '',
      ],
      recency: m.startAt,
    ),
];

/// A conversation with the name shown for it.
typedef ChatRow = ({Conversation conversation, String name, String? otherUid});

/// The other person's name (or "You" for my self chat) / the group's
/// name, then the last message preview. Message history isn't searched.
List<SearchCandidate<ChatRow>> chatCandidates(
  Iterable<Conversation> conversations, {
  required String me,
  required Map<String, AppUser> people,
}) => [
  for (final c in conversations)
    if (_chatName(c, me, people) case final name?)
      SearchCandidate(
        kind: SearchKind.chats,
        id: c.id,
        item: (
          conversation: c,
          name: name,
          otherUid: c.isGroup ? null : c.otherMember(me),
        ),
        fields: [name, c.lastMessage, if (c.isSelf) ?people[me]?.name],
        recency: c.lastMessageAt ?? c.createdAt,
      ),
];

/// `null` while a DM partner's profile isn't known yet (not searchable).
String? _chatName(Conversation c, String me, Map<String, AppUser> people) {
  if (c.isGroup) return c.name;
  if (c.isSelf) return 'You';
  return people[c.otherMember(me)]?.name;
}

/// A person, and whether it's me (shown as "(You)").
typedef PersonRow = ({AppUser user, bool isMe});

/// Name, then email. [people] are de-duplicated by uid; I'm included
/// (as "(You)") only when [query] matches me.
List<SearchCandidate<PersonRow>> peopleCandidates(
  Iterable<AppUser> people, {
  required String me,
}) {
  final byId = {for (final u in people) u.uid: u};
  return [
    for (final u in byId.values)
      SearchCandidate(
        kind: SearchKind.people,
        id: u.uid,
        item: (user: u, isMe: u.uid == me),
        fields: [u.name, u.email],
      ),
  ];
}

/// Whether [m] is part of the "Meetings today" preset.
bool presetMeeting(Meeting m, DateTime now) => isMeetingToday(m, now: now);

/// Whether [t] is part of the "Overdue tasks" preset.
bool presetTask(TeamTask t, DateTime today) =>
    isTaskOverdue(t.task, today: today);

/// Whether [p] is part of the "My projects" preset: every project I belong
/// to that isn't archived.
bool presetProject(Project p) => !p.isArchived;
