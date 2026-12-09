# ProTrack build plan (Phases 4 – 9, 13)

> **ADD-ONLY RULE:** never modify or delete files that exist in origin/main. New screens go in new files using the existing theme and widgets. The only allowed edits to existing files are additive (new routes, rules for new collections, pubspec dependencies), each shown to me as a diff and approved first. CLAUDE.md is now updated by the repo owner at the end of each phase.
>
> **Exceptions (approved 2026-11-13):**
> - **Placeholders are unfinished work.** The `build` body of a placeholder screen may be replaced (Notifications, Analytics, Calendar, Leave Management, Team, member Leave). Its file name, class name, constructor and route stay exactly as they are. The diff is shown before the edit.
> - **Task Details** (`task_detail_screen.dart`) gets exactly one addition: an entry button that opens the new Comments / History screen. The diff is shown before the edit.
> - **Unread-count stub** (approved 2026-11-13): `lib/features/notifications/application/notification_providers.dart` is an intended stub ("Stubbed at 0 until Phase 8"). Phase 8 replaces only its provider body so the bell's unread dot reads real data; `ProTrackAppBar` is not touched. The diff is shown before the edit.
> - **Profile** (`profile_screen.dart`, `profile_settings_section.dart`, `skill_tags_editor.dart`) is built and is **not touched**. See "Profile: mock vs. current" below.

Source of truth: `design/screens/*.jpg` (screenshots = spec) plus the decisions in `CLAUDE.md`. Requirements not cited in existing code are marked **FR unknown**.

Build order: **4 → 6 → 8 → 7 → 9**. One phase at a time; each ships model + repository + Firestore rules for new collections + emulator tests + UI, and is done only when `flutter analyze`, `flutter test` and `firestore-tests` `npm test` all pass. Every new screen is also added to the dev preview (`lib/dev_preview/`). Any edit to an existing file is shown as a diff first. Stop after each phase.

Environment: Flutter 3.47.1 / Dart 3.13.1 at `C:\src\flutter`. Rules tests need **JDK 21**: Temurin 21.0.13 at `C:\Program Files\Eclipse Adoptium\jdk-21.0.13.9-hotspot` (set `JAVA_HOME` to it if Java 8 is picked up). Verified 2026-11-13: `firestore-tests` `npm test` → 30 passing. Since 2026-11-19 Java 21.0.13 is on `PATH`, so no `JAVA_HOME` change is needed.

Apart from the exceptions above, existing screens, repositories, models and widgets stay exactly as they are. New screens are reached through **new** routes. Adding each route to `lib/routing/app_router.dart` is an additive diff, shown for approval first.

---

## Screen checklist

Mock files are in `design/screens/`. Status values: Not started → In progress → Done (analyze + tests + rules tests pass, and the screen is in the dev preview).

