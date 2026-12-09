import '../features/auth/data/app_user.dart';
import '../features/chat/presentation/chat_paths.dart';
import '../features/home/presentation/home_paths.dart';
import '../features/profile/presentation/settings_paths.dart';
import '../features/search/presentation/search_paths.dart';
import '../features/leave/presentation/leave_paths.dart';
import '../features/meetings/presentation/meeting_paths.dart';
import '../features/team/presentation/team_paths.dart';
import '../features/tasks/presentation/task_activity_paths.dart';
import '../features/tasks/presentation/task_paths.dart';
import 'mock/mock_activity.dart';
import 'mock/mock_chats.dart';
import 'mock/mock_meetings.dart';
import 'mock/mock_people.dart';
import 'mock/mock_projects.dart';
import 'mock/mock_tasks.dart';
import 'preview_chat_selection.dart';

enum PreviewSection {
  admin('Admin', UserRole.leader),
  member('Member', UserRole.member),
  auth('Auth & onboarding', null);

  const PreviewSection(this.label, this.role);

  final String label;

  /// The session the screen is opened with; `null` keeps the current one.
  final UserRole? role;
}

/// One screen on the preview's start page.
class PreviewEntry {
  const PreviewEntry(
    this.title,
    this.path, {
    required this.section,
    required this.phase,
    this.note,
    this.tab = false,
  });

  final String title;

  /// A path in `preview_router.dart` (the same paths as the real app).
  final String path;
  final PreviewSection section;

  /// Where the screen stands, e.g. "Phase 3", "Placeholder → Phase 6".
  final String phase;
  final String? note;

  /// Shell tabs are opened with `go` (bottom nav works, no back arrow);
  /// everything else is pushed so its back arrow returns here.
  final bool tab;
}

const _mobile = MockProjects.mobileApp;
const _login = MockTasks.designLogin;
const _api = MockActivity.apiSpecs;

