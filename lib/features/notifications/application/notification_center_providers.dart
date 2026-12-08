import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_controller.dart';
import '../../auth/data/app_user.dart';
import '../../meetings/application/meeting_join.dart';
import '../../meetings/data/meeting.dart';
import '../../meetings/presentation/meeting_paths.dart';
import '../../projects/application/projects_providers.dart';
import '../../tasks/presentation/task_activity_paths.dart';
import '../data/app_notification.dart';
import '../data/notification_repository.dart';

/// The signed-in user's newest notifications (server-sorted).
final myNotificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(notificationRepositoryProvider).watchMine(uid);
});

/// Unread count for the bell's dot (through the approved
/// `unreadNotificationCountProvider` stub).
final myUnreadCountProvider = StreamProvider<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(0);
  return ref.watch(notificationRepositoryProvider).watchUnreadCount(uid);
});

/// Which dashboard's routes a notification opens in: the user's default
/// role (the router keeps Members off `/leader/...`).
final notificationRoleProvider = Provider<UserRole>(
  (ref) =>
      ref.watch(authControllerProvider.select((s) => s.profile?.defaultRole)) ??
      UserRole.member,
);

/// Where tapping [n] goes, or `null` when there's nothing to open for
/// [role] (e.g. a leave notice on the other dashboard).
String? notificationTarget(AppNotification n, UserRole role) {
  final admin = role == UserRole.leader;
  final taskId = n.taskId;
  final leaveId = n.leaveId;
  switch (n.type) {
    case NotificationType.helpRequested:
    case NotificationType.helpAccepted:
    case NotificationType.taskBlocked:
    case NotificationType.commentAdded:
      if (taskId == null || n.projectId.isEmpty) return null;
      return taskActivityPath(n.projectId, taskId, adminView: admin);
    case NotificationType.leaveRequested:
      return admin ? '/leader/leave' : null;
    case NotificationType.leaveApproved:
    case NotificationType.leaveRejected:
      if (admin || leaveId == null) return null;
      return '/member/leave/$leaveId';
    // Cancel = delete: there's no meeting to open (the center shows a
    // short message instead).
    case NotificationType.meetingCancelled:
      return null;
    case NotificationType.meetingScheduled:
    case NotificationType.meetingUpdated:
    // Without the meeting at hand: its detail (see [meetingStartedTarget]).
    case NotificationType.meetingStarted:
      final meetingId = n.meetingId;
      if (meetingId == null) return null;
      return meetingDetailPath(meetingId, adminView: admin);
  }
}

/// A `meeting_started` notice opens the call lobby directly while the
/// meeting is in its join window for [uid] at [now]; otherwise (ended,
/// gone, not loaded) the meeting's detail, which explains why.
String? meetingStartedTarget(
  AppNotification n,
  UserRole role, {
  required Meeting? meeting,
  required String uid,
  required DateTime now,
}) {
  final meetingId = n.meetingId;
  if (meetingId == null) return null;
  if (meeting != null &&
      meeting.id == meetingId &&
      meetingJoinStatus(meeting, uid, now: now).isOpen) {
    return meetingCallPath(meetingId);
  }
  return meetingDetailPath(meetingId, adminView: role == UserRole.leader);
}