| Screen | Mock file | New or placeholder | Phase | Status |
|---|---|---|---|---|
| Task Comments + Task History (tabs "Comments (n)" / "History") | `01_member_task_notif_profile.jpg` | **New** screen + new route under the task; one entry button added to existing Task Details | 4 | Done (see Phase 4 notes) |
| Need Help (opened from Comments/History) | `02_member_leave_help.jpg` | **New** screen + new route | 4 | Done (see Phase 4 notes) |
| Leave (member) | `02_member_leave_help.jpg` | **Placeholder**: `RequestLeaveScreen` (`features/member/screens/request_leave_screen.dart`, `/member/leave`) | 6 | Done (see Phase 6 notes) |
| Leave Detail (Cancel while pending) | none (decided 2026-11-13) | **New** screen + new route | 6 | Done (see Phase 6 notes) |
| Request Leave | `02_member_leave_help.jpg` | **New** screen + new route; class `LeaveRequestFormScreen` (`RequestLeaveScreen` is already the placeholder's name) | 6 | Done (see Phase 6 notes) |
| Leave Management (admin) | `03_admin_leave_notif_analytics_profile.jpg` | **Placeholder**: `LeaveRequestsScreen` (`features/leader/screens/leave_requests_screen.dart`, `/leader/leave`) | 6 | Done (see Phase 6 notes) |
| Team | `04_admin_team_calendar.jpg` | **Placeholder**: `TeamMembersScreen` (`features/leader/screens/team_members_screen.dart`, `/leader/team`); a pushed page from Profile since 2026-11-28, no longer a tab | 6 | Done (see Phase 6 notes) |
| Chats list (Admin + Member Chat tab) | none | `ChatScreen` (`features/leader/screens/chat_screen.dart`, `/leader/chat`, `/member/chat`); a placeholder until Chat v1 filled its body | Chat v1 | Done (see Chat v1 notes) |
| New chat | none | **New** screen + routes `/leader/chat/new`, `/member/chat/new` | Chat v1 | Done (see Chat v1 notes) |
| Conversation | none | **New** screen + routes `/leader/chat/:uid`, `/member/chat/:uid` | Chat v1 | Done (see Chat v1 notes) |
| Member Profile (opened from Team) | `04_admin_team_calendar.jpg` | **New** screen + new route `/leader/team/:uid` | 6 | Done (see Phase 6 notes) |
| Notifications (member + admin) | `01_member_task_notif_profile.jpg`, `03_admin_leave_notif_analytics_profile.jpg` | **Placeholder**: `NotificationsScreen` (`features/common/notifications_screen.dart`, `/notifications`) | 8 | Done (see Phase 8 notes) |
| Calendar | `04_admin_team_calendar.jpg` | **Placeholder**: `CalendarScreen` (`features/leader/screens/calendar_screen.dart`, `/leader/calendar`) | 7 | Done (see Phase 7 notes) |
| Analytics | `03_admin_leave_notif_analytics_profile.jpg` | **Placeholder**: `AnalyticsScreen` (`features/leader/screens/analytics_screen.dart`, `/leader/analytics`) | 9 | Done (see Phase 9 notes) |
| Meetings list (Upcoming / Past) | none (spec 2026-11-17) | **New** screen + routes `/leader/meetings`, `/member/meetings` | 13 | Done (see Phase 13 notes) |
| Schedule / Edit meeting | none | **New** screen + routes `/leader/meetings/new`, `/leader/meetings/:id/edit` | 13 | Done (see Phase 13 notes) |
| Meeting detail | none | **New** screen + routes `/leader/meetings/:id`, `/member/meetings/:id` | 13 | Done (see Phase 13 notes) |
| Calendar meetings (markers, day panel) | none | Additions to the Phase 7 Calendar ("All meetings" bar replaced by the card on 2026-11-28) | 13 | Done (see Phase 13 notes) |
| Next-meeting card ("Schedule a meeting" / "Meetings") | none | Top of Calendar (Admin; Schedule button while they lead an active project; moved from Team on 2026-11-28) and My Tasks (Member); moved off Projects and enlarged on 2026-11-19 | 13 | Done (see Phase 13 notes) |
| Profile (member + admin) | `01_member_task_notif_profile.jpg`, `03_admin_leave_notif_analytics_profile.jpg` | **Existing, built. Not touched** (gaps listed below for your decision) | — | Built |

---

## Phase 4 — Comments, history, Need Help (FR unknown; screenshots 01, 02)

**Model** (new files in `features/tasks/data/`)
- `TaskComment {id, authorId, text, createdAt, editedAt?}`.
- `TaskHistoryEntry {id, who, action, from?, to?, at}`.

**Repository** (new files)
- `TaskActivityRepository`: `watchComments`, `addComment`, `editComment`, `deleteComment`, `watchHistory(limit)` (paged), `addHistory`.
- `HelpRequestRepository` (or a method on the new repository): writes `helpNote {text, taggedUserId?, taggedSkill?}` through a new code path. The existing `TaskRepository` stays untouched.

**Rules** (additive, approved diff to `firestore.rules`): new `comments` and `history` subcollection matches, as in CLAUDE.md decision 3. `helpNote` is already writable by assignees under the existing task rules.

**UI** (new files)
- Task activity screen: header (task id, title, status pill, project / sprint line), `PillToggle` tabs "Comments (n)" / "History", comment list with author avatar + role badge + time, composer with send (the attach icon is a stub until Storage exists), history list with "load more".
- Need Help screen: info banner, related-task card, "What is blocking you?" (required, character counter), "Who can help?" list of the task's project members except me, least busy first (fewest active tasks), skill tags as subtitle (radio select; from Phase 6, people on approved leave today are excluded), sending sets the task to Blocked, Request Help button + "<name> will receive an immediate ping" caption.
- Widgets: `CommentTile`, `CommentComposer`, `HistoryTile`, `HelperOptionTile`.
- Existing Task Details: one entry button to the activity screen (diff first).

**Tests:** model round-trips, helper-ranking unit test, composer widget test. Emulator: comments CRUD by author / leader / outsider; history create-only (no update or delete).

**Phase 4 notes (committed 2026-11-13)**
- Built: comments (post / edit own / delete own or as Admin), history (help requests and accepts only; existing flows don't write history yet), Need Help (sets Blocked + `helpNote {text, taggedUserId, requestId}` + a `help_requested` entry in one batch), and "I can help" for the named helper (`help_accepted` entry at `accept_<requestId>`, once per request, plus a notification for the requester, in one batch).
- `helpNote` is read and written only by `TaskActivityRepository`; the existing `Task` model and `TaskRepository` are unchanged.
- Rules added: `comments` and `history` blocks under tasks (emulator tests in `firestore-tests/test/activity.test.js`).
- Rules added: `notifications` (approved 2026-11-13). Create: signed-in sender who shares the notification's `projectId` with the recipient, `senderId` = writer, known types only (`help_accepted` for now), `read == false`, server `createdAt`; a `help_accepted` notice is further tied to the sender's accept entry in the same batch, at `help_accepted_<requestId>`, to the member who asked. Read / update (`read` only) / delete: recipient only. Emulator tests in `firestore-tests/test/notifications.test.js`. Every notification needs a `projectId`, so Phase 6 leave notifications will need this rule extended.
- Need Help caption: "NAME will be notified with this task attached." Now true (follow-up, 2026-11-13): `requestHelp` writes a `help_requested` notification for the named helper ("NAME requested your help on TASK") at `help_requested_<requestId>`, in the same batch as the Blocked + `helpNote` update and the history entry. Rules allow it only in that batch, only to the helper the note names, once per request. Emulator tests: `firestore-tests/test/help_requested_notifications.test.js`.
- Dev-preview smoke test fixed inside `lib/dev_preview/` and `test/dev_preview/` (all its earlier failures predated Phase 4): pushed screens kept `currentConfiguration.uri` at `/` (the test now reads `router.state`; the preview's "Screens" button now checks the match count), and switching to the Member session hung because `login()` awaited a fake-async future inside `runAsync`.
- Test status at commit: `flutter analyze` clean; `flutter test` 241 passed, 1 skipped, 1 failed (the known preview issue below); rules tests 63 passing.
- Test status after the helper-notification follow-up: `flutter analyze` clean; `flutter test` 243 passed, 2 skipped (one is the known preview issue, skipped with a reason), 0 failed; rules tests 69 passing.

**Known limitations (decided 2026-11-13)**
- "Who can help?" counts active tasks in **this project only**. Rules don't let the requester read other projects' tasks. Kept per project for now; a cross-project count would need a server-side counter (Cloud Function) or a looser tasks read rule.

## Issues in existing code to report

Bugs found in files that existed before the add-only rule. They aren't fixed here (existing app files are off-limits); each needs an approved edit.

| # | Where | Issue | Found by | Workaround |
|---|---|---|---|---|
| 1 | `ProjectDetailScreen` (projects feature) | `RenderFlex overflowed by 79 pixels on the right` at phone width (390 px) when an Admin views a project where they're a Member (dev preview: Admin › "Project detail: Admin as Member", Project Phoenix). | `test/dev_preview/preview_smoke_test.dart` | That preview check is skipped with a reason (`_knownIssues` in the test). Remove the skip once the screen is fixed. |

---

## Phase 6 — Leave, Team, Member Profile (FR unknown; screenshots 02, 03, 04)

**Model** (new, `features/leave/data/`): `LeaveRequest`, `LeaveType` (Sick / Casual / Emergency / Other), `LeaveStatus`, `LeaveSettings {allowances, holidays}`; pure `workingDaysBetween(from, to, holidays, halfDay)` and `LeaveBalance` calculators (unit-tested).

**Rules (applied 2026-11-13, approved diff; emulator tests in `firestore-tests/test/leave.test.js`):**
- `leaveRequests/{id}`. **Create:** the requester only, status pending, type sick/casual/emergency/other, `fromDate <= toDate`, `halfDay` only for one day, reason ≤500, `0 < workingDays <= 366`, 1–50 `approverIds` (leaders of the requester's projects, minus the requester), server `createdAt`. **Read:** the requester or anyone in `approverIds`. **Decide:** pending → approved/rejected only; only `status`, `decidedBy`, `decidedVia`, `decidedAt` change; `decidedBy` is the writer, who must be in `approverIds`, a `leader` of `decidedVia` (a project the requester is in), and never the requester. **Delete (= cancel):** the requester, while pending.
- `leaveDays/{id}`: `{userId, fromDate, toDate}` only, created only in the batch that turns `leaveRequests/{same id}` from pending to approved (values copied from it); any signed-in user may `get`, `list` needs `limit <= 200`; never updated or deleted. The On Leave badge reads it (computed on read; no reason exposed).
- `settings/leave`: read by signed-in users; **write: false** (console only, see below).
- `notifications`: optional `leaveId`, new types `leave_approved` / `leave_rejected`, allowed only in the deciding batch, at `leave_<leaveId>`, from the decider to the requester, with `projectId == decidedVia`. "New request" notices to approvers are Phase 8.

**Console step: seed `settings/leave`** (the app falls back to these defaults while the doc is missing). Firebase console → Firestore → Start collection `settings` → document id `leave` → fields:
- `allowances` (map): `casual` (number) 10, `sick` (number) 8, `emergency` (number) 3
- `holidays` (array of strings, `YYYY-MM-DD`), e.g. `2026-12-25`. May be empty.

**Phase 6 done criteria (changed 2026-11-13, strict add-only):** the On Leave badge shows on **Team** and **Member Profile** only. The CLAUDE.md row ("members list, task assignee picker, chat participants") is not met by design; see the hooks below.

**Hooks to add later (existing files, each needs an approved edit):**
- On Leave badge in the project **members list** (`projects/presentation/widgets/team_members_section.dart`) and the task **assignee picker** (`tasks/presentation/widgets/assignee_picker.dart`): add `OnLeaveIndicator(uid: …)` from `features/leave/presentation/widgets/leave_badges.dart`.
- Chat participants: when Phase 5 builds chat, use the same `OnLeaveIndicator`.

**Screens**
- Leave (member), filling the placeholder `RequestLeaveScreen`: Used / Remaining / Pending stat tiles, Request Leave button, "My requests" list (date range, working days, type chip, status pill).
- Request Leave (new, `LeaveRequestFormScreen`): available-balance banner, type dropdown + chips, start/end `DateField`s, reason, "Total days: n · Working days", Submit Request, "Approval typically arrives within 24 hours".
- Leave Management (admin), filling the placeholder `LeaveRequestsScreen`: "n Pending" badge, Pending / History toggle, request cards (avatar, name, dates, type chip, reason, Reject / Approve).
- Team, filling the placeholder `TeamMembersScreen`: search field, member rows (avatar, name, role label, "n active tasks", On Leave badge).
- Member Profile (new, `/leader/team/:uid`): avatar, name, email, role badge, read-only skills, current tasks with status pills, "Add to project" through the existing `ProjectRepository.addMember`.

**Phase 6 notes (committed 2026-11-13)**
- New: `features/leave/` (models, `LeaveRepository`, providers, balance / working-days / approver / validation logic, Leave tab body, Request Leave, Leave Detail, Leave Management body, widgets), `features/team/` (team providers, Team body, Member Profile, Add to project sheet), `core/widgets/on_leave_badge.dart`.
- Existing files changed (approved diffs): `firestore.rules` (additive only: vs origin/main no line is removed; the original TODO comment is kept), `lib/routing/app_router.dart` (3 routes), the build bodies of `RequestLeaveScreen`, `LeaveRequestsScreen`, `TeamMembersScreen`, and `helperCandidatesProvider` (people on approved leave today are left out of "Who can help?").
- Dev preview: `PreviewLeaveRepository` + `MockLeave`; new entries Admin › Team, Leave, Member profile (+ on leave); Member › Leave, Request leave, Leave detail (pending / approved).
- Tests: `flutter analyze` clean; `flutter test` 287 passed, 2 skipped (the known Project Detail issue + one earlier skip), 0 failed; rules tests 96 passing.

**Known limitations**
- Approvers are frozen at submit time (`approverIds`). A leader added to the requester's project later doesn't see older requests; a removed one still sees them but can no longer decide (the rules check current leadership of `decidedVia`).
- Admins (default role `leader`) have no Request Leave screen; the Admin Leave tab is management only, as in the mocks.
- Overlapping requests aren't prevented. Balance and "no approver" are checked in the app only (rules can't sum requests).
- Team counts active tasks across the projects the Admin belongs to; Member Profile lists only tasks in those projects (rules don't allow reading others).

**Differences from the mocks**
- *Leave (member, mock 02):* dates use the app's shared format ("Nov 12 – Nov 14, 2026", not "12 – 14 Nov 2026"). The mock's working-day counts don't match the 2026 calendar ("12 – 14 Nov · 3 working days" ends on a Saturday; "24 – 25 Oct" is a weekend); the app computes them and the preview data uses corrected dates.
- *Request Leave (mock 02):* added a **Half day** switch (only when start = end), a reason character counter (500 max), the deadline-conflict warning, and an inline red blocking message (over balance / no approver / no working days). The totals row shows the computed "n working days" on the right where the mock just says "Working days". "Other" shows "No yearly limit" in the banner. The type dropdown has a leading icon (field style rule).
- *Leave Detail:* no mock; follows 02's card style (range, status pill, working days, type chip, reason, requested / decided by), with an outlined red **Cancel request** + confirm dialog while pending.
- *Leave Management (mock 03):* counts are text in the toggle ("Pending (3)") rather than a separate count bubble; each card adds working days to the date line and, while pending, the requester's tasks due during the leave; History cards show the status pill and "by NAME · date".
- *Team (mock 04):* same layout; role is Admin/Member by role in the Admin's projects; the On Leave badge sits under "n active tasks" on the right (inline next to the role it overflowed at 390 px).
- *Member Profile (mock 04):* task rows add the project name and use the existing task status badges (icon + label) instead of the mock's dot pills; the On Leave badge sits next to the role; **Add to project** is disabled with a caption when there's no active project of yours left to add them to.

---

## Phase 8 — Notifications (FR unknown; screenshots 01, 03)

- New `features/notifications/data/`: `AppNotification`, `NotificationType`, `NotificationRepository` (watch mine, unread count, markRead, markAllRead, create).
- Fills the placeholder `NotificationsScreen`: "Notifications" + "n new" chip, Mark all as read, unread tint + dot, per-type icon, title + subtitle/quote, relative time (`core/utils/relative_time.dart`, new file, no `intl`), "You're completely caught up" empty state.
- Rules (additive, new `notifications` collection) + emulator tests for the sender/recipient checks and read-flag-only updates.

**Phase 8 notes (committed 2026-11-13)**
- New:
  - `features/notifications/data/`: `app_notification.dart` (`AppNotification`, `NotificationType`, `clipText`), `notification_repository.dart` (recipient side only: watch mine, unread count, markRead, markAllRead), `notification_payloads.dart` (`comment_added`, `task_blocked`, `leave_requested` payloads and their fixed ids).
  - `features/notifications/application/`: `notification_center_providers.dart` (list, unread count, `notificationTarget`), `recipients.dart` (`commentRecipients`, `blockedRecipients`, `approverProjects`).
  - `features/notifications/presentation/`: `notification_center_body.dart`, `widgets/notification_tile.dart`.
  - `core/utils/relative_time.dart`.
  - Senders still write their own notices, in the batch of the write that causes them. The repository has no generic `create`.
- Existing files changed (approved diffs, 2026-11-13):
  - Files on origin/main:
    - `firestore.rules`: notifications block only. Versus origin/main, no line is removed.
    - `firestore.indexes.json`: the composite index.
    - The `NotificationsScreen` build body.
    - The `unreadNotificationCountProvider` stub line.
  - Phase 4 / 6 code:
    - `TaskActivityRepository.addComment` (now a batch with the notices) and `requestHelp` (`adminIds`).
    - `TaskActivityBody` and `NeedHelpForm`, which pass the recipients.
    - `LeaveRepository.submit` (`notify`, `requesterName`, `LeaveNotifyException`, `leaveNoticeDetail`) and `LeaveRequestForm`.
    - The preview fakes, overrides and catalog, `test/support/fake_task_activity.dart`, and one assertion in `test/tasks/task_activity_screen_test.dart`.
- Who gets what:

  | Type | Recipients | Written |
  |---|---|---|
  | `comment_added` | Task assignees + project Admins, minus the author | Same batch as the comment |
  | `task_blocked` | Project Admins, minus the requester and the named helper (the helper gets `help_requested`) | Same batch as Need Help |
  | `leave_requested` | Each approver, through a project they lead that the requester is in (active first) | After the request is saved, in batches of 8. If that fails: "Leave request sent, but approvers couldn't be notified." |

- Tapping a notice marks it read and opens:
  - for help, blocked and comment notices: the task's Comments / History, on the viewer's default-role dashboard;
  - for a new leave request: Admin › Leave;
  - for a leave decision: Member › Leave detail.
- Rules: `commentId` and `detail` (≤200 characters) are allowed. Each new type has its own function: `taskBlocked`, `commentAdded`, `leaveRequested`.
- Dev preview: `PreviewNotificationRepository` + `MockNotifications`. Tariq has a new leave request, a blocked task and a read comment. Ayesha has a comment, help accepted, a read help request and a read leave approval. The leave and task-activity fakes feed new notices into it. Admin › Notifications and Member › Notifications are now "Phase 8".
- Tests:
  - `flutter analyze` clean.
  - `flutter test`: 311 passed, 2 skipped, 0 failed. New: `test/notifications/` (logic, center, writes).
  - Rules tests: 114 passing. New: `firestore-tests/test/notification_center.test.js`.
- **Deploy step (you run it):** `firebase deploy --only firestore:indexes` (and `firestore:rules`). Until the index is built, the list shows its error state.

**Known limitations**
- The unread count is a live query of all the user's unread notices (no cap). It's fine at team scale. If it grows, switch to a capped count or a counter doc.
- The list shows the newest 50. Older notices aren't paged in.
- Comment notices go only to people still in the project. Assignees who were removed are skipped, since the rules need a shared project.
- A leave notice whose write fails isn't retried. The request stands, and approvers still see it in Admin › Leave.
- Notices aren't deleted when their comment, task or leave request is.

**Hooks to add later (need existing code or Cloud Functions)**
- From mocks 01 and 03: "You were assigned …", "… completed …", "… deadline updated", "… joined the … squad". These come from the existing task and project flows, so they wait for the Cloud Functions step (CLAUDE.md decision 7).
- FCM push and "deadline in 24 h" reminders (Blaze; ask first).

**Differences from the mocks**
- *Messages:* the actor's full name and the task title are spelled out ("Hamza Farooq commented on Design login flow", not "Hamza commented on your task"). The whole message is bold while unread, rather than only the name. The leave decision keeps the Phase 6 wording ("Tariq Khan approved your Sick leave (Oct 22 – Oct 23, 2026)").
- *Subtitle:* comments show the quoted text, as in the mock. Other notices show "Project name · detail" instead of the mock's "Project • Assigned by NAME".
- *Header:*
  - The "n new" chip shows whenever something is unread, in both roles; mock 03 has no chip.
  - "Mark all as read" always has the ✓✓ icon (mock 01 has it, mock 03 doesn't). It's disabled when nothing is unread.
  - The title and chip wrap above the button on narrow phones.
- *Caught-up footer:* shows only when nothing is unread. Mock 03 shows it under unread items.
- *Icons:* per type (help, handshake, block, comment, leave request / approved / rejected) in a circle that's filled while unread. The mock's assignment, folder and team icons belong to the hooked types above.
- *Bell dot:* rendered by the existing `ProTrackAppBar` (unchanged), which now reads the live count.

## Phase 7 — Calendar (FR unknown; screenshot 04)

- Fills the placeholder `CalendarScreen`: custom Monday-first month grid with prev/next, selected-day circle, deadline dots (red if overdue), "Tasks on selected day" (icon, title, project · sprint, status / Overdue pill).
- New `calendarTasksProvider` merging the existing `projectTasksProvider` for the projects the Admin leads. No rules changes.

**Phase 7 — decided (2026-11-13)**
- Tasks shown: every task (all have a `deadline`) in **active** projects where you're `leader`. Archived projects are left out, and so are projects where you're a Member.
- Subtitle: "Project name • Assignee name". With more than one assignee, "+N" is added after the first name; with none, it says "Unassigned".
- Dots: one per day, whatever the count. Red if any task that day is overdue (computed with `isTaskOverdue`). Completed tasks still get the normal dot.

**Phase 7 notes (committed 2026-11-13)**
- New:
  - `features/calendar/application/calendar_providers.dart`: `ledProjectsProvider`, `calendarTasksProvider`, and the pure helpers `monthGrid`, `tasksByDay`, `dayMarker` and `calendarTaskSubtitle`.
  - `features/calendar/application/calendar_selection.dart`: visible month + selected day. Starts on `todayProvider`; tapping a greyed day switches to its month.
  - `features/calendar/presentation/calendar_body.dart`.
  - `features/calendar/presentation/widgets/month_calendar_card.dart`, `calendar_task_tile.dart`.
  - The month grid is hand-built; no new packages.
- Existing files changed (approved diffs):
  - `CalendarScreen`'s import and build body (placeholder exception). The class, constructor, route and CRLF endings are unchanged.
  - The dev-preview catalog line.
  - No routes, rules, indexes or pubspec changed.
- States:
  - Loading.
  - Error, with Retry: it re-fetches projects and tasks.
  - Empty ("No projects you lead").
  - "No tasks due on this day" for a day with nothing due.
- Tapping a task opens `/leader/projects/:id/tasks/:taskId`.
- Accessibility: each day cell is a button labelled like "Friday, Nov 6, 1 task due, overdue", marked selected when chosen. The month title is a live region, and ‹ › have tooltips.
- Dev preview: Admin › Calendar (Tariq) opens on Nov 9, which has "Review database schema" due. Project Phoenix's tasks don't show, because Tariq is a Member there.
- Tests:
  - `flutter analyze` clean.
  - `flutter test`: 331 passed, 2 skipped, 0 failed. New: `test/calendar/` (logic + screen).
  - Rules tests: 114 passing, no change to rules.
  - Checked visually at 390×884 in light and dark.

**Known limitations**
- The calendar opens one task stream per led project, each kept live while the screen is open. That's fine at team scale. A collection-group query would need a new index and a rules change.
- Deadlines are compared by local calendar day (like Overdue elsewhere).
- The selected month and day reset when you leave the tab.

**Differences from the mock (04)**
- *Grid:*
  - Today gets an accent ring when it isn't the selected day; the mock shows today only as the selected day.
  - Greyed neighbouring-month days keep their dots, at half strength.
  - The grid always shows 6 weeks, so the card height doesn't change from month to month.
- *Tiles:*
  - The icon tile shows the task's status icon on its status color (red ⚠ when overdue), not the mock's per-task icons (pencil, flowchart, shield).
  - The subtitle is "Project • Assignee" (decided) instead of the mock's "Project • Sprint". There's no sprint field.
  - The status pill is the app's existing `TaskStatusBadge` (icon + label), and overdue tasks show the existing `OverdueBadge`. The mock uses dot pills.
- *Preview data:* the mock shows three tasks on Nov 9; the preview data has one ("Review database schema", Completed). I left the preview data unchanged so other screens don't shift.

## Phase 9 — Analytics (FR-2.5 progress; rest FR unknown; screenshot 03)

- Add `fl_chart` (approved; pubspec diff shown first).
- New `features/reports/`: `analyticsProvider` (counts per status, completed %, overdue, blocked) over the projects I lead.
- Fills the placeholder `AnalyticsScreen`: Projects / Completed % / Overdue / Blocked tiles, "Tasks by status" donut with total in the center + legend, "Project progress" bars.
- Loading / empty / error states on every new or filled screen.

**Phase 9 — decided (2026-11-13)**
- Scope: active projects you lead. These are the Phase 7 `ledProjectsProvider` / `calendarTasksProvider`, reused, so there are no new queries.
- AppBar title: keep the existing "Analytics & reports" (the mock says "Analytics").
- Donut colors: Blocked is amber (same as the Blocked badge and tile). Red is used only for the Overdue number.
- Project progress order: the same as the project list (newest first).

**How Analytics is reached (existing, unchanged)**
- Profile tab → settings card → **"Analytics & reports"** row (`profile_settings_section.dart`), which does `context.push('/leader/analytics')`.
- The row is shown only when `profile.defaultRole == leader` (`profile_screen.dart`).
- `/leader/analytics` is a top-level route outside the tab shell (`app_router.dart`). `authRedirect` sends Member sessions away from `/leader/*`.
- There's no Analytics tab (CLAUDE.md decision 11). No other screen or menu links to it, and none was added.

**Phase 9 notes (committed 2026-11-14)**
- New:
  - `features/reports/application/analytics_providers.dart`: `TeamAnalytics`, the pure `computeAnalytics`, and `analyticsProvider`.
  - `features/reports/presentation/analytics_body.dart`.
  - `features/reports/presentation/widgets/stat_tile.dart` (`StatTile`, `StatGrid`), `tasks_by_status_card.dart` (fl_chart `PieChart` donut + legend), `project_progress_card.dart`.
- Existing files changed (approved diffs):
  - `pubspec.yaml`: adds `fl_chart: ^1.3.1`.
  - `pubspec.lock`: only the `fl_chart 1.3.1` and `equatable 3.0.0` (transitive) entries; no existing package changed version; CRLF kept.
  - `AnalyticsScreen`'s import and Scaffold `body` (placeholder exception). The class, constructor, AppBar and CRLF are unchanged.
  - The dev-preview catalog line.
  - No routes, rules, indexes, Profile or shell changes.
- Numbers:
  - Completed % = completed ÷ all tasks, rounded down like FR-2.5.
  - Overdue uses `isTaskOverdue`, so completed tasks never count.
  - Per-project % uses `computeProgress`, so it matches the project cards.
- States: loading; error with Retry (re-fetches projects and tasks); empty ("No projects you lead"); and no tasks yet (zeros, empty grey ring, "0 Total Tasks").
- Accessibility: each tile reads "Overdue: 2". The donut reads as one summary ("11 tasks: 4 Completed, 3 In Progress, …"). Project rows are buttons labelled "Name, 33% complete" that open the project.
- Dev preview: Admin › Analytics (Tariq) shows 3 projects and 11 tasks. Legacy (archived) and Phoenix (where Tariq is a Member) are left out.
- Tests:
  - `flutter analyze` clean.
  - `flutter test`: 342 passed, 2 skipped, 0 failed. New: `test/reports/` (logic + screen).
  - Rules tests: 114 passing, with no rules change. One earlier run hit mocha's 15 s timeout on a loaded machine (87 passing / 3 failing / setup hooks timed out), and a clean re-run passed.
  - Checked visually at 390×884 in light and dark.

**Known limitations**
- Same live per-project task streams as the Calendar (one per led project).
- No date range or export yet. The "weekly PDF report" in CLAUDE.md's Phase 9 row isn't part of this mock-based screen; it's listed below as a hook.

**Hooks to add later**
- Weekly PDF report export (CLAUDE.md Phase 9 "Report exports"). It needs a PDF package, which needs your OK.
- If you want Analytics reachable from somewhere other than Profile (e.g. a dashboard link), that's an edit to an existing file. Your call.

**Differences from the mock (03)**
- *AppBar:* "Analytics & reports" (existing title, kept) instead of "Analytics". The bell and avatar aren't shown, because it's the existing full-screen route with a back arrow.
- *Donut colors:*
  - Blocked is amber, not red (decided).
  - On Hold uses its status token: navy in light mode, very light in dark mode. The mock has amber for On Hold.
  - Not Started is grey; the mock has no Not Started segment.
- *Tiles:* the icons are Material equivalents (folder, check, clock, alert). The Completed % number isn't tinted.
- *Legend:* Not Started is a fifth entry (it was in the request), so the 2-column legend has a third row.
- *Preview data:* the totals (11 tasks, 3 projects) are the preview's own data, not the mock's 124 / 8.

---

## Phase 13 — Meetings (FR unknown; no mock — spec given 2026-11-17)

**Phase 13 — decided (2026-11-17)**
- **Notifications:** the existing `notifications` rules are extended **additively** (three lines extended, one function and one create clause added); existing types behave exactly as before.
- **`scheduleVersion`** (new field, int): 0 at create; only the organizer changes it, by exactly +1, and only in a write that changes `startAt` or `endAt`. RSVP-only updates can't touch it. "Rescheduled" notices use `meeting_updated_<mid>_<version>_<uid>`, so one reschedule is never notified twice.
- **Calendar entry:** "All meetings" sits at the top of the Calendar body; the shared `ProTrackAppBar` is not touched. (Superseded 2026-11-28: the Meetings card replaces it; see the Admin nav follow-up below.)
- **Defaults** (from the plan, not contested): the organizer is always a participant and shows "Organizer" instead of an RSVP; cancelled meetings are read-only and can't be un-cancelled; past meetings are read-only in the app; the project can't change after scheduling; no Delete button (Cancel instead; the rules still allow the organizer to delete); no index (the list query is `participantIds array-contains uid`, sorted in the app); the next-meeting card sits at the top of Team for Admins (headline "Schedule a meeting", with a Schedule button that opens the form, shown only while they lead an active project, as in the Meetings list) and of My Tasks for Members (headline "Meetings"); moved off Projects and enlarged in follow-ups, 2026-11-19.
- **Participant cap: 50** (rules + form). Verified in the emulator: schedule, reschedule and cancel with 15, 30 and 50 participants each succeed as one batch (meeting + one notice per participant); 51 is refused.

**Data model:** `meetings/{mid}`: `title` (1–100), `agenda` (≤1000, optional), `projectId`, `organizerId`, `startAt` / `endAt` (UTC timestamps, shown local; end after start; since the 2026-11-19 follow-up the app always sets `endAt` = start + 60 min), `link` (optional, ≤300, `^https?://\S+$`), `location` (optional, ≤100), `participantIds` (2–50 project members, organizer included, so at least one besides the organizer; on update the minimum applies only when the list changes), `rsvp` {uid: yes|no} (missing = no reply), `status` (scheduled|cancelled; "past" is computed from `endAt`), `scheduleVersion`, `createdAt`, `updatedAt`.

**Rules (new `meetings` block + additive `notifications` changes):**
- **Create:** the organizer is the writer and a `leader` of the project, the project is active, field validation as above, `participantIds.size() >= 2` (the organizer plus at least one other), `status == scheduled`, `scheduleVersion == 0`, empty `rsvp`, server timestamps.
- **Read:** the organizer or anyone in `participantIds`.
- **Organizer update** (while scheduled): same validation; `organizerId`, `projectId`, `createdAt` fixed; status may become `cancelled`; replies can only be dropped (for removed participants), never set; if `participantIds` changes it must keep size ≥ 2 (unchanged lists pass, so older organizer-only meetings stay editable); the `scheduleVersion` rule above.
- **Participant update** (while scheduled, not the organizer, still a project member): only `rsvp.<own uid>` (yes|no) and `updatedAt` (affectedKeys checks).
- **Delete:** the organizer.
- **Notices:** `meeting_scheduled_<mid>_<uid>` (only in the create batch), `meeting_updated_<mid>_<version>_<uid>` (only in the write that raises `scheduleVersion` to `<version>`), `meeting_cancelled_<mid>_<uid>` (only in the cancelling write); from the organizer, to a participant other than the organizer, with `meetingId`. Recipient-only read / mark read / delete, as before.

**Who gets what:** every participant except the organizer, on schedule, on a date/time change, and on cancel; the organizer never gets a `meeting_scheduled` / `meeting_updated` / `meeting_cancelled` notice (the app skips them and the rules refuse `userId == request.auth.uid`). Other edits (title, link, participants) notify no one.

**Phase 13 notes (2026-11-19)**
- New:
  - `features/meetings/data/`: `meeting.dart` (`Meeting`, `MeetingDraft`, `MeetingStatus`, `Rsvp`), `meeting_repository.dart` (schedule = batch; update / cancel = transactions with their notices; `setRsvp`; `delete`; pure `meetingEditChange`), `meeting_payloads.dart`.
  - `features/meetings/application/`: `meeting_timing.dart` (past / today / starting soon, grouping, `meetingDuration`, "Tue, 17 Nov · 3:00 PM"), `meeting_validation.dart`, `meeting_permissions.dart`, `meeting_leave_warnings.dart`, `meetings_providers.dart` (incl. `meetingClockProvider`).
  - `features/meetings/presentation/`: `meetings_screen.dart` (one `MeetingsListBody` for both dashboards), `meeting_form_screen.dart`, `meeting_detail_screen.dart`, `meeting_paths.dart`, `meeting_routes.dart` (shared by both routers) and widgets (card, pills, participant picker, leave warning, info card, participants list, actions, next-meeting card, calendar bar / day list).
  - `core/widgets/time_field.dart` (time-of-day partner of `DateField`).
  - Dev preview: `fakes/preview_meeting_repository.dart` (refuses what the rules refuse; writes notices into the preview center), `mock/mock_meetings.dart`.
- Existing files changed (approved diff, 2026-11-19; 14 files, 14 lines changed in place, the rest added):
  - `firestore.rules` (as above), `app_router.dart` and the preview router (`...meetingRoutes()`), `app_notification.dart` (3 types, `meetingId`), `notification_center_providers.dart` (tap → meeting), `notification_tile.dart` (3 icons), `month_calendar_card.dart` (`meetingDays` + square marker), `calendar_body.dart` (bar on top, day meetings above tasks), preview overrides and catalog. (`project_list.dart` had the card at first; the follow-up restored it exactly.)
  - Tests: one meeting-repository override in `calendar_screen_test.dart` (2×), `projects_overview_test.dart` and the skipped `screenshots_test.dart`.
  - No index, pubspec or shell changes.
- States: every new screen has loading, empty (per tab) and error states; the detail treats a refused read as "You may not be invited to it".
- Dev preview: Admin › Meetings, Schedule meeting, Meeting detail (organizer / invited / cancelled), Edit meeting; Member › Meetings, Meeting detail (participant / past). The preview clock is Mon, 9 Nov 2026, 10:00: "Daily stand-up" is starting soon, "Sprint review" is today.
- Tests: results of the 2026-11-19 run, all in this repo: `flutter analyze` 0 issues; `flutter test` 410 passed, 2 skipped (the known Project Detail issue + one earlier skip), 0 failed (new: `test/meetings/`); rules tests (`npm test`, Java 21.0.13) 152 passing, 0 failing (new: `firestore-tests/test/meetings.test.js`, 38 cases). Final participant cap: **50**, unchanged: one batch (meeting + one notice per participant) passed for schedule, reschedule and cancel at 15, 30 and 50 participants, so no lower cap was needed; 51 is refused by the rules. Verified in the emulator only, not yet against the live project.
- **Deploy step (you run it):** `firebase deploy --only firestore:rules`. No index to deploy.

**Known limitations**
- Removing someone from a project doesn't take them out of its meetings: they keep read access to meetings they were invited to, but can't RSVP (rules) and the organizer's next edit drops them (the form keeps only current members). If that leaves no one besides the organizer, the edit asks for another participant first.
- Participants added by an edit that doesn't change the time get no notice.
- A notice's date/time text is formatted in the organizer's time zone.
- "Starting soon" / "Past" are computed when a screen builds; there's no timer, so an open screen updates on its next rebuild.
- The list loads every meeting you were ever invited to (no paging); fine at team scale.

**Differences from the spec**
- Upcoming / Past are the app's `PillToggle` with counts ("Upcoming (4)"), not Material tabs.
- Participants are mandatory: at least one besides the organizer, who is always added and doesn't count (form and rules, since the 2026-11-19 follow-up).
- The card's date format ("Tue, 17 Nov · 3:00 PM", start time only) is used on meeting screens only; the rest of the app keeps "Nov 17, 2026".
- No "Join" button (`url_launcher` isn't a dependency): "Copy link" only.
- The Calendar's Meetings entry is a button at the top of the body ("All meetings"), not an app-bar icon (decided). (Superseded 2026-11-28: the Meetings card replaces it.)
- `scheduleVersion` added to the data model (decided).
- The selected-day panel shows "Meetings on selected day" only when that day has meetings.

**Follow-up (2026-11-19): card moved off Projects**
- `NextMeetingCard` left `project_list.dart` (the file is back to its pre-Phase 13 state). Content and tap (→ Meetings list) are unchanged; Calendar markers and "All meetings" are unchanged.
- **Admin › Team:** the card is at the very top of the Team body, outside the list's async state, so it shows in **every** state (loading, empty "No team members yet", error with Retry, and the list), with a 16 px gap above the search bar when there is one.
- **Member › My Tasks:** the card is at the top, above the "My Tasks" header, and also on the "No tasks yet" empty state.
- Existing files changed (approved diff): `team_body.dart`, `my_tasks_screen.dart`, `project_list.dart` (restored); tests: `leave_screens_test.dart` and `my_tasks_test.dart` get the meeting-repository override, `projects_overview_test.dart` loses it (back to its pre-Phase 13 state), `meeting_integration_test.dart` checks the card on Team (list with the 16 px gap, empty state, error state), on My Tasks (list and empty state) and that Projects has none for either role.
- Tests: results of the 2026-11-19 run in this repo: `flutter analyze` 0 issues; `flutter test` 415 passed, 2 skipped (the known Project Detail issue + one earlier skip), 0 failed (413 before the two new Team empty / error tests). Rules tests were not re-run (no rules change in this follow-up).

**Follow-up (2026-11-19): simpler meeting form**
- The Schedule / Edit form asks only for, in this order: Title, Project, Date, Meeting time, Meeting link (optional), then Participants last, just above the Schedule meeting / Save changes button. End time, Location and Agenda fields are gone. ("Meeting time" was labelled "Start time" until the field-order change below; it is still the meeting's start, and its error reads "Pick a meeting time".)
- `endAt` is still stored and required (model and rules unchanged): the form sets it to start + `meetingDuration` (60 min, one constant in `meeting_timing.dart`) on create, and on edit whenever the start (date or time) changes. An edit that keeps the start keeps the end it had, so an older meeting with another duration keeps it until its start moves.
- Meeting detail, the list card, the Calendar day list and the notices' detail line show the start only ("Tue, 17 Nov · 3:00 PM"). Starting soon, Today and Past still use `endAt`.
- Agenda and location stay in Firestore for meetings that have them: an edit passes the stored values back unchanged, so they're never erased. The rules accept that (emulator test).
- There is no Join button or join window (no `url_launcher`); the link keeps its Copy link.
- **Participants are mandatory.** The Admin must select at least one participant besides themselves; otherwise "Schedule meeting" is refused with the inline error "Select at least one participant" (it clears as soon as someone is selected). The organizer is still added automatically and doesn't count. On edit the check applies only when the list differs from the stored one, so an older organizer-only meeting can still be renamed, rescheduled or cancelled.
- **Rules:** create requires `participantIds.size() >= 2` (organizer + at least one other); an organizer update requires it only when `participantIds` changes. The preview fake refuses the same.
- **Picker:** the "N of M selected · you are added as organizer" line and its "Select all" button are gone. The organizer shows first as a fixed (non-toggle) "You (organizer)" chip; selected participants stay visible as selected chips.
- **Notifications unchanged:** only the selected participants get `meeting_scheduled` / `meeting_updated` / `meeting_cancelled`, never the organizer (new tests: preview fake across schedule → reschedule → cancel; rules refuse an updated / cancelled notice addressed to the organizer).
- Tests: results of the 2026-11-19 run in this repo: `flutter analyze` 0 issues; `flutter test` 424 passed, 2 skipped (the known Project Detail issue + one earlier skip), 0 failed; rules tests (`npm test`, Java 21.0.13) 155 passing, 0 failing (3 new: 60-minute meeting accepted, moving the start moves `endAt`, an organizer edit keeps a stored agenda and location). The unused helpers `formatMeetingWhen` and `validateMeetingTimes` were removed with their tests.
- Tests after the participants change, results of the 2026-11-19 run in this repo: `flutter analyze` 0 issues; `flutter test` 430 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (6 new: 4 form tests, 2 preview-fake tests); rules tests (`npm test`, Java 21.0.13) 160 passing, 0 failing (5 new in "participants are mandatory"). Against the previous rules, 2 of the new rules tests fail as expected (create with only the organizer; an edit dropping everyone but the organizer). Emulator only, not yet against the live project; deploy with `firebase deploy --only firestore:rules`.
- **Label and field order:** "Start time" is now "Meeting time" (error "Pick a meeting time"), and Participants moved to the end of the form: Title, Project, Date, Meeting time, Meeting link, Participants. The "Select at least one participant" error still shows under the participant chips. UI only: no model, rules or notification change. The "When" heading above Title was removed (it no longer described the section); "Participants" keeps its heading.
- Tests after the label / order change (and the "When" heading removal), results of the 2026-11-19 run in this repo: `flutter analyze` 0 issues; `flutter test` 431 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (1 new: the field-order test, which fails against the previous layout). Rules tests were not re-run (no rules change in this step).

**Follow-up (2026-11-28): Admin nav — Chat tab, Team from Profile, Meetings card on Calendar**
- **Admin nav** (bottom bar and wide sidebar, one list `leaderDestinations`): Projects, Calendar, Chat, Leave, Profile. Calendar moved up one place; Team is no longer a tab; Chat (`Icons.chat_bubble_outline` / `Icons.chat_bubble` when selected) is new. The Member nav is unchanged.
- **Chat** (`/leader/chat`, new `features/leader/screens/chat_screen.dart`, `ChatScreen`): a placeholder with a large bold "Chat" body heading above the empty state "Chat is coming soon". No second app bar under the shell's shared one (decided). No chat logic.
- **Team** (`/leader/team`, same path, class and body): now a top-level pushed route outside the shell; `TeamMembersScreen` wraps `TeamBody` in a Scaffold with the AppBar "Team members" and the back arrow. Opened from the Admin Profile's settings card, a new **"Team members"** row (`Icons.groups_outlined`, chevron) above "Analytics & reports", same style. Member Profile (`/leader/team/:uid`) and its links are unchanged. `authRedirect` is unchanged (Member sessions are still sent away from `/leader/*`).
- **Meetings card:** off the Team body (`team_body.dart` is back to its pre-card content, doc comment updated) and on top of the Calendar body, replacing the "All meetings" bar (`CalendarMeetingsBar` removed; the card opens the Meetings list and has the Schedule button). It shows in every Calendar state: as the first item of the scrolling list, and above the "No projects you lead" empty state, the loading spinner and the error state with Retry. The Member keeps it at the top of My Tasks, unchanged.
- Existing files changed (approved diff): `leader_shell.dart`, `app_router.dart`, `preview_router.dart`, `preview_catalog.dart` (Admin tabs Projects, Calendar, Chat, Leave, Profile; Team is a pushed entry "From Profile"), `team_members_screen.dart`, `team_body.dart`, `calendar_body.dart`, `calendar_meetings.dart`, `next_meeting_card.dart` (doc comment), `profile_settings_section.dart`, `CLAUDE.md` (decision 11, Phase 13 summary). Tests: `navigation_test.dart` (new order; Chat / Team are Admin-only routes), `meeting_integration_test.dart` (card on Calendar: list, empty, error; "All meetings" gone; not on Team; the day-list "3:00 PM" check is scoped to the day tile because the card shows the time too), `calendar_screen_test.dart` (the loading-state test now sets `devicePixelRatio = 1` like the rest of the file: at the default 3× its 390 px view is 130 logical px wide, too narrow for the card), new `test/admin_navigation_test.dart` (bottom-nav labels and Chat icons, sidebar order, Chat placeholder, Profile → Team members with back arrow and no card, no Team row for Members). No calendar test needed `ensureVisible`.
- Tests: results of the 2026-11-28 run in this repo: `flutter analyze` 0 issues; `flutter test` 439 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (431 before; 8 new: 5 in `admin_navigation_test.dart`, 1 route test, 1 net in `meeting_integration_test.dart`, 1 preview smoke entry for Admin › Chat). Rules tests were not re-run (no rules change).

**Phase 13 checklist**

| Item | Status |
|---|---|
| Model + repository + providers | Done |
| Rules (`meetings` + notification types) + emulator tests (incl. 15 / 30 / 50 participants) | Done |
| Meetings list (both dashboards) | Done |
| Schedule / Edit form (+ leave warning) | Done |
| Meeting detail (organizer / participant / read-only) | Done |
| Calendar markers, day panel | Done |
| "Meetings" card: Calendar (Admin), My Tasks (Member) | Done |
| Notifications (3 types, icons, tap → meeting) | Done |
| Dev preview entries (both roles) | Done |
| Deploy rules | **You** (`firebase deploy --only firestore:rules`) |

---

## Chat v1 — direct messages (no mock — spec given 2026-11-28)

**Decided (2026-11-28)**
- 1:1 direct messages only (no groups, no attachments, no push). No notification document per message.
- **Unread = a per-conversation counter** `unreadCounts {uid: int}` (not computed from `lastMessageAt` vs `readAt`, which only gives yes/no; and not a count query per row, which costs reads and isn't live). It arrives with the conversation snapshot, so it is exact, live and free. The rules keep it safe: the sender may raise only the other member's count, by exactly 1, in the write that creates a new message; their own must be 0; on open a member may only set their own count to 0. `readAt {uid: Timestamp}` is kept as well (each member stamps only their own).
- **`lastMessageId`** (added to the spec's model) ties each message to its conversation write: a message can only be created when the conversation (after the write) points at it, and a conversation write must point at a message that is new in the same write, from me.
- **Name search:** `name` is case-sensitive in Firestore and there is no `nameLower`; the query is title-cased word by word ("mo mem" → "Mo Mem") for a `name` prefix query, plus an `emailLower` prefix query; results merged, me excluded, 30 per query. Odd capitalization (e.g. "McKay") must be typed. A `nameLower` field would fix that later (users schema + rules change).
- Chats list: my newest 100 conversations. Messages: newest 30 live; "Load older" (automatic near the top, plus a button) raises the live limit by 30.
- Search field hint: "Search by name or email".

**Data model:** `conversations/{cid}`: `cid` = `dm_` + the two uids sorted, joined with `_` (Auth uids contain no `_`); `type` "dm", `memberIds` [a, b] sorted, `createdAt`, `lastMessage` (≤ 200 preview), `lastMessageAt`, `lastSenderId`, `lastMessageId`, `readAt {uid: ts}`, `unreadCounts {uid: int}`. `conversations/{cid}/messages/{mid}`: `senderId`, `text` (1–2000), `createdAt`. The first message creates the conversation in the same transaction; opening someone with no chat writes nothing.

**Rules (new `conversations` block, before the catch-all; no existing line changed):**
- **Read:** `get` by a member; a missing DM by either of its two people (the screen watches it before the first message); `list` only with `memberIds array-contains me`.
- **Create:** exact keys; `type == 'dm'`; 2 sorted distinct `memberIds` including me; `cid == 'dm_' + a + '_' + b`; the other user exists; `createdAt` / `lastMessageAt` / my `readAt` == `request.time`; `readAt` only mine; `unreadCounts` me 0 / other 1; the new-message tie above; `lastMessage` == the text when ≤ 200 characters, else 1–200 characters.
- **Update (member):** a send (only `last*`, own `readAt` = now, own count 0, other's count = old + 1, the new-message tie) or a read (only own `readAt` = now and own count 0). `memberIds`, `type`, `createdAt` never change. No delete.
- **Messages:** read by members; create by a member with exact keys, `senderId == uid`, text 1–2000, `createdAt == request.time`, and the conversation (after the write) pointing at this message; never updated or deleted.
- **Index:** `conversations (memberIds CONTAINS, lastMessageAt DESC)` in `firestore.indexes.json`.
- The emulator accepted the rules as planned (incl. `?:` in `get`); no syntax changes were needed.

**Chat v1 notes (2026-11-28)**
- New:
  - `features/chat/data/`: `conversation.dart` (`Conversation`, `dmConversationId`, `dmMemberIds`), `chat_message.dart` (`ChatMessage`, text limits, `normalizeMessageText`, `validateMessageText`, `messagePreview`), `chat_payloads.dart` (pure `sendWrites` / `markReadUpdate`), `chat_repository.dart` (`ChatRepository`: list, conversation, messages, `send` transaction, `markRead`), `user_directory_repository.dart` (`UserDirectoryRepository`: paged by name, name / email prefix search; separate from `UserRepository` so its fakes are unchanged).
  - `features/chat/application/`: `chat_providers.dart` (`myConversationsProvider`, `hasUnreadChatsProvider`, `conversationProvider`, `messageLimitProvider`, `chatMessagesProvider`, `chatClockProvider`), `chat_time.dart` (clock, day labels, relative time, `chatItems` with day separators), `new_chat_controller.dart` (paging, debounced search, retry).
  - `features/chat/presentation/`: `chats_list_body.dart`, `new_chat_screen.dart`, `conversation_screen.dart`, `chat_paths.dart`, `chat_routes.dart` (shared by both routers) and widgets (conversation tile, unread badge, message bubble, day separator, composer, messages list).
  - `core/widgets/role_pill.dart` (`RolePill`: Admin / Member via `UserRole.label`).
  - Dev preview: `fakes/preview_chat_repository.dart` (`PreviewChatRepository`, `PreviewUserDirectory`; refuse what the rules refuse), `mock/mock_chats.dart` (Tariq ↔ Hamza, 2 unread for Tariq, Yesterday + Today; Tariq ↔ Ayesha, read; Ayesha ↔ Sara, 1 unread for Ayesha).
  - Rules tests: `firestore-tests/test/chat.test.js` (28 cases).
  - Tests: `test/chat/` (model / id / preview / payloads, time and day separators, preview fake refusals and counters, `hasUnreadChatsProvider` signed out / loading / error / unread, widget tests for the list, empty state, "+" button, New chat search and paging, conversation send / empty blocked / over-long / failed send / first message / Load older / day separators / mark read), `test/support/fake_chat.dart`.
- Existing files changed (approved diff): `chat_screen.dart` (body only: chats list + round "+" FAB "New chat"; class, constructor and route kept), `adaptive_shell.dart` (`dotIndexes`, the bell's Badge style), `leader_shell.dart` / `member_shell.dart` (ConsumerWidget, Chat dot at index 2; Member gets the Chat tab), `app_router.dart` and `preview_router.dart` (`...chatRoutes()`, `/member/chat` tab), `preview_overrides.dart` (chat + directory fakes), `preview_catalog.dart` (Admin: Chat, New chat, Conversation; Member: Chat, New chat, Conversation), `firestore.rules` (new block), `firestore.indexes.json` (one index), `CLAUDE.md`. Tests: `navigation_test.dart` (Member tabs; chat routes per role), `admin_navigation_test.dart` (Badge-wrapped icons, dot, Chat tab content), `screenshots_test.dart` (Member Profile is index 4).
- Fixed while testing: `RolePill` and the unread badge used `Container(alignment: center)`, which stretches to the full width in a `ListTile`'s trailing slot; both now size to their label (`Center(widthFactor: 1)`).
- States: every new screen has loading, empty ("No chats yet", "No people found", "Say hello to …") and error (Retry) states; a failed send keeps the text and shows "Couldn't send. Try again.".
- Tests: results of the 2026-11-28 run in this repo: `flutter analyze` 0 issues; `flutter test` 492 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (439 before; 53 new); rules tests (`npm test`, Java 21) 188 passing, 0 failing (160 before; 28 new in `chat.test.js`, incl. a send with `lastMessageAt != request.time` and a message with `senderId` = the other member, both rejected). Emulator only, not yet against the live project.
- **Deploy (you run it):** `firebase deploy --only firestore:rules,firestore:indexes`. Until the new index is built, the Chats list shows its error state ("requires an index").

**Known limitations**
- Only the newest 100 conversations are listed; unread ones beyond those don't light the tab dot.
- When a message is longer than 200 characters, the rules check only the preview's length (1–200), not that it is the text's prefix (rules have no substring); only the sender can write it.
- Name search is case-sensitive after title-casing (see above).
- "Load older" re-reads the loaded messages when the live limit grows; fine at team scale.
- Sending needs a connection (it's a transaction).
- A member who leaves every project still sees and can use their DMs (chat isn't tied to projects).

**Follow-up (2026-11-28): never spin forever + "Message yourself"**
- **Spinner cause:** Riverpod 3 retries a provider whose stream throws a non-`Error` exception (Firestore `FirebaseException`) up to 10 times (200 ms doubling to 6.4 s, ≈ 38 s), reporting it as `AsyncLoading` meanwhile, so `.when()` showed the spinner while rules / the index weren't deployed.
- **Fix (chat only):** `myConversationsProvider`, `conversationProvider` and `chatMessagesProvider` have `retry: null` (Retry buttons retry manually) and wrap the repository stream in `firstEventWithin(…, 20 s)` (a listen that never answers becomes a `TimeoutException`; later silences are fine). The Chats list and the conversation show the error state first when there's an error and no data; an empty list is "No chats yet". The other `StreamProvider`s in the app still auto-retry (not changed; separate request).
- **"Message yourself":** `dm_<me>_<me>`, `memberIds [me]`, `unreadCounts {me: 0}` always, `readAt {me}`; messages exactly as normal (same subcollection, `lastMessageId` tie, `senderId == me`, 1–2000). `sendWrites` for `me == other` touches no other key (no increment). New chat pins my own profile (from `users/{me}`, best effort) as "Name (You)" on top; search still finds me, first. Chats list: a "You" tile (my initials), preview without "You:", never a badge, sorted by `lastMessageAt`; it and the pinned row open the same `dm_<me>_<me>`. Conversation: AppBar "You", empty state "Message yourself: notes, links, reminders" (the old "You can't chat with yourself" state is gone).
- **Rules (approved text, accepted by the emulator unchanged, incl. the `?:` branches):** new `validNewSelfDm` and `selfSendUpdate`; `create` branches on `memberIds.size() == 1` (self) vs `validNewDm`, `update` on `resource.data.memberIds.size() == 1` (`selfSendUpdate() || readUpdate()`) vs `sendUpdate() || readUpdate()`. Two-person rules unchanged; `memberIds` is in no update whitelist, so neither kind can turn into the other; reads / list / messages stay member-only; `idHasMe` covers `dm_<me>_<me>`.
- Dev preview: Tariq's self chat with 2 notes; Admin › "Conversation: You". The preview fake creates and updates the self chat like the rules (no other key, no "user exists" check for self) and refuses others on my self chat.
- Files changed: `firestore.rules`, `chat.test.js`, `conversation.dart`, `chat_payloads.dart`, `chat_providers.dart`, `new_chat_controller.dart`, `chats_list_body.dart`, `conversation_tile.dart`, `new_chat_screen.dart`, `conversation_screen.dart`, `preview_chat_repository.dart`, `mock_chats.dart`, `preview_catalog.dart`, tests in `test/chat/`, `CLAUDE.md`. No shell, router or other feature changes.
- Tests: results of the 2026-11-28 run in this repo: `flutter analyze` 0 issues; `flutter test` 505 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (492 before; 13 new: permission-denied and failed-precondition list errors with Retry, the 20 s timeout, a failing conversation, `firstEventWithin`, self id / payloads / fake, the "You" tile, the pinned "(You)" row → `dm_admin_admin`, the self conversation, search finds me first); rules tests (`npm test`, Java 21) 198 passing, 0 failing (188 before; 10 new self-chat cases incl. no conversion two-person ↔ self via `memberIds`). Emulator only.
- **Deploy (you run it):** `firebase deploy --only firestore:rules` (no index change in this follow-up).

**Chat v1 checklist**

| Item | Status |
|---|---|
| Model, deterministic id, payloads, repository, directory | Done |
| Rules + index + emulator tests (28) | Done |
| Chats list + "+" (both roles) | Done |
| New chat (paging, name / email search) | Done |
| Conversation (live, Load older, day separators, composer) | Done |
| Unread badge per row + Chat tab dot; mark read on open | Done |
| Member Chat tab (Projects, My Tasks, Chat, Leave, Profile) | Done |
| Dev preview entries (both roles) | Done |
| Never spin forever (no auto-retry, 20 s first-event timeout, error-first states) | Done |
| "Message yourself" (self chat, rules + tests) | Done |
| Deploy rules + index | **You** (`firebase deploy --only firestore:rules,firestore:indexes`) |

---

## Chat groups + WhatsApp-style list (Chat v1.1, spec given 2026-11-28)

**Decided (2026-11-28)**
- **Empty groups allowed** (WhatsApp-like): one document, `lastMessage` / `lastMessageId` `''`, `lastMessageAt` = creation time (so it sorts in the list at once), `lastSenderId` = the creator; the list shows "Group created" (computed, no stored system message). The create rule needs no message tie; every later message has the same `lastMessageId` tie as DMs.
- **Unread in groups = `messageCount` + per-member `readCount`** ("read up to"): unread for me = `messageCount − readCount[me]`. A send: `messageCount` + 1 and my own `readCount` = it; opening: my own `readCount` = the current count. Exact, live, one comparison per check (no loops), a send writes 2 numbers instead of N and can't touch anyone else's entry. Not chosen: per-member +1 counters (rules can't loop over N members), `lastMessageAt > readAt` (a dot only). Trade-off: a busy group's sends contend on one document (the send is a transaction and retries); DMs keep `unreadCounts`, so there are two mechanisms.
- **2–30 members** (me included); `memberIds`, `name`, `createdBy` fixed in v1 (no add / remove / rename / leave).
- **Admin = `users/{uid}.defaultRole == "leader"`** (the field is `defaultRole`, read from the users doc, never from the request); a new `isAdminUser()` in the conversations block (the project rules are untouched). The app's `canCreateGroupsProvider` reads the auth profile's `defaultRole` (false when auth isn't available).

**Data model:** `conversations/{cid}` (auto id, never `dm_…`): `type` "group", `name` (trimmed, 1–50), `memberIds` (2–30, me included), `createdBy`, `createdAt`, `lastMessage`, `lastMessageAt`, `lastSenderId`, `lastMessageId`, `messageCount`, `readCount {uid: int}`. Messages in the same `messages` subcollection.

**Rules (approved text; the emulator accepted it unchanged: `toSet()`, `trim()`, `values().toSet().hasOnly()` and the nested `?:` all compiled):** new `isAdminUser`, `validNewGroup`, `groupSendUpdate`, `groupReadUpdate`; `create` / `update` branch on `type` first (group vs the unchanged self / two-person branches). Reads, list, messages and delete (false) unchanged. No index change (the Groups / Unread filters run in the app).

**UI**
- Chats list: header "Chat" left, 3-dot (`more_vert`, tooltip "More options") right only for Admins with "Create group"; the All / Unread / Groups `ChoiceChip`s directly below (single-select, All default; empty states "No chats yet" / "No unread chats" / "No groups yet"). Rows are flat (no Card, elevation, radius or tint): avatar 52, name bold one line, preview one line ("You: …", in groups "Sender: …", "Group created"), time top-right (highlighted when unread), unread badge on the preview line; a 0.5 px `Divider` inset 80 px (after the avatar) in `onSurface` at alpha 0.12. The "+" FAB and the "You" self tile are unchanged.
- Create group (`/leader/chat/new-group`): "Add members" (same paged list / search as New chat, without me; checkboxes; "N of 29 selected"; removable chips; Next needs ≥ 1) → "New group" (name 1–50, "Members: you + N", Create disabled until valid) → creates and opens the group. Back from the name step returns to the picker, keeping the selection.
- Group conversation (`/leader|member/chat/g/:cid`): AppBar group avatar + name + "N members" (tap → members); other people's bubbles show their first name above the text in their avatar color (`AppColors.avatarColors` by uid), mine on the right without a name; "No messages yet / Say hi to the group" while empty; mark read on open; error-first states.
- Group members (`…/g/:cid/members`): read-only, me first as "(You)", Admin / Member pills.

**Notes (2026-11-28)**
- New: `group_draft_controller.dart`, `create_group_screen.dart`, `group_conversation_screen.dart`, `group_members_screen.dart`, `widgets/group_avatar.dart` (+ `senderColor`, `firstNameOf`); rules tests `chat_groups.test.js` (22); tests `chat_groups_test.dart` (13), `chat_groups_screens_test.dart` (14).
- Changed: `firestore.rules`; chat `conversation.dart` (group fields, `isGroup`, `hasNoMessages`, group unread; DM stored shape unchanged), `chat_payloads.dart` (`newGroup`, `groupSendWrites`, `groupMarkReadUpdate`), `chat_repository.dart` (`createGroup`, `sendToGroup` / `markGroupRead` transactions), `chat_providers.dart` (`ChatFilter`, `filterConversations`, `chatFilterProvider`, `canCreateGroupsProvider`), `new_chat_controller.dart` (`includeSelf`; `groupPickerControllerProvider`), `chats_list_body.dart`, `conversation_tile.dart` (flat row, `ChatDivider`), `message_bubble.dart` / `messages_list.dart` (sender label), `chat_paths.dart`, `chat_routes.dart`; preview `preview_chat_repository.dart` (`isAdmin`, group methods refusing what the rules refuse), `mock_chats.dart` ("Design Team", 4 members, 1 unread for Tariq; empty "QA Sync"), `preview_overrides.dart`, `preview_catalog.dart` (Admin: Create group, Group: Design Team, Group members; Member: Group: Design Team); tests `chat_screens_test.dart` (overrides `canCreateGroupsProvider`), `fake_chat.dart` (`testGroup`, `isAdmin`), `navigation_test.dart` (group routes per role), the payload fixture + `chat_app_payloads.test.js` (group create / send / mark read replayed). No shell, router or pubspec change.
- Tests: results of the 2026-11-28 run in this repo: `flutter analyze` 0 issues; `flutter test` 538 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (507 before; 31 new incl. 4 preview smoke entries); rules tests (`npm test`, Java 21) 229 passing, 0 failing (204 before; 22 in `chat_groups.test.js` incl. a token claiming Admin for a `member` users doc rejected, the creator listed twice rejected, an extra non-member `readCount` key rejected; 3 group app-payload replays). Emulator only.
- **Deploy (you run it):** `firebase deploy --only firestore:rules` (no index change).

**Known limitations**
- No add / remove members, rename, group icon or leaving a group.
- The rules can't check that every listed member is a real user (no loops); the app only offers existing users.
- Groups count toward the newest-100 list; unread ones beyond it don't light the tab dot.
- Two unread mechanisms (DM `unreadCounts`, group `messageCount` / `readCount`).
- "Group created" isn't a stored message (list preview only).
- A busy group's sends contend on one document (transaction retries); sends and mark read need a connection.
- `/member/chat/new-group` isn't a Create group route; it falls through to the 1:1 conversation route with an unknown uid (nothing can be written there).

**Chat groups checklist**

| Item | Status |
|---|---|
| WhatsApp-style list (flat rows, themed hairline dividers) | Done |
| Header 3-dot (Admins only) + All / Unread / Groups chips | Done |
| Group model, payloads, repository (create / send / mark read) | Done |
| Group rules + emulator tests (22) + app-payload replay (3) | Done |
| Create group (picker → name → Create) | Done |
| Group conversation (sender names / colors) + members list | Done |
| Dev preview (groups, fakes refuse what the rules refuse) | Done |
| Deploy rules | **You** (`firebase deploy --only firestore:rules`) |

---

## Home redesign + bottom nav (spec given 2026-11-30; implemented directly, no plan step)

**Decisions (made while implementing, per the brief)**
- **Home** keeps the route paths `/leader/projects`, `/member/projects` and the class `ProjectsOverviewScreen`; tab label "Home", house icon. One scroll view: Leave banner → (Admin) Create box → Projects section → Completed box. The tab no longer has its own Scaffold / FAB (the Create box replaces "New Project").
- **Projects section:** heading "Projects" for both roles (Members used to see "My Projects"), an "N active" chip (non-archived, not overdue = the Active chip's count), "Admin View" for Admins; the All / My Projects toggle and the All / Active / Overdue / Archived chips unchanged (same providers, same behavior). Cards: surface, 20 px radius, a soft theme shadow; the status badge + PRJ code now wrap instead of overflowing at large text.
- **Completed projects:** *(superseded 2026-12-05 by "Mark as completed / Reopen project" below: there is now a `completed` status, and the screen lists Completed + All tasks done + Archived.)* There is no separate completed status (projects are `active` / `archived`; progress comes from tasks). "View record" (now "View") opens a read-only screen (`/…/projects/completed`) with **Finished** (not archived, every task completed, progress 100) and **Archived**, newest deadline first, as the same cards with only "View details" (→ project detail). The main list is unchanged.
- **Leave:** no longer a tab for either role. Same paths as pushed routes (`/leader/leave` "Leave requests", `/member/leave` "My leaves", `/member/leave/new` and `/member/leave/:id`), so notification links (which `push`) keep working. **Admins can now apply for leave too**: "Apply leave" opens the same form at `/leader/leave/new` (Admins are kept out of `/member/*`); approvers are, as before, the leaders of their projects (an Admin who is the only leader of all their projects sees "No approver available"). An Admin's own requests aren't listed anywhere yet (Admins had no Request Leave screen before) — a known gap.
- **Meet tab:** `/leader/meet`, `/member/meet` (`MeetTabScreen`: "Meetings" heading + the existing `MeetingsListBody`; "Schedule meeting" for Admins leading an active project, as on the Meetings list). Detail, form and notification links stay at `/…/meetings/…`. `NextMeetingCard` was removed (Calendar and My Tasks no longer show it; Calendar keeps meeting markers and the day's meetings).
- **Colors:** new `HomeColors` theme extension (box tints light / dark, accents, coral badge with dark text — white on coral is under 3:1 — card shadow); raw values in `AppPalette`. The light page / surface colors were **not** changed.
- **Dark Home design (2026-11-30, the approved Stitch design; replaces the earlier dark-accent and "identical in both themes" box passes):** light stays pastel (navy text / buttons; secondary button white with a navy border). Dark: page `#0E1826`, surfaces `#131F30`, text `#F2F5F8` / `#9FB0C2`, app bar and bottom bar on the page color with white 8 % hairlines (app-wide; `backgroundDark` `#121826` stays for the logo tile); boxes = dark tint + 1 px accent border + near-white title + accent-tinted subtitle + solid accent button with dark text (Leave `#2B2112` / `#8A6A20` / `#D9C79A`, yellow + `#1A1405`; Create `#11271F` / `#2E6B4F` / `#9FD9C2`, mint + `#06261B`; Completed `#12243A` / `#2D5A8C` / `#9CC3E6`, sky + `#06223A`); secondary transparent with a 1.5 px yellow border and `#FFE9A8` text; badge `#FF6B5B` + white bold (2.80:1, as specified); stickers on a white 64 px / radius-16 chip; "N active" chip `#1B2A3D` / `#9FB0C2`; All / My toggle track `#131F30` + .18 border, selected `#1E3350` + white; filter chips selected `#93AFC6` + `#0E1826`, unselected `#131F30` / .25 border / `#C5D2DE`, Overdue `#FF6B5B`; cards `#131F30` + .18 border, Active pill `#12362B` / `#4CD6A8`, progress `#22314A` / mint, due-date chip `#1B2A3D` / `#C5D2DE`, vertical three-dot `#9FB0C2`; nav pill `#1F3047` with white icon / label, unselected `#7F92A6`, Chat dot `#FF6B5B`. In both themes: filter labels "All (2)" / "Active (2)" / "Overdue (0)" / "Archived" (no count bubble; screen readers still hear "Archived, N"), and "Admin View" at the far right of the heading row. All via `HomeColors` (`HomeBoxColors` per box; Projects-area tokens null in light). Tests: `test/home/home_screen_test.dart` ("Home theme tokens").
- **Dark borders, stronger (2026-12-02):** the borders above were too faint on devices. Now cards, the All / My toggle, all chips and the due-date chip (which gained a border) use `#93AFC6` at 35 %; the app bar bottom line and the bottom nav top line use `#93AFC6` at 28 %; the box borders are their accent at 70 % (yellow / mint / sky, so all three read equally). Every Home border is `HomeColors.borderWidth` wide (1.2 px dark, 1 px light; light unchanged) and is drawn on the outermost box (BoxDecoration) or the Material's shape side (painted over the content, outside the clip), so nothing covers it. Tests: "dark borders".
- **Responsive Home (2026-12-02):** breakpoints defined once in `lib/core/responsive.dart` (`LayoutSize`: compact ≤ 360, medium < 700, wide ≥ 700, expanded ≥ 1000; `ContentWidth.single` 720 / `.grid` 1120; `CenteredContent`; gutters 16 phone / 24 wide). Home: centered at 720 (2-column card grid up to 1120 at ≥ 1000 px, boxes full width); Leave buttons **always** side by side at equal width in one row (10 px gap, min height 44; a follow-up removed the short-lived stacked fallback: labels stay on one line and scale down slightly with `FittedBox` instead); Create / Completed button under the text (full width) when the title wouldn't fit in two lines beside it; dark sticker chip 56 px on compact; the card's "Progress" label ellipsizes before the percentage could overflow (it did at 320 px × 1.5). Also centered with the shared helper: Completed projects (720, wide gutters) and the Chat list (720, was 640); Profile header: 72 px avatar on compact, email up to 2 lines, pencil always on screen. The side rail / bottom nav switch is unchanged (700 px). Tests: "responsive Home" (320 / 360 / 411 / 800 / 1200 px × 1.0 / 1.5 × light / dark × Admin / Member = 40 no-overflow runs, one-row equal-width Leave buttons at 320 / 360 / 411 / 800 px × 1.0 / 1.3, grid at 1200 px) and "Profile header at 320 px".
- **Leave screens restyle (2026-12-08):** the dark line on top of My leaves' "Remaining" card was the old `highlight` stripe (a 3 px `colorScheme.primary` `Container` above the content in `_Tile`); removed, all three cards are now built identically. New `LeaveColors` theme extension (`used` mint / `remaining` sky / `pending` butter `LeaveStatColors`; light `#D8F5EA`+`#2FA37F`+`#157A5A`, `#DCEFFC`+`#3B8FC4`+`#1F5F8F`, `#FFF3C4`+`#D9A81E`+`#8A6A00`; dark `#11271F`+mint 60 %+`#4CD6A8`/`#9FD9C2`, `#12243A`+sky 60 %+`#5BB8F0`/`#9CC3E6`, `#2B2112`+yellow 60 %+`#FFC93C`/`#D9C79A`). `LeaveStatCard`: 20 px radius, 1.2 px border, card shadow, icon (event_available / hourglass / schedule), label, big bold number (FittedBox, `formatDays`, so 0.5 shows), "days" or "of N days" under Remaining (sum of the Casual + Sick + Emergency allowances); equal width / height (`IntrinsicHeight`), 12 px gaps. My leaves: full-width primary "Request Leave" (50 px, 14 px radius, icon); "My requests" with an "N total" `LabelPill`; request cards as `ShadowCard` with the Home card shape (type icon + chip, colored status pill, dates, working days, one-line italic reason; tap → detail unchanged); empty state = the `leave.png` `StickerImage` (96 px, pastel fallback) + "No leave requests yet" / "Requests you send show up here with their status."; `CenteredContent` (720), 16 px gutters, 40 px bottom, `Clip.none`. Status pills: Pending moved from the blue in-progress colors to the amber `statusBlocked*` (Approved green, Rejected red outline unchanged). Request Leave form: the balance banner uses the Remaining (sky) colors with its border; content width 640 → 720. Admin Leave requests: decision cards → `ShadowCard` (Home card shape), "N Pending" chip amber, width 640 → 720, `Clip.none`. Behavior unchanged; no rules / data change. Tests: new `test/leave/leave_ui_test.dart` (13: identical card structure with no stripe, equal sizes and gaps, green / blue / yellow tokens light + dark, numbers / labels / 0.5 / "of 21 days", status pill colors, one-line reasons, button shape, 720 centering, sticker empty state + fallback, 320 px × 1.3 light / dark for My leaves and Admin management); existing leave tests unchanged and passing. `flutter analyze` no issues; `flutter test` 990 passing, 2 skipped (pre-existing).
- **Light theme balance + green "N active" chip (2026-12-08, third pass), supersedes the light values in the next two bullets:** light page `#EFEBE4` (too grey) → soft warm off-white `#F6F3EE`; light `card` navy 20 % blur 24 y 10 + 12 % blur 6 y 2; light `soft` navy 15 % blur 12 y 4 + 8 % blur 3 y 1; light card edge navy 12 %. The light All / My toggle track and the unselected filter chips are now white (`HomeColors.light` `toggleTrack` / `chipBackground`) with the 12 % edge (`toggleBorder` / `chipBorder`) and the soft shadow; unselected toggle text `#5B6B7D`. New `HomeColors.activeChip*` tokens (both themes; `countChip*` removed): light mint `#D8F5EA` fill, bold `#157A5A` text (4.6:1), `#2FA37F` dot, `#2FA37F` 35 % border; dark `#12362B` / `#4CD6A8` text + dot (7.2:1) / `#4CD6A8` 35 % border. `LabelPill` gained optional `dot` and `border`; the chip stays 24 px high; "Admin View" unchanged. The chip only appears in Home's Projects heading (`ProjectsHeader`, Admin and Member; the Completed projects screen has no such chip). Contrast on `#F6F3EE`: muted 4.9, error 5.3, primary text 14.1, navy 10.9, accent 5.0 (all also ≥ 4.5 on white). Pastel boxes, app bar (navy) and bottom bar are unchanged and still read on the lighter page. Dark unchanged. Tests: updated token / box-shadow / edge values; new "light toggle / chips and the green N active chip" group (white toggle + chips with the edge, active chip fill / text / dot / border / height light + dark, light contrast); the 320 px × 1.3 no-overflow tests kept. `flutter analyze` no issues; `flutter test` 977 passing, 2 skipped (pre-existing).
- **Stronger light shadows (2026-12-08, second pass), supersedes the light values in the next bullet:** light page `backgroundLight` `#F7F9FC` → warm `#EFEBE4` (also `surfaceContainer`: toggle / role-toggle track); light `card` navy 26 % blur 28 y 12 + 16 % blur 8 y 3; light `soft` navy 20 % blur 14 y 5 + 10 % blur 3 y 1 (now on unselected chips only; the selected chip keeps its fill); light card edge navy 14 % (was 8 %). Contrast on the new page: light `textSecondary` `#64748B` → `#5B6B7D` (4.0 → 4.6:1) and `error` `#DC2626` → `#C42020` (4.1 → 4.9:1); primary text 13.2:1, navy 10.2:1, accent 4.7:1. Dark unchanged. Verified painting: every token sits on the outermost box (HomeBox `Container`, ProjectCard outer `DecoratedBox` above an elevation-0 `Material`, `ShadowCard` outer `ShapeDecoration` with the clip only on the inner transparent `Material`, PillToggle track, chip `DecoratedBox`); no clipping ancestor (Home list and chip row `Clip.none`). Needed fixing: project detail's task loading / message cards (still plain `Card` → `ShadowCard`), the chip row (8 → 12 px vertical), the notification list top padding (12 → 16). Found by the new tests: `TaskCard` overflowed at 358 px ("Unassigned" footer) and at 320 px × 1.3 (pill row) → footer texts shrink with ellipsis, the badges / priority row is a `Wrap`, and `StatusPill` scales its content down as a last resort. Tests: token values incl. background, chip shadows (unselected only), chip row padding, Completed projects cards, task + summary cards, 320 px × 1.3 light / dark. `flutter analyze` no issues; `flutter test` 973 passing, 2 skipped (pre-existing).
- **Visible shadows (2026-12-08), supersedes the shadow values below:** new `AppShadows` theme extension (`card` light navy 16 % blur 22 y 8 + 10 % blur 6 y 2, dark black 55 % blur 24 y 10 + 35 % blur 6 y 2; `soft` light navy 12 % blur 12 y 4, dark black 45 % blur 14 y 5; `cardOutline` light-only navy 8 % 1 px). Home boxes use `card` (dark boxes keep the accent glow); project cards use `card` + the light edge (`HomeColors.cardShadow` removed); the All / My Projects toggle (`PillToggle.shadows`) and filter chips use `soft`; the chip row got 8 px vertical padding and `Clip.none`. New `ShadowCard` (outer `ShapeDecoration` shadow, edge as foreground decoration, inner transparent `Material` clips the content) replaces `Card` in meeting cards, the Live meeting card, notification tiles, task cards, My Tasks, calendar task tiles, project summary / members cards, Team rows and the Member profile task cards. Chat rows and Settings rows stay flat. Tests: `test/core/shadow_card_test.dart` (tokens on `ShadowCard`, meeting / notification cards, chat + Settings rows without shadow, 320 px × 1.3), `home_screen_test` "elevation tokens" (project card, toggle, chips light / dark, chip row padding, 320 px × 1.3 Admin + Member) and updated box-shadow / light-border expectations. Results: `flutter analyze` no issues; `flutter test` 969 passing, 2 skipped (pre-existing).
- **Home box borders + shadows (2026-12-02):** light boxes get a visible 1.2 px border in a deeper shade of their own color (Leave `#D9A81E`, Create `#2FA37F`, Completed `#3B8FC4`; backgrounds, text and buttons unchanged); all three boxes get shadows in both themes via `HomeBoxColors.shadows` on the outermost `BoxDecoration` (20 px radius): light two navy layers (`#27374D` 10 % blur 16 y 6, 6 % blur 4 y 1), dark black 45 % (blur 20, y 8) plus a 12 % glow of the box accent (blur 18, y 4). Dark borders are unchanged. The Home `ListView` uses `Clip.none` so the shadows (wider than the 16 px phone gutter) aren't cut at its edges; the app bar and bottom nav still paint above scrolled content. Tokens: `HomeBoxColors.border` / `borderWidth` / `shadows`, raw values in `AppPalette` (`*BorderLight`, `boxShadow*`, `*Glow`). Tests: "box borders and shadows".
- **Stickers:** `assets/leave.png`, `assets/newProject.png`, `assets/completeProject.png` (your files, unchanged), registered one by one in `pubspec.yaml` (no folder entry, so `Logo.png` isn't listed twice); shown only through `StickerImage` (falls back to a pastel circle + icon).
- **Narrow screens:** box buttons are capped (118 px) so labels wrap to two lines; verified at 360 px with text scale 1.3 in light and dark for both roles.

**Files**
- New: `core/widgets/sticker_image.dart`; `features/home/presentation/home_paths.dart` (`completedProjectsPath`, `HomeStickers`), `home_routes.dart` (Leave pushed routes + Completed), `widgets/home_box.dart`, `widgets/home_boxes.dart` (`LeaveBanner`, `CreateProjectBox`, `CompletedProjectsBox`); `features/projects/application/completed_projects.dart`; `features/projects/presentation/completed_projects_screen.dart`; `features/meetings/presentation/meet_tab_screen.dart`; tests `test/home/home_screen_test.dart` (17).
- Changed: `app/theme.dart` (`AppPalette` accents, `HomeColors`, registered in both themes), `pubspec.yaml` (3 assets), `leader_shell.dart` / `member_shell.dart` (tabs), `app_router.dart` + `preview_router.dart` (`...homeRoutes()`, Meet tabs instead of Leave tabs), `projects_overview_screen.dart` (Home), `project_list.dart` (non-scrolling section; public `ProjectListItem` with `readOnly`), `projects_header.dart` ("Projects" + "N active"), `project_card.dart` (restyle, wrapping header), `leave_paths.dart` (`applyLeavePath`, `leaveManagementPath`, `myLeavesPath`), `leave_requests_screen.dart` / `request_leave_screen.dart` (Scaffold + AppBar, now pushed), `calendar_body.dart` / `my_tasks_screen.dart` (card removed), `preview_catalog.dart` (Home, Meet, Leave requests, Apply leave, My leaves, Completed projects). Removed: `meetings/presentation/widgets/next_meeting_card.dart`.
- **Existing tests adjusted:** `test/navigation_test.dart` (tab labels; new redirect tests for Meet / Leave / Completed per role), `test/admin_navigation_test.dart` (tab labels ×2; the old-Team-page test lost its `NextMeetingCard` assertion), `test/projects/projects_overview_test.dart` (the two empty-state tests: Create box instead of "New Project" buttons, heading "Projects" for Members), `test/meetings/meeting_screens_test.dart` (the 5 next-meeting-card tests → 3 Meet tab tests), `test/meetings/meeting_integration_test.dart` (the Calendar "card replaces the bar" test → "no card any more"; the card group → "no card on My Tasks / Home"), `test/meetings/meeting_test_harness.dart` (Meet tab routes).
- Tests: results of the 2026-11-30 run in this repo: `flutter analyze` 0 issues; `flutter test` 635 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (618 before). The overflow tests failed on the first run (the card header row and the box buttons at 360 px / 1.3) and pass after the fixes. No Firestore rules or index change (none needed); `npm test` not re-run.

**Known limitations**
- An Admin's own leave requests (now possible from Home) have no list screen yet.
- Completed = finished (100 % of tasks) + archived; a project with no tasks never counts as finished.
- The page background stays the app's existing color (see Colors above).

---

## Settings list redesign + new options (spec given 2026-11-28)

**Decided (2026-11-28)**
- **Layout (Instagram-settings style)** below the unchanged profile header: section headers (`labelSmall`, `onSurfaceVariant`), flat rows (`SettingsRow`: outlined icon, title, optional subtitle, chevron; 16 px padding, ≥ 56 px; no card / background), `onSurface` alpha 0.12 dividers only between sections, Sign out as a red text row at the bottom (the same confirm dialog, now `confirmAndSignOut`, shared with `SignOutButton`).
- **Visibility (stored role, `isAdminSessionProvider`):** Admin — Appearance, Team members, Analytics & reports, Monthly leave, Change password, Sign out. Member — Appearance, Monthly leave (own), Change password, Sign out.
- **Team members:** a new all-users list (`/leader/settings/team`) on the existing users directory (paged 30 by name, name / email search; no new query), sorted **by name** (paging makes "Admins first" unreliable); each row: avatar, name, stored-role `RolePill`, `OnLeaveBadge` from `onLeaveTodayProvider`; tap → Member Profile. The old project-team page `/leader/team` keeps its route but is **not linked** (decided).
- **Monthly leave:** working days as the app counts them (Mon–Fri minus holidays; half day 0.5), each request clipped to the month. **Admin = the requests they're an approver on** (`approverLeaveRequestsProvider`; the leave rules let an Admin read nothing more — no rules change); Member = their own.
- **Change password:** `AuthRepository.changePassword` (re-authenticate with `EmailAuthProvider.credential`, then `updatePassword`) and `hasPasswordProvider`; the register password policy; errors mapped (wrong / invalid current → under Current; weak → under New; recent login, network, too many → under the form); only the code is logged.
- **Meeting records:** built here, later removed with the recording feature (see "Meeting recording removed").

**Rules:** a `meetingRecords` block was added here (removed 2026-12-08 with the recording feature).

**Notes (2026-11-28)**
- New: `profile/presentation/` `settings_paths.dart`, `settings_routes.dart`, `appearance_screen.dart`, `change_password_screen.dart`, widgets `settings_list.dart`, `settings_row.dart`; `auth/application/session_role_provider.dart`; `leave/application/monthly_leave.dart`, `leave/presentation/monthly_leave_screen.dart`; `team/presentation/all_members_screen.dart`; tests `test/settings/` — `settings_logic_test.dart`, `settings_screens_test.dart`. (The Meeting records files added here were removed on 2026-12-08.)
- Changed: `profile_screen.dart` (settings area → `SettingsList`), `profile_settings_section.dart` (**removed**, replaced by `SettingsList`), `sign_out_button.dart` (`confirmAndSignOut`), `auth_repository.dart`, `password_policy.dart` (comment), `app_router.dart` + `preview_router.dart` (`...settingsRoutes()`), preview `preview_auth_repository.dart` (current password "Secret123!"), `preview_overrides.dart`, `preview_catalog.dart` (Admin: Appearance, Team members (all), Monthly leave, Change password; Member: Appearance, Monthly leave, Change password); test support `fake_auth.dart` (`hasPasswordProvider`, `changePassword`, `currentPassword`, `changePasswordErrorCode`); `navigation_test.dart` (settings routes per role).
- Fixed while testing: the Settings list read `hasPasswordProvider` once (`ref.read`), so if it built before the session restored, Change password stayed disabled; it now rebuilds when the signed-in user changes.
- **Existing tests adjusted:** `test/admin_navigation_test.dart` (the Profile "Team members" tests used the removed `ProfileSettingsSection`: now `SettingsList`, the row opens the all-users list; a new test keeps the old `/leader/team` page covered) and `test/profile/profile_screen_test.dart` (one assertion: the "Theme" row is now "Appearance").
- Tests: results of the 2026-11-28 run in this repo: `flutter analyze` 0 issues; `flutter test` 618 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (568 before; 50 new incl. 9 preview smoke entries); rules tests (`npm test`, Java 21) 247 passing, 0 failing (237 before). Emulator only.
- **Deploy (you run it):** `firebase deploy --only firestore:rules` (no index change).

**Known limitations**
- An Admin's Monthly leave covers only the requests they're an approver on (the leave rules), not everyone's leave.
- Team members is sorted by name (not Admins first) because of paging.
- Change password isn't available for Google-only accounts (shown disabled with the reason).
- The old `/leader/team` page is unlinked (route kept).

**Settings checklist**

| Item | Status |
|---|---|
| Settings list (sections, flat rows, themed dividers, red Sign out) | Done |
| Appearance | Done |
| Team members (all users, pills, On leave, search) | Done |
| Monthly leave (Admin / Member, month switch, per person) | Done |
| Change password | Done |
| Meeting records | Removed 2026-12-08 (with recording) |
| Dev preview entries (both roles) | Done |
| Deploy rules | **You** (`firebase deploy --only firestore:rules`) |

---

## Profile redesign + profile photo (spec given 2026-11-28)

**Decided (2026-11-28)**
- **Option A:** the photo is a small JPEG as base64 in `users/{uid}.photoB64` (≤ 20,000 chars, rules-capped). No Firebase Storage, no Blaze plan, comes with Firestore's offline cache; one users read gives name + photo. Trade-off: users docs grow by ~6–14 KB with a photo, so a 30-person users page reads ~200–400 KB more. (Option B, Storage + `photoUrl`, needs the Blaze plan for a new bucket, `storage.rules`, a `firebase.json` change and an image cache; not chosen.)
- **Dependencies:** `image_picker ^1.2.4` (resolved 1.2.4; official, gallery on Android / web / Windows, native pre-shrink to ≤ 1024 px) and `image ^4.12.0` (resolved **4.13.1**, the newest version the caret allows; pure Dart; JPEG encoding — `dart:ui` only encodes PNG, and a 160 px PNG is ~30–50 KB, over the cap). No Android manifest change (the system Photo Picker on API 33+, `GET_CONTENT` below; no storage permission). iOS would need `NSPhotoLibraryUsageDescription` (not a target).
- **Lookup:** `userPhotoProvider(uid)` — mine follows the session profile (an upload shows at once); anyone else is read once per session (`fetchMany([uid])`, no back-fill write), kept alive, no auto-retry, 15 s timeout; a missing doc / error / timeout is null (initials).

**Rules (approved text; the emulator accepted it unchanged — the `matches()` regex on a 20,000-char string ran without trouble):** `users/{uid}` `allow create, update` split: create refuses `photoB64`; update adds `photoOk()` (missing, or a string ≤ 20,000 matching `^/9j/[A-Za-z0-9+/]+={0,2}$`) and `photoOnlyChange()` (a write touching `photoB64` touches nothing else). Everything else in the block is unchanged.

**UI**
- Profile header (both roles, flat): 88 px avatar left with a camera badge (tap → bottom sheet "Choose from gallery" / "Remove photo", the latter only with a photo); name (bold `titleLarge`), email (muted), `RolePill` stacked on the right; pencil far right ("Edit name" dialog, "Enter your name" when empty, as on register). Removed from the screen: Name / Email / Default role fields, the skill-tags editor (the field stays in the model / Firestore; `skill_tags_editor.dart` kept, unused) and Save. A hairline, then `ProfileSettingsSection` unchanged.
- Upload: progress ring over the avatar (disabled) while saving; "Profile photo updated" / "Profile photo removed"; "Couldn't update your photo." with Retry (re-uses the processed image, no new pick); "Couldn't use that image. Try another photo." for an unreadable file; the real cause is `debugPrint`ed.
- Shared avatar: `UserAvatar.user(appUser)` / `UserAvatar.maybeUser(...)` / `UserAvatar(uid:, name:)` (lookup); decoded once into `AvatarImageCache` (uid + hash, max 200), drawn with `gaplessPlayback`; the ring is a foreground decoration (same look as before). Group chats get a 28 px avatar beside other people's messages (not mine, not in 1:1).

**Call sites** (all were already `UserAvatar` / `AvatarStack`): `.user` — app bar, Profile header, New chat, Create-group picker rows + chips, group members, add-member search, "Who can help?", Team rows, Member Profile; `.maybeUser` — Chats list 1:1, 1:1 conversation AppBar, project members list, task info assignees; lookup — group bubbles, project card / task card `AvatarStack`, assignee picker, comments, history, leave approval, meeting participants list + picker. Notifications show type icons (no people).

**Notes (2026-11-28)**
- New: `profile/application/profile_photo.dart` (pipeline, picker / processor providers, `ProfilePhotoController`), `profile/application/profile_photo_payloads.dart`, `profile/presentation/widgets/profile_header.dart`, `profile_photo_sheet.dart`, `edit_name_dialog.dart`, `auth/application/user_photo_provider.dart`, `dev_preview/mock/mock_photos.dart` (generated 160 px JPEGs for Hamza and Sara; the preview's gallery returns a generated 400×300 JPEG); rules tests `users_photo.test.js` (8); tests `test/profile/profile_photo_test.dart` (10), `profile_screen_test.dart` (8), `photo_everywhere_test.dart` (6), `test/core/user_avatar_test.dart` (6).
- Changed: `pubspec.yaml` / `pubspec.lock`, `firestore.rules`, `app_user.dart` (`photoB64`, `copyWith(photoB64:, clearPhoto:)`), `user_repository.dart` (`setPhoto`, `removePhoto`), `auth_controller.dart` (`updatePhoto`, `removePhoto`), `user_avatar.dart`, `profile_screen.dart`, `protrack_app_bar.dart` and the call sites above, `messages_list.dart` (group sender avatar), preview `preview_user_repository.dart` (photo set / remove, refuses what the rules refuse), `preview_overrides.dart` (people with photos, picker override), `preview_catalog.dart` (Profile note); test support `fake_auth.dart` (`FakeUserRepository.setPhoto` / `removePhoto`, `photoError`, `photoCalls`). No existing test needed adjusting.
- Tests: results of the 2026-11-28 run in this repo: `flutter pub get` OK; `flutter analyze` 0 issues; `flutter test` 568 passed, 2 skipped (the known Project Detail preview issue + the on-demand screenshot script), 0 failed (538 before; 30 new); rules tests (`npm test`, Java 21) 237 passing, 0 failing (229 before; 8 new incl. exactly 20,000 chars accepted / 20,001 rejected). Emulator only.
- **Deploy (you run it):** `firebase deploy --only firestore:rules` (no index change, no Storage).

**Known limitations**
- Other people's photos are read once per session: a change shows on their next app start for others (mine updates at once).
- Heavier users reads (see above); gallery only (no camera), center-crop (no manual crop); HEIC on the web depends on the browser.

**Profile photo checklist**

| Item | Status |
|---|---|
| Profile header (photo left; name, email, pill right; pencil) | Done |
| Skill tags / Save / form fields removed (data kept) | Done |
| Pipeline (crop, 160 px, JPEG ≤ 20,000 chars) + upload / remove / retry | Done |
| Rules + emulator tests (8) | Done |
| Shared `UserAvatar` with photo + cache, used everywhere | Done |
| Dev preview photos + picker | Done |
| Deploy rules | **You** (`firebase deploy --only firestore:rules`) |

---

## In-app video meetings — LiveKit (spec given 2026-12-02; implemented directly, no plan step)

Meetings could only be scheduled, with an optional external link. Now a meeting can be a video / audio call inside ProTrack. Setup, the run command and the security note are in `docs/MEETING_SETUP.md`.

- **Config (never committed):**
  - `LiveKitConfig` reads `LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` and optional `LIVEKIT_TOKEN_URL` with `String.fromEnvironment`, from `flutter run --dart-define-from-file=livekit.local.json`.
  - `livekit.local.json` is git-ignored; `livekit.local.example.json` has placeholders.
  - Missing config: Join / Start / "Start instant meeting" say "Video meetings are not configured", and the call route shows the same.
- **Tokens:** `MeetingTokenProvider`.
  - `DevLocalTokenProvider` (when there's no token URL) signs an HS256 JWT in the app:
    - claims: `iss` = key, `sub` / `jti` = uid, `name`, and `video {roomJoin, room: meetingId, canPublish, canSubscribe, canPublishData}`;
    - valid 2 h;
    - prints a one-time debugPrint "API secret is inside the app: development only".
  - `HttpTokenProvider` POSTs `{meetingId}` with `Authorization: Bearer <Firebase ID token>` and expects `{token}`.
  - Both are Riverpod providers (`meetingTokenProvider`), overridable.
- **Room abstraction:** `MeetingRoomController` (no SDK types in widgets).
  - `LiveKitRoomController`: `Room` + `EventsListener`; the lobby's camera track is published on connect through `FastConnectOptions`.
  - `FakeMeetingRoomController`: tests and the dev preview.
  - The SDK (flutter_webrtc) asks for camera / mic permission. A refusal becomes "Camera or microphone access was denied…".
- **Data + rules:**
  - `meetings/{mid}.inApp`: bool; written only on create; immutable, never added or removed.
  - `startedAt`: set once by the organizer, = `request.time`, in-app only.
  - Both are in the key whitelist with type checks; `startedAt` is never set on create.
  - Participants still change only their own `rsvp`.
  - `MeetingDraft.toMap` writes `inApp` only on create and drops the link for in-app meetings.
  - `MeetingRepository.markStarted` (transaction, no-op if already set) is mirrored in `PreviewMeetingRepository`.
  - Emulator tests: 8 new cases in `meetings.test.js` ("in-app meetings: inApp and startedAt").
- **Join window** (`meeting_join.dart`): 10 min before `startAt` → `endAt` + 30 min, not cancelled, organizer or participant only.
  - That's a UI check; the token server enforces it for real.
  - Room name = meeting id.
- **Screens:**
  - Schedule form "Meeting type" (In ProTrack default / External link + link field; fixed when editing).
  - Meet tab "Start instant meeting" (`/leader/meetings/instant`):
    - project + participants (same picker) + optional title, default "Instant meeting";
    - now → now + 60 min;
    - `meeting_scheduled` notices;
    - opens the call as host.
  - "In ProTrack" pill and Join / Start meeting (disabled with a reason) on cards and detail; "Video call in ProTrack" instead of the link row.
  - The call screen `/meeting/:mid/call` (top-level, no bottom nav, always dark):
    - lobby;
    - adaptive grid, self-view, control bar, participants sheet (Host, Admin / Member pills from the project role, mic / camera state);
    - connecting / reconnecting / failed (Retry) / disconnected (Retry) / ended states.
- **Host:**
  - "End meeting for everyone" (leave sheet) sends the data message `meeting-ended` (topic `protrack`), then leaves.
  - "Ask to mute" sends `mute-request` to one person.
  - Clients obey only messages from the organizer; it's a request, and a modified client could ignore it.
  - The host's first join stamps `startedAt`.
- **Screen awake:** no plugin. `ScreenAwake` uses a `protrack/screen_awake` method channel (`MainActivity`, `FLAG_KEEP_SCREEN_ON`) on Android and `navigator.wakeLock` on web via `dart:js_interop`. Failures are ignored.
- **Android:**
  - Manifest permissions: INTERNET, CAMERA, RECORD_AUDIO, MODIFY_AUDIO_SETTINGS, ACCESS / CHANGE_NETWORK_STATE, BLUETOOTH (≤ 30), BLUETOOTH_ADMIN (≤ 30), BLUETOOTH_CONNECT.
  - Camera features are `required="false"`.
  - minSdk stays `flutter.minSdkVersion` (livekit_client needs 21+).
- **Token server (optional, not deployed):** `server/livekit-token/` (Express + firebase-admin + livekit-server-sdk).
  - Verifies the ID token and checks organizer / participant, not cancelled, in-app and the join window.
  - Identity = uid, name from `users/{uid}`.
  - The README covers local run and Render / Railway / Cloud Run / Functions (Blaze).
  - `.gitignore`: `server/**/node_modules`, `.env`, service-account JSON.
- **Dependencies:** `livekit_client` ^2.14.0, `dart_jsonwebtoken` ^3.4.1, `http` ^1.6.0 (already transitive).
- **Dev preview:**
  - "Design huddle" (in-app, live at `mockToday`); "Security rules walkthrough" is now in-app (Join opens Thursday).
  - Entries: Start instant meeting, Meeting detail in-app (host / join), Call: lobby, Call: in call (Admin / Member), Call: participants sheet, all on the fake room with 3 mock people.
- **Tests:**
  - `meeting_call_logic_test.dart`: join window, room name, token claims with dummy keys, config missing, provider choice, model / draft, `markStarted`, signals.
  - `meeting_call_screens_test.dart`:
    - Join / Start / disabled states on detail and list;
    - instant meeting flow;
    - meeting type;
    - lobby toggles and permission message;
    - connect / Retry;
    - grid sizes and controls;
    - host vs Member leave;
    - signals, participants sheet, reconnecting;
    - no overflow at 320 / 800 / landscape.
  - Two existing form tests adjusted: the field order now has "Meeting type" where the link was, and "link format" picks External link first.
- **Known limits:**
  - Host moderation is client-side.
  - Screen share is web only.
  - No recording (removed 2026-12-08, see "Meeting recording removed").
  - The dev token provider is for development only.

## Meetings: cancel = delete + "New" speed-dial (spec given 2026-12-02; implemented directly)

- **Cancel = delete (before the start):**
  - **When it's offered:** only to the organizer, while `startAt` is in the future and (in-app) nobody has started the call (`canCancelMeeting`; `MeetingPermissions.canCancel`). Started or past meetings have no Cancel; an ongoing in-app call uses "End meeting for everyone".
  - **What it does:** `MeetingRepository.cancel` deletes `meetings/{mid}` and, in the same transaction, writes one `meeting_cancelled_<mid>_<uid>` per participant, never the organizer. The payloads come from `meetingCancelWrites`.
  - **Self-contained notices:** they carry `meetingTitle` and `meetingStartAt` (all meeting notices now do), so they render without the meeting.
  - After success the detail screen closes, with the SnackBar "“Title” was deleted. Participants were notified."
- **Nothing "Cancelled" in the UI:** `MeetingCancelledPill`, the strike-through, the "Meeting cancelled" join hint, the "This meeting was cancelled." note are gone.
- **Old data:**
  - Docs saved as `status: cancelled` are filtered in one place: `visibleMeetings` / `visibleMeeting` in `meetings_providers.dart`, used by `myMeetingsProvider` and `meetingProvider`. Lists, calendar markers, detail, records, call and next-meeting all read through those.
  - `Meeting` still parses the status.
  - Opening the Meet tab calls `deleteMyCancelledUpcoming(uid)`. Best effort and silent, it deletes my own cancelled docs that haven't started, under the same delete rule.
- **Deleted meetings:**
  - The detail screen (and the call / edit routes) shows "This meeting no longer exists" with a Back button.
  - The rules allow `get` of a missing meeting, so this isn't a permission error.
  - A `meeting_cancelled` notice opens nothing and shows "“Title” was cancelled"; it's marked read.
  - Other meeting notices for a gone meeting open the "no longer exists" page.
- **Rules:**
  - Delete: organizer, `startAt > request.time`, no `startedAt`.
  - Organizer updates keep `status == 'scheduled'` (no cancel by update).
  - `meeting_cancelled` create (`meetingCancelledNotice`):
    - checks the pre-delete doc via `get()`: organizer, project, recipient in `participantIds`, `meetingTitle == title`, `meetingStartAt == startAt`;
    - plus `!existsAfter(meeting)` and the fixed id.
  - The whitelist gains `meetingTitle` / `meetingStartAt`, allowed on meeting types only.
  - Tests in `meetings.test.js`:
    - the date fixtures are now next year;
    - the cancel cases were rewritten as delete batches;
    - a new "cancel = delete" group: upcoming delete + notices accepted; participant / other Admin refused; started / ongoing / past / host-joined refused; non-participant and organizer notices refused; notice without the delete refused; bad snapshot or id refused.
- **"New" speed-dial (Meet tab, Admins leading an active project; Members get nothing):**
  - `SpeedDialFab` in `core/widgets/speed_dial_fab.dart` replaces the two stacked FABs.
  - Behaviour:
    - The menu is a `showGeneralDialog` popup with a 32 % scrim, anchored over the FAB.
    - Animation: 180 ms; "+" rotates 45° to "x"; the options fade and slide in.
    - Options, top to bottom: "Start instant meeting" (video-call icon), then "Schedule meeting" (calendar icon). They are pills in the FAB colors whose labels ellipsize.
    - The scrim, the "x" or back closes it. An option closes it, then runs.
  - Accessibility: Semantics labels and tooltips.
  - Checked at 320 px × text 1.0 / 1.3, light and dark.
- **Also fixed:** the meeting card's project / participants row is now a `Wrap`. It overflowed by 36 px at 320 px × 1.3.
- **Tests:**
  - New `meeting_cancel_and_new_test.dart`:
    - filtering (through the real providers), calendar, the cancel payload, `canCancelMeeting` / permissions;
    - cancel deletes (gone from the list, no "Cancelled"); no Cancel once started / host joined;
    - old docs hidden + clean-up; deep link to a deleted meeting;
    - cancelled notice tap; scheduled notice for a deleted meeting;
    - speed-dial open / close (x, scrim, back), both options, Members, no overflow.
  - Adjusted existing tests, all because cancelled meetings are now hidden, deleted, or have no link target:
    - list counts / pills;
    - the organizer cancel test;
    - the Meet tab tests (they open the speed-dial now);
    - the fake repository cancel tests (now with a fixed clock);
    - the notification-target test;

## Mark as completed / Reopen project (spec given 2026-12-05; implemented directly, no plan step)

**Before:** there was no way to mark a project completed. `projects/{pid}.status` was only `active` / `archived`. Home's Completed box opened a screen listing "Finished" (not archived, every task done, computed from tasks) and "Archived", and those "finished" projects also stayed on the Home list. The project detail screen had no menu, only an Edit button. The card "..." menu had View details / Edit / Archive / Restore.

**Now:**
- **Data:** `status` is `active | completed | archived` (`ProjectStatus.completed`, `Project.isCompleted` / `isActive`), plus `completedAt` (timestamp, present only while completed). `ProjectRepository.markCompleted` writes `status: completed` + `completedAt` + `updatedAt` (server timestamps); `reopen` writes `status: active`, deletes `completedAt` and sets `updatedAt`. Nothing else is written, so tasks and members are untouched.
- **Who:** only a `leader` of that project (`ProjectPermissions.canMarkCompleted` on an active project, `canReopen` on a completed one). Members, and Admins who are only Members of the project, never see either action.
- **Where:**
  - The Home card "..." menu: "Mark as completed" on active projects, next to Edit / Archive.
  - The project detail screen: a new app bar "..." menu (`project-detail-menu`) with "Mark as completed" or "Reopen project".
  - The Completed projects screen: its cards stay read-only, except "Reopen project" for the project's Admins.
- **Confirmation:** "Mark <project> as completed? You can reopen it later." (Cancel / Mark as completed), then a SnackBar ("… marked as completed. Find it under Completed projects."). Reopen has no dialog (it's harmless) and shows "… reopened".
- **Lists:**
  - A completed project leaves the Home list: it's in no filter chip. All = Active + Overdue over `status == active` only; Archived is unchanged.
  - *(Superseded 2026-12-06 by "Archived projects never in Completed projects" below: the screen now lists only completed, non-archived projects.)* The Completed projects screen shows **Completed** (marked; most recent `completedAt` first), **All tasks done** (renamed from "Finished": still active, 100 % progress; these stay on Home until marked) and **Archived**.
  - Home's Completed box subtitle shows the same total ("2 projects · see your finished work"; "See your finished work" at 0) through `completedRecordCountProvider`, which uses the screen's own `completedProjects()` + `completedRecordCount()`, so the two can't disagree.
- **Read-only while completed** (like archived), in the app and in the rules:
  - No detail edits, member changes, task / comment / help writes or new meetings.
  - The project's tasks drop out of My Tasks, Calendar and Team (all now check `isActive`, which used to be `!isArchived`), and leave approvers come only from active projects.
  - The task detail, task form and edit form show "This project is completed. … until an Admin reopens it". The detail screen shows a "Completed" badge and "Completed on <date>".
  - The edit form's danger zone hides Archive for a completed project (reopen first). Delete is unchanged.
- **Rules (`firestore.rules`, projects):**
  - `validProject` allows `completedAt` and the `completed` status, and requires `completedAt` (a timestamp) to exist exactly while the status is `completed`. So a project can't be created completed or with `completedAt`.
  - New `statusChangeOk()` on update (still leader-only via `isProjectLeader()`): no status / `completedAt` change; or active ↔ archived (as before); or active → completed with `completedAt == request.time` and nothing else changed; or completed → active with `completedAt` removed and nothing else changed.
  - There's no completed ↔ archived step, and a completed project changes in no other way.
  - Task, comment, history and meeting rules already require `status == 'active'`, so they needed no change. Every other rule is unchanged.
  - **Deploy:** `firebase deploy --only firestore:rules`.
- **Tests:**
  - New `firestore-tests/test/project_completion.test.js` (18 cases):
    - Leader / second leader may mark and reopen; Members and outsiders may not.
    - `completedAt` must be the server time, required, a timestamp, and never alone; nothing else may change in the same write.
    - Refused: archived → completed, completed → archived, creating a completed project.
    - A completed project refuses edits, member and `completedAt` changes, and task writes, which work again after reopening.
    - Archive / restore and active edits still work; unknown statuses are refused.
    - Full rules suite: 288 passing.
  - New `test/projects/project_completion_test.dart` (16 tests):
    - Admin sees Mark as completed; a Member doesn't, nor does an Admin who's only a Member; archived projects show Restore instead.
    - The confirmation text, and Cancel changing nothing.
    - Marking moves the project off Home, the chips / "N active" / box count follow, and it appears under Completed; tasks and members are untouched.
    - Reopen from the Completed screen (Admin only) returns it to Home with consistent counts.
    - Detail menu: Admin marks then reopens; Members, and archived projects, get no menu.
    - Status / permissions / filter / record logic.
  - Adjusted `test/home/home_screen_test.dart`: "Finished (1)" → "All tasks done (1)", and the dark Completed box subtitle now shows the count.
- **Files changed:**
  - `projects/data/project.dart`, `project_repository.dart`.
  - `projects/application/completed_projects.dart`, `project_filters.dart`, `project_permissions.dart`, `projects_providers.dart`.
  - `projects/presentation/project_ui_actions.dart`, `project_detail_screen.dart`, `completed_projects_screen.dart`, `project_form_screen.dart`.
  - `projects/presentation/widgets/project_card.dart`, `project_list.dart`, `project_status_badge.dart`, `project_summary_card.dart`, `project_danger_zone.dart`.
  - `home/presentation/widgets/home_boxes.dart`.
  - `isActive` swaps: calendar / leave approvers / meeting permissions / notification recipients / tasks providers / task + comment permissions / task activity / team providers / add-to-project sheet.
  - `task_form_screen.dart`, `task_detail_body.dart`.
  - Fakes: `test/support/fake_projects.dart`, `dev_preview/fakes/preview_project_repository.dart`, `preview_meeting_repository.dart`, `preview_catalog.dart` (label).
  - No new dependency or index. Preview mock data is unchanged (no completed mock project, so counts in other preview screens don't shift); Mark as completed works in the preview.

## Completed projects always show 100 % progress (spec given 2026-12-06; implemented directly, no plan step)

**Rule:** a project with `status == completed` shows 100 % progress everywhere, whatever its tasks say. Any other project shows its real progress.

**How progress worked before:** computed on read, never stored. `computeProgress(taskStatuses)` (completed tasks ÷ all tasks, rounded down; 0 % with no tasks) via `projectProgressProvider(projectId)`, which ignored the project's status.

**Implementation, a derived value in one place:**
- `effectiveProgress(project, taskProgress:)` in `projects/application/progress.dart`: completed → 100, otherwise `taskProgress`.
- The raw provider is renamed `projectTaskProgressProvider` and documented as never-show-directly. Widgets and providers call `ref.projectProgress(project)` (extensions on `WidgetRef` / `Ref` in `projects_providers.dart`), which applies the helper.
- **Firestore: nothing stored or written.** The model has no progress field (progress comes from tasks), so I chose "recompute from tasks" over storing `progress` / `progressBeforeCompleted`. Marking completed writes only status + `completedAt` (as before), no task is changed, and reopening shows the real value automatically. **No rules change** and no new rules tests; the rules weren't re-run, because the rules file is untouched.

**Every place that reads project progress, now through the helper:**
1. `projects/presentation/widgets/project_list.dart`: Home cards (`ProjectListItem` → `ProjectCard` progress bar + "N%" text, and its Overdue flag). Also the `progressOf` behind the filter chips (All / Active / Overdue / Archived) and the "N active" chip.
2. `projects/presentation/project_detail_screen.dart`: detail header (status badge's Overdue check) and `ProjectSummaryCard` (bar + %, days-left pill).
3. `projects/presentation/completed_projects_screen.dart`: the Completed projects sections (and, through `ProjectListItem`, their cards).
4. `projects/application/projects_providers.dart`: `completedRecordCountProvider` (Home's Completed box count).
5. `reports/application/analytics_providers.dart`: per-project percentages in "Project progress".

Calendar, Team, Member Profile, notifications and the dev preview show no project progress, and nothing sorts by it (checked with a search of `lib/`).

**Analytics:**
- Before, it covered only active projects you lead, so completed projects weren't in it at all. New `analyticsProjectsProvider` = projects you lead that aren't archived (active + completed).
- The Projects tile and the progress bars include completed ones, at 100 %.
- Task figures (status donut, Completed %, Overdue, Blocked) still count active projects' tasks only. `computeAnalytics` skips tasks of completed projects, so their leftover open tasks don't show as live or overdue work.
- Empty-state text: "Analytics covers the active and completed projects you lead."

**Consistency:** the status pill shows "Completed". `isOverdue` requires `isActive`, so a completed project is never Overdue (badge, red bar / text, Overdue chip). Completed projects stay out of all Home chips and the "N active" chip, and are counted in the Completed box (unchanged from the previous step).

**Tests:**
- New `test/projects/completed_progress_test.dart` (11):
  - The helper: completed → 100 for real 0 / 40 / 100; active and archived → real; reopen → real.
  - `ref.projectProgress` over live tasks (50 % real → 100 % completed, no task touched).
  - Never Overdue, even past the deadline at 0 %; chip counts exclude completed.
  - `computeAnalytics` (completed = 100 %, its tasks not counted) and `analyticsProjectsProvider` scope (active + completed led; no archived or member-only).
  - Widgets: a Completed projects card shows "100%" + full bar with no Overdue (real 50 %, past deadline); detail completed → 100 % / full bar, reopen → 50 %; an active project shows 50 %, not 100 %.
- Adjusted: `test/tasks/tasks_providers_test.dart` (provider rename only).
- Results: `flutter analyze` clean; `flutter test` 886 passing (2 known skips).

**Files changed:** `projects/application/progress.dart`, `projects_providers.dart`, `projects/presentation/project_detail_screen.dart`, `completed_projects_screen.dart`, `widgets/project_list.dart`, `reports/application/analytics_providers.dart`, `reports/presentation/analytics_body.dart`, the two tests above, `CLAUDE.md`.

## Archived projects never in Completed projects (spec given 2026-12-06; implemented directly, no plan step)

**Rule:** Archived and Completed are separate. Every project the user can see falls in exactly one bucket:
- **Archived:** status `archived`. Archived wins, so a project that was completed and then archived (even with a leftover `completedAt`) counts as archived. It shows only under Home's **Archived** chip, never in Completed projects or the main list.
- **Completed:** status `completed` (and so not archived). It shows only on the Completed projects screen and is counted by Home's Completed box. It is in no chip and is not counted as Active.
- **Overdue:** live (`active`), past its deadline, under 100 %. It is never completed or archived.
- **Active:** live otherwise, including active projects whose tasks are all done (they stay on Home until an Admin marks them completed).

The chips: **All** = the main Home list (Active + Overdue), **Active** = "N active", **Overdue**, and **Archived**. The same rules apply to the Admin's All / My Projects toggle and to the Member view.

**Cause:** the Completed screen's `completedProjects()` returned three groups (Completed, All tasks done, Archived), and the Completed box counted all three. So archived projects (and active all-tasks-done ones) showed up as "completed".

**Change (one place, so nothing can drift):**
- `project_filters.dart`: new `ProjectBucket` + `projectBucket()` and `splitProjects()` → `ProjectSplit` (`live`, `active`, `overdue`, `completed` (most recently completed first), `archived`; `forFilter()`, `counts`). `matchesFilter` / `filterCounts` are now derived from `projectBucket` / the split.
- `projects_providers.dart`: new `projectSplitProvider` (over `myProjectsProvider`). `completedRecordCountProvider` = `split.completed.length`.
- `ProjectList` (Home list + chips + "N active") uses `splitProjects` over the scoped list.
- `CompletedProjectsScreen` lists only `split.completed` in one "Completed (n)" section. Its empty state reads "Projects marked as completed show up here."
- `completed_projects.dart` keeps only `activeCount`. `completedProjects()` / `completedRecordCount()` are removed.
- The card look is unchanged (no card / chip widget changes). The dev preview note was updated.

**Rules / indexes:** none needed. This is client-side filtering over the same `myProjectsProvider` query.

**Tests:**
- New `test/projects/project_split_test.dart` (15):
  - unit cases: completed only, archived only, completed + archived, active (incl. all tasks done), overdue (never completed / archived), and the full mix with order, counts, and `filterCounts` / `matchesFilter` agreement;
  - Admin and Member widget cases: chip counts + "N active" + the Completed box; the Archived chip lists both archived ones; the Completed screen shows the completed ones and no archived or completed + archived one; only-archived → empty Completed screen and no count;
  - Admin "My Projects" chip counts.
- Adjusted:
  - `home_screen_test` (a completed fixture; the "View" (then "View record") test now expects only completed; a `splitProjects` unit test; the dark box subtitle is now "1 project");
  - `project_completion_test` (Completed box counts no longer include the archived project; the Completed screen shows no "Archived" section);
  - `completed_progress_test` (uses `splitProjects`).
- `flutter analyze`: no issues. `flutter test`: 866 passing, 2 skipped (pre-existing).

## Archived chip shows its count (spec given 2026-12-06; implemented directly, no plan step)

- The Home filter chips now all show a count: "All (n)", "Active (n)", "Overdue (n)", "Archived (n)". Archived used to be a plain "Archived". It shows "Archived (0)" when there are none.
- The count comes from the same `ProjectSplit.counts` as the other chips (`ProjectList` → `splitProjects` over the scoped list). So it follows the Admin's All Projects / My Projects toggle, works the same in the Member view, and updates live on archive / restore.
- All, Active and Overdue are unchanged.
- Code: `project_filter_chips.dart` dropped the `showCount` special case. Nothing else changed (no rules / indexes).
- Tests:
  - `home_screen_test` chip-label test now expects "Archived (1)".
  - `project_split_test` gained 8 cases: "Archived (0)" and "Archived (2)" for Admin and Member (All / Active unchanged); the count follows the All / My Projects toggle; live update on archive / restore; no overflow at 320 px × 1.3, light and dark (the row scrolls to the chip, which fits on screen).
- `flutter analyze`: no issues. `flutter test`: 874 passing, 2 skipped (pre-existing).

## Member dashboard parity + meeting_started (spec given 2026-12-07; implemented directly, no plan step)

- **Audit (as a Member, dev preview + widget tests) — found and fixed:**
  - Nav: tabs, indexes (Home 0, My Tasks 1, Chat 2, Meet 3, Profile 4), icons, avatar → `/member/profile`, redirects from `/leader/*` were already right; **added** the Meet tab dot (both roles) via `navDotIndexesProvider` (`lib/navigation/nav_dots.dart`), which also owns the Chat dot now.
  - Home: Members had **no All / My Projects toggle** → added (Member "My Projects" = projects with a task assigned to me, from `assignedTasksProvider`; `applyMemberScope`). Plain-icon empty state → sticker-style "No projects yet / Your Admin will add you to one.". A garbled character in `projects_overview_screen.dart`'s doc comment fixed. No Create box (already so); Completed box (already completed-only).
  - Meet tab: no FAB for Members (already); **added** the "Live now" pill and quick Accept / Decline on cards (`RsvpQuickActions`).
  - Detail: **added** the organizer's avatar, Admin / Member pills (role in the meeting's project) on participants, and the agenda when present. No organizer actions for Members (already).
  - Call: host-only controls were already host-only; **added** the lobby note and the "Waiting for the host to start" chip for participants who join before the host ("Waiting for others to join" is kept for the host / once the host is in).
  - Notifications: meeting tiles' subtitle is now the meeting title + start; the empty-state text mentions meetings.
  - Profile / Settings (Member: Appearance, Monthly leave, Change password, Sign out) and Chat (chips, "+", groups, no 3-dot for Members) were already right; tests now pin the exact Member rows.
- **Live meeting card** (`LiveMeetingCard`, `live_meetings.dart`): live = `startedAt` set and now ≤ `endAt` + 30 min (superseded 2026-12-10: also `endedAt` not set, and instant meetings close at `startedAt` + 3 h; see "Fix: End meeting for everyone"); about to start = from 10 min before `startAt` until `endAt`, host not in ("Starts in N min" / "Starting now"). Live first, then by start; "+N more" → Meet tab. One-minute tick (`meetingMinuteTickProvider`). The pulse stops when the platform asks for reduced motion (tests use that so `pumpAndSettle` settles: `pumpMeetings(reduceMotion: true)`).
- **`meeting_started`:** `NotificationType.meetingStarted`; payload builder `meetingStartedNotices` (`meeting_payloads.dart`); written in `MeetingRepository.markStarted(mid, hostName:)`'s transaction (and the preview fake). Tile icon `Icons.video_call`, subtitle "Tap to join now". Tap: `meetingStartedTarget` → `/meeting/:mid/call` if the join window is open, else the detail (the meeting is read once from the repository; `Stream.first` was avoided because it waits on the cancel, which never completes under fake async).
- **Rules:** `meeting_started` in the notification type / `meetingId` / snapshot whitelists; `meetingStartedNotice` (organizer before and after, `before.inApp`, no `startedAt` before, `getAfter` `startedAt == request.time`, recipient a participant, snapshot = the meeting's, fixed id). 9 new emulator tests (accepted; without the `startedAt` write, by a participant, wrong recipient, external meeting, already started, organizer notified, wrong id / snapshot, another Admin).
- **Dev preview:** `MockMeetings.clientDemo` (in-app, started by Tariq at 9:46 → "Live now"), Ayesha's `meeting_started` / `meeting_scheduled` / `meeting_cancelled` notices, new Member entries (live meeting detail, lobby with the host not started) and updated notes.
- **Tests:** `test/meetings/member_meetings_test.dart` (34: live logic, payload + ids, `markStarted` batch, tap targets, nav dots, Home card appear / disappear / "+1 more" / Admin Start / Rejoin, Meet tab FAB / pills / window / RSVP, detail, call waiting / no host controls / host ended / host start notifies, all four notice tiles + navigation, 320 px × 1.3 light / dark); `navigation_test` (+2: Member bar parity, redirects); `admin_navigation_test` (Member settings rows). Three existing assertions updated to the new behavior (Member toggle, empty-state text, waiting-for-host chip).
- **Not included:** push notifications (need a server); notifications stay in-app (bell, center, tab dots, Live meeting card).
- Results: `flutter analyze` no issues; `flutter test` 956 passing, 2 skipped (pre-existing); `npm test` (firestore-tests) 303 passing. Deploy the rules: `firebase deploy --only firestore:rules`.

## Global Search (spec given 2026-12-08; implemented directly, no plan step)

**What:** the app bar magnifier (both dashboards and the dev preview) opens `/search` (top-level route, both roles, `CustomTransitionPage` fade; the "Search arrives in a later phase" snackbar is gone). Back (arrow or system) pops to the tab you came from, its state intact (tabs are an `indexedStack`).

**Design: client-side, no backend change.** Search runs over what the app already loads through the same providers as the rest of the UI, so it only ever sees what the rules let this user read; a Member can't find a project / task of a project they aren't in. **No Firestore rules or index changes were needed**: every read is an existing query (`myProjectsProvider`, `projectTasksProvider` via `teamTasksProvider`, `myMeetingsProvider`, `myConversationsProvider`, `userProfilesProvider` `whereIn` lookups, and the New chat directory search: `users` ordered by `name` / `emailLower`, prefix, `limit 30`).

- **Files:** `features/search/application/` — `search_text.dart` (normalizer with an index map, `matchRank`, `highlightRanges`), `search_engine.dart` (kinds, filters, presets, `rankCandidates` / `compareHits`, `groupResults` with the 5-per-section cap and people cap 30, `addRecentSearch`), `search_candidates.dart` (rows from projects / tasks / meetings / chats / people, preset predicates), `search_providers.dart` (`searchRequestProvider`, `peopleDirectoryProvider` (2+ chars, no retry, 15 s timeout), `searchResultsProvider`, `retrySearchSource`), `recent_searches.dart` (`RecentSearchStore` + shared_preferences, per uid). `presentation/` — `search_paths.dart` (`searchPath`, `searchRoute()`, `?q=` starts with a query), `search_screen.dart`, `widgets/search_empty_view.dart`, `search_results_view.dart` (`searchResultPath`), `search_result_rows.dart`, `search_highlight.dart`. Shared: `core/widgets/home_filter_chip.dart` (the Home chip, extracted from `ProjectFilterChips`, which now uses it). Theme: `SearchColors`.
- **Matching:** case-insensitive, trimmed, Latin accents and Urdu / Arabic harakat + tatweel ignored, Arabic yeh / kaf folded to the Urdu forms; every query word must match a field (substring). **Ranking:** title prefix, title word prefix, title substring, other field; then newest (projects / tasks: created, meetings: start, chats: last message), then title, then id (stable for any input order). Highlights map back to the original text (accents / diacritics included).
- **Rows** (flat, like the chat rows): Project (status pill incl. Overdue, PRJ code, progress via `ref.projectProgress`), Task (project name, status, "Due …" or Overdue, assignee avatars), Person (photo, name / "(You)", email, Admin / Member pill, On leave; Admins get a chat icon), Meeting (when · project, Live now / Starting soon / In ProTrack), Chat (avatar / group, preview, relative time, unread badge).
- **Quick searches:** Overdue tasks (`isTaskOverdue`), Meetings today (`isMeetingToday`), My projects (every project I belong to, archived excluded).
- **States:** a spinner only while a source loads and nothing is found yet; each failed source shows "Couldn't search …" + Retry (others still show; no auto-retry); "No results for '…'" with a hint.
- **Known limits:** message history isn't searched (not indexed; only each chat's last-message preview); people beyond the known ones come from the directory's prefix query (name / email start, 30 each), so a match in the middle of someone's name is only found if they are already known; tasks of completed / archived projects aren't searched (`teamTasksProvider` covers live projects); everything is in memory, which is fine at this app's scale.
- **Also fixed:** the app bar title ("ProTrack" beside the logo) overflowed by 93 px at 320 px × 1.3 (found by the new layout tests); it now scales down instead.
- **Dev preview:** "Search (empty)" and "Search (results)" (`/search?q=design`) for Admin and Member; the smoke test compares paths without the query.
- **Tests:** `test/search/search_logic_test.dart` (18: normalizer incl. Urdu, `matchRank`, highlights, ranking order / determinism, grouping caps, recent searches per user / max 8 / dedupe / remove / clear) and `search_screen_test.dart` (17, on the dev preview app: the icon opens Search for both roles (focused, back returns), sections with counts and highlighted titles, chips + Show all, no results, a source error + Retry, a Member can't find Cloud Migration / its task while the Admin can, every result type's route for Admin and Member (people: profile vs chat; chat icon Admin only), recents saved and re-run and cleared, a quick search, 320 px × 1.3 light / dark × both roles, 720 px centering). Results: `flutter analyze` no issues; `flutter test` 1029 passing, 2 skipped (pre-existing).

## App icon and name (2026-12-08)

The icon shown outside the app (Android launcher, web favicon / PWA icons) is now the ProTrack "P" mark, and the app is named **ProTrack** on Android and the web.

- **Source:** `assets/Logo.png` is 1536×1024 (not square), transparent, with the mark at x 492–1050 / y 147–682 above a faint embedded wordmark that is unreadable at icon size. It is **not modified**; `AppLogo` keeps using it.
- **Derived files**, made by `tool/generate_app_icon.dart` (a local Dart script using the existing `image` package; no online tools):
  - `assets/icon/icon.png`: 1024×1024, opaque navy `#27374D` with the mark centred at 66 % of the canvas, which stays inside the 80 % maskable safe zone. Used for the legacy launcher icon and the web icons.
  - `assets/icon/icon_foreground.png`: 1024×1024, transparent, with the mark at 60 %. Used as the Android adaptive-icon foreground.
- **Background color: navy `#27374D`.** The mark is light blue-grey with dark inner shapes, so it reads clearly on navy and matches the app's chrome. On the off-white `#F6F3EE` the light P would wash out.
- **Generator:** `flutter_launcher_icons` ^0.14.4 (dev dependency; free, open source), configured in `pubspec.yaml`: `android: true`, `ios: false`, `min_sdk_android: 21`, adaptive background `#27374D` with the foreground above, and web `generate: true` with background / theme `#27374D`. The tool's default 16 % foreground inset is turned off (`adaptive_icon_foreground_inset: 0`) because the foreground already has its padding.
- **Generated files:**
  - `android/app/src/main/res/mipmap-*/ic_launcher.png` and `drawable-*/ic_launcher_foreground.png`;
  - `mipmap-anydpi-v26/ic_launcher.xml` and `values/colors.xml` (`ic_launcher_background`);
  - `web/favicon.png` and `web/icons/Icon-{192,512}.png` plus their maskable versions.
- **Names and metadata:**
  - `AndroidManifest.xml`: `android:label="ProTrack"` (it already uses `@mipmap/ic_launcher`);
  - `web/index.html`: title, apple-mobile-web-app-title, a "ProTrack - team project management" description and `theme-color`;
  - `web/manifest.json`: name / short_name "ProTrack", the same description, `#27374D` colors.
- **To regenerate:**
  1. If `Logo.png` changes, update the mark bounds in `tool/generate_app_icon.dart`, then run `dart run tool/generate_app_icon.dart`.
  2. Run `dart run flutter_launcher_icons`.
- iOS isn't set up (not a target yet).

## Fix: Meet tab "New" button missing for Admins (2026-12-08)

- **Cause:** `MeetTabScreen` built the speed-dial only when `ledProjectsProvider` (active projects I lead) was non-empty. An Admin whose projects were all completed, archived or deleted (common since "Mark as completed" and project delete) lost the button on both tabs. The layout was fine: the Meet tab's own Scaffold sits above the shell's NavigationBar, with no `extendBody` and the list padded 104 px at the bottom.
- **Fix:** the button now depends on the Admin role only (`adminView && isAdminSessionProvider`). Instant meeting and Schedule meeting already show "No projects you lead" when there is no active project to pick. Members still get no button.
- **Tests:**
  - `test/meetings/meet_new_button_test.dart` (8), inside the real `AdaptiveShell`:
    - Upcoming, Past and the empty state;
    - an Admin with only completed / archived projects;
    - both options open;
    - a Member sees nothing;
    - the button is above the NavigationBar, bottom-right;
    - the list bottom padding is at least the button height + 16;
    - 320 px × 1.3 in light and dark.
  - The meetings test harness now sets `isAdminSessionProvider` for `admin` / `admin2`.
  - The old "no Schedule without an active project" test now expects the button.

## Meeting recording removed (2026-12-08)

The meeting recording feature was removed completely. It needed a recorder service running on the host's own laptop (same network as the phones, laptop kept on), which isn't suitable for a shared APK. Calls are not recorded. Transcription (live, and the typed / pasted transcript + notes) had already been removed earlier for accuracy reasons; the earlier "Record placeholder", "Audio recording of in-app meetings" and "Meeting records simplified" sections are gone with it.

**Kept, unchanged:** in-app LiveKit meetings (instant and scheduled meetings, lobby, join, mic / camera / switch camera / screen share, participants sheet, Ask to mute, End meeting for everyone, waiting for the host), the Meet tab with Upcoming / Past and the "New" speed-dial, meeting notifications (incl. `meeting_started`), the Live meeting card and tab dot, `server/livekit-token/`, and the `RECORD_AUDIO` (microphone) permission.

**Removed**
- **Call screen:** the host's Record button (`call-record`), the "Recording" chip + timer, the banner, the participants' notice, the start / stop / "Stop recording and leave?" dialogs and "Recording service is not set up" + Setup steps. `CallControls` lost `onRecord` / `recording` / `recordingBusy`; `CallSignalType` lost `recordingStarted` / `recordingStopped` and the `recording` topic (only topic `protrack` remains); `MeetingCallScreen` lost `autoRecord`.
- **Meeting records:** Profile → Settings "Meeting records" row, the routes `/leader/meeting-records[/:meetingId]` (`meetingRecordsPath` / `meetingRecordPath`), the list and record screens, the recordings section, the player sheet, and the meeting detail's "Meeting record" shortcut.
- **Code (`lib/features/meetings/`):** `application/meeting_records_providers.dart`; `data/meeting_recording.dart`, `meeting_recording_controller.dart`, `meeting_recording_repository.dart`, `recorder_client.dart`, `recording_file_saver*.dart` (3), `recording_player.dart`; `presentation/meeting_record_screen.dart`, `meeting_records_screen.dart`, `widgets/call_recording.dart`, `recording_player_sheet.dart`, `recordings_section.dart`; the recorder providers in `meeting_call_providers.dart`; `RECORDER_URL` / `recorderUri` / `isRecorderConfigured` in `LiveKitConfig`.
- **Dev preview:** `fakes/preview_meeting_recording_repository.dart`, `fakes/preview_recorder_server.dart`, `mock/mock_meeting_records.dart`, the recorder overrides, the Meeting records / recording catalog entries and preview routes.
- **Packages:** `audioplayers`, `path_provider` (`flutter pub get` run). `http` stays (the token server client).
- **Backend:** the whole `server/recorder/` folder (including its local `.env` and service-account key file). `.gitignore` no longer lists `recordings/` / `*.ogg` (the `.env` / service-account ignore lines stay). `RECORDER_URL` removed from `livekit.local.example.json`. The debug / profile `AndroidManifest.xml` cleartext entries (added only for the LAN recorder) are gone.
- **Firestore:** the `meetingRecords/{meetingId}` block and its `recordings` subcollection rules (incl. `isAdminUser`). Old documents are now denied by the catch-all rule. No index was recording-only. Deleted `firestore-tests/test/meeting_records.test.js` and `meeting_recordings.test.js`.
- **Tests:** deleted `meeting_record_button_test.dart`, `meeting_recordings_test.dart`, `test/settings/meeting_records_test.dart`; the meeting test harness lost its recorder / recordings / player parameters; the settings list, navigation and settings-logic tests no longer expect Meeting records. New: the host's call has no Record button, chip or recording text (`meeting_call_screens_test.dart`), and the Admin settings list has no Meeting records row (`admin_navigation_test.dart`).

**Deploy (you run it):** `firebase deploy --only firestore:rules`. Remove `RECORDER_URL` from your own `livekit.local.json` if it's there.

## Project delete: any project, with all its tasks (2026-12-08)

An Admin can now delete any project they lead at any time, in any state (active, overdue, completed, archived), even with open tasks.

**Why it failed before (root causes)**
1. **UI:** `ProjectDangerZone` checked `hasTasks` first and showed "Can't delete this project". It was also the only entry point, on the edit form, which completed and archived projects can't open.
2. **Repository:** `ProjectRepository.delete` threw `ProjectHasTasksException` when tasks existed.
3. **Rules:** task delete required an active project, comment delete too, and history delete was `false`. So even a manual cascade was refused for completed/archived projects and for any history. A `get` of a deleted project was a permission error, not "missing".
4. **Fakes:** the preview and test fakes copied the has-tasks refusal.

**Behaviour now**
- **Who:** a `leader` of that project whose account is an Admin (`users/{uid}.defaultRole == "leader"`), in the UI (`canDeleteProject` = `ProjectPermissions.canDelete` && `isAdminSessionProvider`) and in the rules (`isAdminAccount()`). Members never see it. A Member account that leads a project doesn't see it either, and its delete is refused.
- **Where:**
  - the Home card "..." menu, under every chip: active, overdue, archived;
  - the Completed projects screen cards (even though they're otherwise read-only);
  - the project detail "..." menu;
  - the edit form's danger zone.
  Each entry is a red "Delete project", shown last.
- **Dialog** (`DeleteProjectDialog`, `delete_project_dialog.dart`):
  - "Delete project?", the project name, then "This will permanently delete the project and its 12 tasks (5 not completed). This cannot be undone." The counts come live from `projectTasksProvider`. The text adapts: singular for one task, "all completed" when nothing is open, no task clause for 0, and "and all its tasks" while loading.
  - Buttons: Cancel and a red Delete (`colorScheme.error` / `onError`).
  - While deleting: a progress bar (batches done / total) and "Deleting…". Both buttons are disabled and back / outside taps are blocked, so a second tap can't start a second delete.
  - On failure: the reason in red inside the dialog, and Delete works again (retry).
  - On success: the dialog closes with '"Name" deleted'. The detail screen and the edit form go to Home.
- **Cascade** (`project_delete.dart`, `cascadeDeleteProject`, used by `ProjectRepository.delete`):
  - It reads the task ids, then each task's `comments` and `history`, 10 tasks at a time.
  - It commits batches of at most 400 deletes in this order: every comment and history doc, then the tasks, then the project doc alone, last.
  - A failure part-way leaves the project in place (still listed, still deletable). Repeating re-reads what's left and finishes. The error then adds "Some tasks were already removed; tap Delete again to finish."
- **Errors** (`projectDeleteErrorMessage`):
  - permission → "You don't have permission to delete this project. Only its Admin can."
  - offline / timeout → "No connection to the server…"
  - not-found → "already deleted"
  - otherwise "Couldn't delete the project. Please try again."
  Never silent, never an endless spinner.

**Related data (decisions)**
- **Meetings: kept** (the safest choice; nothing is lost). Meeting cards, calendar tiles and the detail show the project as **"Project unavailable"** (`projectLabel` / `unavailableProjectName`, only once the project list has loaded). The organizer can still cancel an upcoming one: `MeetingRepository.cancel` reads the project in the transaction and, if it's gone, deletes the meeting **without** notices (the notice rules need the project). RSVP and edit of such a meeting are refused by the rules (they check the project), shown by the existing error snackbars. Joining an in-app call still works.
- **Notifications:** a notice of a deleted project shows "Project unavailable" as its subtitle. Opening it shows the screens' "Project not found" / "Project deleted" states.
- **Open screens of other users:**
  - Home and Member Home: the project leaves the live `memberIds` query, and chips, "N active" and the Completed box update.
  - My Tasks: drops tasks of unknown projects (`myTasksProvider`).
  - Project detail: "Project not found".
  - Task detail and task activity: a calm "Project deleted" before any error, so no red error and no spinner. To make this possible, a `get` of a missing project is now allowed to any signed-in user (like meetings), so listeners see "missing" instead of permission-denied.
- **Chat and leave:** neither of them read the project, so nothing breaks. Leave decisions through a deleted project are no longer possible (another project the approver leads still works). Chat groups aren't tied to projects.

**Rules** (`firestore.rules`)
- `projects`: `allow get: if isProjectMember() || (signedIn() && resource == null)`; `allow delete: if isProjectLeader() && isAdminAccount()`.
- `tasks`: delete `isLeader() && (projectActive() || cascadeDelete())`. `cascadeDelete()` = `isLeader() && isAdminAccount()`.
- `comments`: delete also allowed via `cascadeDelete()`.
- `history`: `update: false`, `delete: cascadeDelete()`.
- Each batch reads only the project and my users doc (cached), so 400-delete batches fit the access-call limit.
- Nothing else changed: leave and chat rules are untouched, and a project leader on a Member account can still delete a task of an active project as before.

**Tests**
- `firestore-tests/test/project_delete.test.js`, with 140 tasks plus their comments and history:
  - full 400-op batches, then the project doc;
  - a retry after a partial delete;
  - archived and completed projects;
  - refusals: a Member-account leader (cascade and project), Members, non-members, signed out;
  - a mixed batch touching another project fails;
  - history stays immutable;
  - a deleted project reads as missing.
- `test/projects/project_delete_test.dart` (23):
  - plan order and 400-chunking;
  - retry after a partial failure, `deletedSome`;
  - error mapping and dialog text;
  - Home / Archived / Completed entry points;
  - Admin-only visibility (Member, Member-account leader, Admin as a project Member);
  - progress and double-tap block, error + retry;
  - no overflow at 320 px × 1.3 in light and dark, with error colors from the theme;
  - the preview fake (cascade, permission-denied);
  - `projectLabel`;
  - the task detail's "Project deleted".
- `project_form_test.dart`: the has-tasks test was replaced.

**Preview:** `PreviewProjectRepository.delete` runs the same `cascadeDeleteProject` through a preview store. It removes tasks (`PreviewTaskRepository.removeTask`) and their comments and history (`PreviewTaskActivityRepository.removeChild`), and refuses like the rules (permission-denied unless the signed-in user leads the project with an Admin account). The preview meeting fake's cancel skips notices for a deleted project. The dialog opens from the preview Home / detail menus.

**Deploy:** `firebase deploy --only firestore:rules`.

## Chat: "Delete chat" for me only (2026-12-08)

WhatsApp-style "delete chat for me": deleting removes the chat from **my** list and hides **my** view of its history. The other person (or the group's members) keep their copy, and no message document is deleted. A newer message (theirs or mine) brings the chat back, showing only messages newer than my deletion. Works for 1:1 chats, the self chat and groups, and resets my unread count to 0.

**Data model:** `conversations/{cid}.clearedAt` — an optional map `{uid: Timestamp}`, each member writing only their own key.
- **Hidden:** while `lastMessageAt <= clearedAt[me]`.
- **Messages shown:** only those with `createdAt > clearedAt[me]`, via `where('createdAt', isGreaterThan:)` on the field the query is already ordered by. **No composite index needed**, so `firestore.indexes.json` is unchanged.

**Rules (`firestore.rules`):** the member-only `update` gains three branches; nothing else is relaxed.
- `clearUpdate` (DM and self chat):
  - only `clearedAt` and `unreadCounts` change;
  - `clearedAt`: only my own key, `== request.time`;
  - `unreadCounts`: only my own key, set to 0.
- `groupClearUpdate` (group):
  - only `clearedAt` and `readCount` change;
  - my `clearedAt == request.time`;
  - my `readCount == before.messageCount`, so my unread becomes 0.
- `restoreUpdate` (Undo, every kind): only `clearedAt` changes, and only my own key, which is removed.
- **Unchanged:**
  - `clearedAt` isn't in any create whitelist, so a new chat can't carry it;
  - send and read updates are untouched and still pass when `clearedAt` is on the doc, because `diff()` only sees the keys that changed;
  - messages stay immutable;
  - conversation delete stays `false`.

**Undo: implemented.** It's safe to allow because it can only remove my own key, which only changes my own view. Undo doesn't restore my old unread count; it stays 0.

**App:**
- **Payloads (pure, unit-tested):** `clearChatUpdate`, `groupClearChatUpdate`, `restoreChatUpdate` and `clearUpdateFor` in `chat_payloads.dart`.
- **`ChatRepository.clearChats(cids, me)`:** one transaction per chunk of up to 20 chats (`clearChunkSize`). A group's `messageCount` is read inside the transaction. Missing chats are skipped. The clear rules make no access calls, so the 20-call budget is never reached.
- **`restoreChats`:** batches that delete my own `clearedAt` key.
- **Model:** `Conversation.clearedAt`; a `null` value means the server timestamp is still pending, which already hides the chat. Helpers: `isHiddenFor`, `isClearPendingFor` and `visibleConversations`.
- **Providers:** `myConversationsProvider` filters out hidden chats in one place, so the list, the Unread / Groups chips and counts, the Chat tab dot and the Search "Chats" section all ignore deleted chats. `chatMessagesProvider` applies the cut-off (and shows nothing while it's pending).
- **UI:**
  - long-press a row for selection mode (`chatSelectionProvider`): the header shows close (x), "N selected" and a red trash;
  - taps toggle rows; selected rows get a `secondary` 14 % wash and a check badge on the avatar, with `Semantics(selected:)`;
  - the chips still filter and the selection is kept across them; the "+" hides; back leaves the selection;
  - each conversation's app bar has a 3-dot "Delete chat" (`ChatMenu`), which returns to the list after deleting;
  - **dialog:** "Delete N chat(s)?" and "Messages are removed from your list only. The other person keeps their copy." Groups say "The other members keep their copy."; the self chat alone gets just the first sentence. Buttons: Cancel and a red Delete;
  - then "Chat deleted" / "N chats deleted" with Undo; a failure shows "Couldn't delete. Try again.";
  - reopening a deleted DM from New chat shows "Say hello" until a new message arrives.
- **Dev preview:**
  - the fake mirrors the rules, including refusals and `clearError`;
  - mock Tariq ↔ Zain is deleted by Tariq (hidden from him; Zain keeps it);
  - new catalog entries "Chat: selecting" and "Chat: delete confirm" (`/preview/chat-select[?confirm=1]`).

**Limitations:**
- No "Delete for everyone".
- History older than my deletion stays hidden from me for good (unless I tap Undo straight away).
- The other side keeps every message.
- Hiding is a **view rule, not a security boundary**: members can still read every message of a conversation they're in.
- Leaving a group or removing members is still out of scope.

**Tests:**
- `test/chat/chat_clear_test.dart` (20): payloads, visibility (`lastMessageAt` vs `clearedAt`, pending, reappears, history cut-off), the fake's refusals and Undo, and the provider / unread-dot / filter / Search exclusion.
- `test/chat/chat_delete_screens_test.dart` (19):
  - long-press, multi-select, back, chips;
  - Cancel / Delete / Undo / failure, group and self text, reappearing;
  - the conversation 3-dot (1:1 and group), "Say hello" after a deletion;
  - Member parity, and no overflow at 320 px × 1.3 in light / dark.
- `search_screen_test`: deleted chats aren't found.
- `firestore-tests/test/chat_clear.test.js` (25):
  - accepted: a member clears DM / self / group, several in one batch;
  - refused: someone else's key, a time other than `request.time`, extra fields, a wrong unread / readCount value, the wrong shape for the kind, a non-member, signed out, `clearedAt` on create;
  - Undo: own key only;
  - sending and reading still work after a clear;
  - delete and message edits are still refused.

**Deploy:** rules only — `firebase deploy --only firestore:rules`.

**Manual check:** with two accounts, A deletes a DM; B still sees it. B sends a message: it reappears for A with only the new message. Also try a group and the self chat, and Undo.

## Home: Completed box button "View" (2026-12-08)

The Completed projects box's button reads **"View"** (chevron kept) instead of "View record", on both dashboards, light and dark.

- **Smaller button:** 16 px of side padding in all (10 left, 6 right beside the chevron), min height 44. Same tokens and shadow (navy fill in light, sky in dark, `HomeColors.completed`).
- **More room for the title:** at normal phone widths "Completed projects" now fits on one line.
- **Always on the title's row:** new `HomeBox.keepTrailingInline`. The button stays beside the text at every width, the title wraps to two lines when tight, and if one word alone can't fit (tiny screens, large text) the title scales down slightly instead of being cut. The Create box is unchanged: its button still moves under the text when the title can't fit in two lines.
- **Accessibility:** a tooltip plus a screen-reader label, both "View completed projects".
- **Unchanged:** the widget key stays `home-view-record` (internal), so links and tests keep working.
- **Tests (`home_screen_test`):**
  - label, chevron, tooltip and semantics;
  - 16 px padding, height ≥ 44, and width = label + chevron + padding;
  - the title stays on one line when there's room;
  - at 320 px × 1.3 in light / dark, for Admin and Member: no overflow, and the button stays on the title row inside the box;
  - the 320 px × 1.5 test now expects only the Create button below its text.
- **Manual check:** Home on a phone, both themes and roles. The button reads "View", and a screen reader announces "View completed projects".

## Chat tab: colored filter chips (2026-12-08)

The All / Unread / Groups chips on the Chat tab are now colored in the Home box families, through a new theme extension.

- **Tokens:** `ChatColors` in `lib/app/theme.dart` (`theme.chatColors`, raw values in `AppPalette`). Each chip is a `ChatChipColors` (`background`, `border`, `foreground`, `selectedBackground`, `onSelected`), with `chipBorderWidth` 1.2. New palette entries: `skyBorder55`, `mintBorder55`, `yellowBorder55` (`0x8C…`) and `onYellowLight` `#3A2D00`.

| Chip | Theme | Unselected (fill / border / text) | Selected (fill + text) |
|---|---|---|---|
| All (sky) | light | `#DCEFFC` / `#3B8FC4` / `#1F5F8F` | `#3B8FC4` + white |
| All (sky) | dark | `#12243A` / sky 55 % / `#5BB8F0` | `#5BB8F0` + `#06223A` |
| Unread (mint) | light | `#D8F5EA` / `#2FA37F` / `#157A5A` | `#2FA37F` + white |
| Unread (mint) | dark | `#11271F` / mint 55 % / `#4CD6A8` | `#4CD6A8` + `#06261B` |
| Groups (butter) | light | `#FFF3C4` / `#D9A81E` / `#8A6A00` | `#FFC93C` + `#3A2D00` |
| Groups (butter) | dark | `#2B2112` / yellow 55 % / `#FFC93C` | `#FFC93C` + `#1A1405` |

- **Widget:** `ChatFilterChip` (`features/chat/presentation/widgets/chat_filter_chip.dart`).
  - A pill (min height 36, 12 px side padding) with the icon (`chat_bubble_outline` / `mark_chat_unread_outlined` / `groups_outlined`) and a bold label.
  - When selected it gets the `AppShadows.soft` shadow and a small check that grows in before the icon (160 ms).
- **Counts:** "Unread (n)" / "Groups (n)" use the same `filterConversations` the list uses. Each count is hidden at 0 and while loading; All shows no count.
- **List (`chats_list_body.dart`):** the chips sit in a horizontally scrolling row (8 px gaps, padding 16 / 8 / 16 / 10, `Clip.none` so the shadow isn't cut).
- **Unchanged:** single-select behavior and filtering. Admin and Member see the same chips.
- **Contrast caveat:** white on the light selected sky (`#3B8FC4`, ~3.6:1) and mint (`#2FA37F`, ~3.2:1) is below 4.5:1 for small text. The labels are bold, but darker fills (e.g. `#1F5F8F` / `#157A5A`) would pass if wanted. Every other pair is ≥ 4.5:1.
- **Tests:**
  - New `test/chat/chat_filter_chips_test.dart` (15): the tokens (light and dark), per-chip decoration / text / icon / check while selected and unselected in both themes, icons / shape / gaps, counts (shown, hidden at 0, following reads), filtering, and no overflow at 320 px × 1.3 for light / dark × Admin / Member.
  - `chat_groups_screens_test.dart` now finds the chips by key (`chat-filter-<name>`) and scrolls them into view before tapping, since labels carry counts.
- **Manual check:** the Chat tab in light and dark, both roles. Tap each chip; the counts change as chats are read.

## Fix: "End meeting for everyone" didn't end the meeting (2026-12-10)
- **Cause:** "End meeting for everyone" only sent the LiveKit data message `meeting-ended` and disconnected the host. Nothing was written to Firestore. "Live" was computed only from `startedAt != null && now <= endAt + 30 min` (`isMeetingLive`, `liveMeetings`), so the meeting stayed "Live" on Home and in Meet, with a working Join, until 30 minutes after `endAt` (90 minutes after an instant meeting started). Anyone who missed the data message (in the lobby, reconnecting, joining later) stayed in or could rejoin.
- **Data:** `meetings/{mid}.endedAt` (timestamp, set once) is the explicit end state. `instant: true` (create-only, in-app only) marks "Start instant meeting" meetings.
- **Live definition:** `isMeetingLive` = in-app, not cancelled, `startedAt` set, `endedAt` not set, and `now <= meetingClosesAt(m)`. `meetingClosesAt` = `(startedAt ?? startAt) + instantMeetingMaxDuration` (3 h) for instant meetings, else `endAt + joinClosesAfter` (30 min). `isMeetingEnded` = `endedAt` set or past `meetingClosesAt`; `meetingJoinStatus` returns `ended` for it, and `liveMeetings` (Home card, Meet dot) skips it. `isMeetingPast` = `endedAt` set, or `endAt` passed and not live, so an instant meeting is not under Past while it's still open. Stuck meetings already in Firestore (no `endedAt`) expire by `meetingClosesAt`; no migration needed.
- **End for everyone** (`MeetingCallScreen`): waits for a pending `markStarted`, then `MeetingRepository.endForEveryone` (a transaction that writes only `{endedAt: serverTimestamp}`, with a 15 s timeout so offline fails instead of queueing), then the data message (best effort), then leave and close. On failure: SnackBar "We couldn't end the meeting. Check your connection and try again." and the host stays in the call. While saving, the leave button is disabled and a progress bar shows (double taps are ignored).
- **Everyone else:** the call screen stays mounted once entered and gets every meeting update. When `endedAt` appears (or the host's data message arrives), it leaves the room (lobby or call), pops, and shows the SnackBar "The host ended this meeting". Entering an ended / expired meeting shows "This meeting has ended". No server or LiveKit admin API is needed.
- **Leave:** for participants and for the host's "Leave meeting", it only leaves. The meeting stays live for the others until the host ends it or it expires.
- **UI:** an ended meeting has no Join / Start button (only "Meeting ended"), no Live pill or Live card, and the detail shows "Ended". A `meeting_started` notice of an ended meeting shows "<title> · Ended" and opens the detail. The instant meeting form says "Starts now and stays open until you end it (at most 3 hours)". Also fixed: the "Participants" heading overflowed at 320 px × 1.3.
- **Rules:** `endUpdate()` = organizer, `status == 'scheduled'`, `inApp`, `startedAt` set, `endedAt` absent, `diff().affectedKeys().hasOnly(['endedAt'])`, `endedAt == request.time`. `endedAt` and `instant` are in the `validMeeting` whitelist with type checks. On create, `endedAt` is forbidden. In `organizerUpdate`, `endedAt` must be absent before and after, and `instant` is immutable. The participant RSVP whitelist already excludes all of these. **Deploy:** `firebase deploy --only firestore:rules`.
- **Token server:** refuses `endedAt` meetings. For instant meetings the window closes at `startedAt` (or `startAt`) + 3 h. Redeploy `server/livekit-token/` if you use it.
- **Tests:**
  - New `test/meetings/meeting_end_test.dart` (30): the live / ended logic (scheduled, instant, expiry, stuck old docs, `fromMap`, drafts); the preview fake mirroring the rules (host once, Member refused, not started, gone, edit after end); host End for everyone (instant meeting: `endedAt` saved, Live card gone from Home; join and end at once; network error keeps the host in the call, then retry; double taps; Leave doesn't end it; a Member has no End); participants reacting to `endedAt` in the call and in the lobby, and only once with the signal; ended meetings (call route, detail without Join, Past tab, no Home card, "Ended" notice); no overflow at 320 px × 1.3, light and dark.
  - Updated 3 existing tests for the new behavior: no button for ended meetings, and the SnackBar instead of the ended page.
  - Emulator: 12 new cases in `meetings.test.js` ("end for everyone: endedAt", "instant meetings: instant").
- **Dev preview:** `PreviewMeetingRepository.endForEveryone` mirrors the rules, plus test hooks (`endForEveryoneError`, `endForEveryoneGate`, `serverWrite`). New mock `MockMeetings.endedInstant` and catalog entries "Meeting detail: ended for everyone" and "Call: meeting ended".

## Profile: mock vs. current (your decision; nothing changes until you say so)

The mock has these; the current Profile doesn't:
1. **Header block:** large initials avatar, name, email and a role badge ("Member" / "Admin"). Today these appear as form fields.
2. **"My skills" card:** chip list, "n active" count and a "+ Add skill" chip. Today it's the `SkillTagsEditor` titled "Skill tags".
3. **Theme as an inline Light / Dark / System segmented toggle** with the current mode named ("Light mode"). Today it's a `ThemeModeMenuButton` popup.
4. **Change password row.** No such feature exists yet. It would need a re-authenticate + `updatePassword` flow, or reuse of the password-reset email.
5. **Log out styling:** a full-width tinted error button (member) or an outlined error button (admin). Today it's the existing `SignOutButton`.
6. **Admin: Analytics row inside the same settings card** as Theme and Change password. Today it's a separate ListTile in that card, so this is close already.

The current Profile has these; the mock doesn't:
- An editable **Name** field and a **Save** button.
- The **Default role** shown as a field.

---

## Open questions (answer before the phase that needs them)

All questions answered (2026-11-13). Decisions below.

**Phase 4 — decided (2026-11-13)**
- **History: strict.** Existing flows (status selector, task edit, reassign, subtasks) aren't touched. History shows only actions from the new screens for now. History for existing flows can be added later, through additive hooks or a Cloud Function (Firestore trigger on task writes).
- **Request Help → Blocked:** `TaskStatus.blocked` already exists (`task_status.dart`), so Request Help sets the task's status to Blocked along with the `helpNote`. (Had it not existed, no value would have been added; a "Help requested" badge would have been shown instead.)
- **"Who can help?" candidates:** members of the task's project except the current user, least busy first (fewest active tasks), skill tags as the subtitle. From Phase 6 on, people on approved leave today are excluded.

**Phase 6 — decided (2026-11-13)**
- **`settings/leave`:** any Admin (`defaultRole == 'leader'`) may change allowances. No settings screen for now. Seed defaults Casual 10, Sick 8, Emergency 3 in `settings/leave`; they're edited in the Firebase console.
- **Leave stat tiles:** Used = approved days this year, all types. Remaining = what's left of Casual + Sick + Emergency (Other has no balance). Pending = days in pending requests.
- **Over-balance requests:** blocked with a clear message. "Other" is never blocked.
- **No approver available:** blocked with "No approver available. Contact your admin."
- **Leave detail screen** with Cancel (while pending): built, as a new screen + new route.

**Phase 6 — decided at phase start (2026-11-13)**
- **On Leave visibility:** a `leaveDays/{id}` mirror with only `{userId, fromDate, toDate}`, written in the approval batch.
- **Badge on existing screens:** no (strict add-only). Team and Member Profile only; members list / assignee picker listed as hooks.
- **Leave notifications:** approved / rejected in Phase 6; "new request" to approvers in Phase 8.
- **`settings/leave`:** read-only in the app (`write: false`); edited in the Firebase console only.

**Phase 8 — decided (2026-11-13)**
- **Unread dot:** via the approved `notification_providers.dart` stub exception (see the top of this file).
- **List query:** composite index `notifications (userId ASC, createdAt DESC)` in `firestore.indexes.json`, newest 50, server-sorted. **Deploy step (you run it):** `firebase deploy --only firestore:indexes`. Until it's built, the list query fails with a "requires an index" error (the screen shows its error state).
- **`task_blocked`:** Need Help also notifies the project's Admins in the same batch. Rules: only in the batch that sets Blocked, recipients must be project leaders, never the writer.
- **Comment recipients:** the task's assignees plus project Admins, minus the author.
- **"New leave request"** notices to approvers (deferred from Phase 6) are part of Phase 8.
- **Notifications:** new flows (help request, comments, leave decisions) write their own notifications from the sender's app. "Task assigned" waits for the Cloud Functions step; existing task code isn't touched.