/// Every screen, both roles. **Each phase adds its new screens here** (and
/// their routes to `preview_router.dart`).
final previewEntries = <PreviewEntry>[
  // ------------------------------------------------------------- Admin
  ..._admin([
    (
      'Home',
      '/leader/projects',
      'Home',
      'Live meeting card (Rejoin, +1 more), Leave banner (4 to approve), '
          'Create, Projects, Completed',
      true,
    ),
    ('Search (empty)', searchPath, 'Search', 'Recents + quick searches', false),
    (
      'Search (results)',
      '$searchPath?q=design',
      'Search',
      '"design": projects, tasks, meetings, people',
      false,
    ),
    ('Calendar', '/leader/calendar', 'Phase 7', 'Nov 9 selected', true),
    ('Chat', '/leader/chat', 'Chat v1', '2 unread from Hamza', true),
    (
      'Chat: selecting',
      previewChatSelectPath,
      'Delete chat',
      'Long-press mode: 2 selected, trash, no "+"',
      false,
    ),
    (
      'Chat: delete confirm',
      '$previewChatSelectPath?confirm=1',
      'Delete chat',
      '"Delete 2 chats?" (Delete works; Undo restores)',
      false,
    ),
    ('Meet', '/leader/meet', 'Home', 'Meetings list (tab)', true),
    (
      'Leave requests',
      leaveManagementPath,
      'Phase 6',
      'From Home: 4 pending, 3 decided',
      false,
    ),
    ('Apply leave', applyLeavePath(adminView: true), 'Home', null, false),
    (
      'Completed projects',
      completedProjectsPath(adminView: true),
      'Home',
      'Completed only (archived ones are under Home > Archived)',
      false,
    ),
    (
      'Profile',
      '/leader/profile',
      'Profile photo',
      'Tap the photo → Choose from gallery',
      true,
    ),
    ('Appearance', appearancePath, 'Settings', 'Light / Dark / System', false),
    (
      'Team members (all)',
      allMembersPath,
      'Settings',
      'Everyone but me; Bilal on leave',
      false,
    ),
    (
      'Monthly leave',
      monthlyLeavePath,
      'Settings',
      'Requests I approve',
      false,
    ),
    (
      'Change password',
      changePasswordPath,
      'Settings',
      'Current password: Secret123!',
      false,
    ),
    (
      'Team',
      '/leader/team',
      'Phase 6',
      'From Profile; Bilal is on leave today',
      false,
    ),
    (
      'Analytics',
      '/leader/analytics',
      'Phase 9',
      'Active projects I lead',
      false,
    ),
    (
      'New chat',
      newChatPath(adminView: true),
      'Chat v1',
      'Everyone but me',
      false,
    ),
    (
      'Conversation',
      conversationPath(MockPeople.hamza, adminView: true),
      'Chat v1',
      'Hamza: Yesterday + Today',
      false,
    ),
    (
      'Conversation: You',
      conversationPath(MockPeople.tariq, adminView: true),
      'Chat v1',
      'Message yourself: 2 notes',
      false,
    ),
    ('Create group', newGroupPath, 'Chat groups', 'Admin only', false),
    (
      'Group: Design Team',
      groupPath(MockChats.designTeam, adminView: true),
      'Chat groups',
      '4 members, 1 unread',
      false,
    ),
    (
      'Group members',
      groupMembersPath(MockChats.designTeam, adminView: true),
      'Chat groups',
      'Design Team',
      false,
    ),
    (
      'Meetings',
      meetingsPath(adminView: true),
      'Phase 13',
      'Upcoming / Past; Schedule meeting',
      false,
    ),
    (
      'Schedule meeting',
      newMeetingPath,
      'Phase 13',
      'Bilal is on leave Nov 9',
      false,
    ),
    (
      'Meeting detail: organizer',
      meetingDetailPath(MockMeetings.sprintReview, adminView: true),
      'Phase 13',
      'Sprint review (Edit, Cancel meeting)',
      false,
    ),
    (
      'Edit meeting',
      editMeetingPath(MockMeetings.sprintReview),
      'Phase 13',
      'Sprint review',
      false,
    ),
    (
      'Meeting detail: invited',
      meetingDetailPath(MockMeetings.phoenixKickoff, adminView: true),
      'Phase 13',
      'Phoenix kickoff (Hamza organizes; Accept / Decline)',
      false,
    ),
    (
      'Meeting detail: deleted',
      meetingDetailPath(MockMeetings.designSync, adminView: true),
      'Cancel = delete',
      'Old cancelled "Design sync": "This meeting no longer exists"',
      false,
    ),
    (
      'Start instant meeting',
      instantMeetingPath,
      'Video meetings',
      'Pick people, Start now → call',
      false,
    ),
    (
      'Meeting detail: in-app (host)',
      meetingDetailPath(MockMeetings.huddle, adminView: true),
      'Video meetings',
      'Design huddle (Start meeting)',
      false,
    ),
    (
      'Call: lobby',
      meetingCallPath(MockMeetings.huddle),
      'Video meetings',
      'Camera preview, mic / camera, name (fake room)',
      false,
    ),
    (
      'Call: in call',
      '/preview/call/${MockMeetings.huddle}/call',
      'Video meetings',
      '3 mock people, self-view, controls',
      false,
    ),
    (
      'Call: participants sheet',
      '/preview/call/${MockMeetings.huddle}/participants',
      'Video meetings',
      'Host: Ask to mute, Admin / Member pills',
      false,
    ),
    ('New project', '/leader/projects/new', 'Phase 2', null, false),
    (
      'Project detail',
      '/leader/projects/$_mobile',
      'Phase 2',
      'Mobile App v2 (Admin)',
      false,
    ),
    (
      'Project detail: overdue',
      '/leader/projects/${MockProjects.designSystem}',
      'Phase 2',
      'Design System',
      false,
    ),
    (
      'Project detail: archived',
      '/leader/projects/${MockProjects.legacy}',
      'Phase 2',
      'Legacy Portal',
      false,
    ),
    (
      'Project detail: Admin as Member',
      '/leader/projects/${MockProjects.phoenix}',
      'Phase 2',
      'Project Phoenix, read-only (led by Hamza)',
      false,
    ),
    ('Edit project', '/leader/projects/$_mobile/edit', 'Phase 2', null, false),
    ('New task', newTaskPath(_mobile), 'Phase 3', null, false),
    (
      'Task detail',
      taskDetailPath(_mobile, _login, adminView: true),
      'Phase 3',
      'Design login flow',
      false,
    ),
    (
      'Task detail: overdue',
      taskDetailPath(
        MockProjects.cloudMigration,
        MockTasks.firestoreRules,
        adminView: true,
      ),
      'Phase 3',
      'Set up Firestore security rules',
      false,
    ),
    ('Edit task', editTaskPath(_mobile, _login), 'Phase 3', null, false),
    (
      'Task comments / history',
      taskActivityPath(_mobile, _login, adminView: true),
      'Phase 4',
      'Design login flow: 3 comments, empty history',
      false,
    ),
    (
      'Task comments / history: blocked',
      taskActivityPath(_mobile, _api, adminView: true),
      'Phase 4',
      'API integration specs: help note + history entry',
      false,
    ),
    (
      'Need help',
      taskHelpPath(_mobile, _api, adminView: true),
      'Phase 4',
      'As Admin; pre-filled from the existing help note',
      false,
    ),
    (
      'Member profile',
      memberProfilePath(MockPeople.ayesha),
      'Phase 6',
      'Ayesha Noor: skills, tasks, Add to project',
      false,
    ),
    (
      'Member profile: on leave',
      memberProfilePath(MockPeople.bilal),
      'Phase 6',
      'Bilal Siddiqui',
      false,
    ),
    ('Notifications', '/notifications', 'Phase 8', 'Mark all as read', false),
  ]),

  // ------------------------------------------------------------ Member
  ..._member([
    (
      'Home',
      '/member/projects',
      'Home',
      'Live meeting card (Client demo, +1 more), Leave banner, Projects '
          'with All / My Projects',
      true,
    ),
    ('My Tasks', '/member/tasks', 'Phase 3', null, true),
    ('Search (empty)', searchPath, 'Search', 'Recents + quick searches', false),
    (
      'Search (results)',
      '$searchPath?q=design',
      'Search',
      '"design": only what this Member can read',
      false,
    ),
    (
      'Meet',
      '/member/meet',
      'Home',
      'No New button; Live now, Accept / Decline, Join (dot on the tab)',
      true,
    ),
    (
      'Completed projects',
      completedProjectsPath(adminView: false),
      'Home',
      null,
      false,
    ),
    ('Chat', '/member/chat', 'Chat v1', '1 unread from Sara', true),
    ('New chat', newChatPath(adminView: false), 'Chat v1', null, false),
    (
      'Conversation',
      conversationPath(MockPeople.sara, adminView: false),
      'Chat v1',
      'Sara',
      false,
    ),
    (
      'Group: Design Team',
      groupPath(MockChats.designTeam, adminView: false),
      'Chat groups',
      'Ayesha reads and sends',
      false,
    ),
    ('My leaves', myLeavesPath, 'Phase 6', 'From Home: 3 requests', false),
    ('Request leave', requestLeavePath, 'Phase 6', null, false),
    (
      'Leave detail: pending',
      leaveDetailPath('ayesha-casual'),
      'Phase 6',
      'With Cancel request',
      false,
    ),
    (
      'Leave detail: approved',
      leaveDetailPath('ayesha-sick'),
      'Phase 6',
      null,
      false,
    ),
    ('Profile', '/member/profile', 'Phase 1', null, true),
    ('Appearance', appearancePath, 'Settings', null, false),
    ('Monthly leave', monthlyLeavePath, 'Settings', 'My leave only', false),
    (
      'Change password',
      changePasswordPath,
      'Settings',
      'Current password: Secret123!',
      false,
    ),
    (
      'Project detail',
      '/member/projects/$_mobile',
      'Phase 2',
      'Mobile App v2',
      false,
    ),
    (
      'Task detail',
      taskDetailPath(_mobile, _login, adminView: false),
      'Phase 3',
      'Design login flow (assignee)',
      false,
    ),
    (
      'Task comments / history',
      taskActivityPath(_mobile, _login, adminView: false),
      'Phase 4',
      'Design login flow (assignee)',
      false,
    ),
    (
      'Need help',
      taskHelpPath(_mobile, _login, adminView: false),
      'Phase 4',
      'Design login flow (assignee)',
      false,
    ),
    (
      'Project chat',
      '/member/projects/$_mobile/chat',
      'Placeholder → Phase 5',
      null,
      false,
    ),
    (
      'Meetings',
      meetingsPath(adminView: false),
      'Phase 13',
      'Starting soon, today (old cancelled ones hidden)',
      false,
    ),
    (
      'Meeting detail: participant',
      meetingDetailPath(MockMeetings.sprintReview, adminView: false),
      'Phase 13',
      'Sprint review (Accept / Decline)',
      false,
    ),
    (
      'Meeting detail: past',
      meetingDetailPath(MockMeetings.retro, adminView: false),
      'Phase 13',
      'Sprint retro (read-only)',
      false,
    ),
    (
      'Meeting detail: in-app (join)',
      meetingDetailPath(MockMeetings.huddle, adminView: false),
      'Video meetings',
      'Design huddle (Join)',
      false,
    ),
    (
      'Meeting detail: live now (Join)',
      meetingDetailPath(MockMeetings.clientDemo, adminView: false),
      'Video meetings',
      'Client demo, started by Tariq; agenda, role pills',
      false,
    ),
    (
      'Meeting detail: ended for everyone',
      meetingDetailPath(MockMeetings.endedInstant, adminView: false),
      'Video meetings',
      'Instant meeting ended by the host: Ended, no Join',
      false,
    ),
    (
      'Call: meeting ended',
      '/meeting/${MockMeetings.endedInstant}/call',
      'Video meetings',
      '"This meeting has ended" (no rejoin)',
      false,
    ),
    (
      'Call lobby: host not started yet',
      '/meeting/${MockMeetings.huddle}/call',
      'Video meetings',
      'Design huddle: "The host hasn\'t started yet…"',
      false,
    ),
    (
      'Call: in call (Member)',
      '/preview/call/${MockMeetings.huddle}/call',
      'Video meetings',
      'No End for everyone / Ask to mute; waiting for the host',
      false,
    ),
    (
      'Notifications',
      '/notifications',
      'Phase 8',
      'Meeting started (opens the lobby), scheduled, cancelled',
      false,
    ),
  ]),

  // -------------------------------------------------------------- Auth
  ..._auth([
    ('Login', '/login', 'Phase 1'),
    ('Register', '/register', 'Phase 1'),
    ('Forgot password', '/forgot-password', 'Phase 1'),
    ('Choose role (first Google sign-in)', '/choose-role', 'Phase 1'),
    ('Splash', '/splash', 'Phase 1'),
  ]),
];

typedef _Row = (
  String title,
  String path,
  String phase,
  String? note,
  bool tab,
);

Iterable<PreviewEntry> _admin(List<_Row> rows) =>
    _rows(rows, PreviewSection.admin);

Iterable<PreviewEntry> _member(List<_Row> rows) =>
    _rows(rows, PreviewSection.member);

Iterable<PreviewEntry> _rows(List<_Row> rows, PreviewSection section) => [
  for (final (title, path, phase, note, tab) in rows)
    PreviewEntry(
      title,
      path,
      section: section,
      phase: phase,
      note: note,
      tab: tab,
    ),
];

Iterable<PreviewEntry> _auth(List<(String, String, String)> rows) => [
  for (final (title, path, phase) in rows)
    PreviewEntry(
      title,
      path,
      section: PreviewSection.auth,
      phase: phase,
      note: 'Shown while signed in; submitting has no redirect here',
    ),
];
