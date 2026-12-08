import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/auth/data/app_user.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/email_availability_repository.dart';
import '../features/auth/data/user_repository.dart';
import '../features/chat/data/chat_repository.dart';
import '../features/chat/data/user_directory_repository.dart';
import '../features/leave/data/leave_repository.dart';
import '../features/meetings/data/meeting_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/profile/application/profile_photo.dart';
import '../features/projects/application/projects_providers.dart';
import '../features/projects/data/project_repository.dart';
import '../features/tasks/data/task_activity_repository.dart';
import '../features/tasks/data/task_repository.dart';
import '../features/meetings/application/meeting_call_providers.dart';
import 'fakes/fake_meeting_room_controller.dart';
import 'fakes/preview_auth_repository.dart';
import 'fakes/preview_chat_repository.dart';
import 'fakes/preview_leave_repository.dart';
import 'fakes/preview_meeting_repository.dart';
import 'fakes/preview_notification_repository.dart';
import 'fakes/preview_project_repository.dart';
import 'fakes/preview_task_activity_repository.dart';
import 'fakes/preview_task_repository.dart';
import 'fakes/preview_user_repository.dart';
import 'mock/mock_activity.dart';
import 'mock/mock_call.dart';
import 'mock/mock_chats.dart';
import 'mock/mock_leave.dart';
import 'mock/mock_meetings.dart';
import 'mock/mock_notifications.dart';
import 'mock/mock_people.dart';
import 'mock/mock_photos.dart';
import 'mock/mock_projects.dart';
import 'mock/mock_tasks.dart';

/// Every provider the app would back with Firebase, replaced with
/// in-memory fakes seeded from `mock/`. The raw Firebase providers throw,
/// so a screen that bypasses its repository fails loudly here instead of
/// calling Firebase.
///
/// New repositories (leave, notifications, comments, …) get a preview
/// fake and an override here in the phase that adds them.
List<Override> previewOverrides({UserRole signedInAs = UserRole.leader}) {
  // Hamza and Sara have (generated) profile photos.
  final people = MockPhotos.withPhotos(MockPeople.all);
  final users = PreviewUserRepository(people);
  final tasks = PreviewTaskRepository(MockTasks.all);
  final auth = PreviewAuthRepository(
    uidByEmail: {for (final u in MockPeople.all) u.email: u.uid},
    signedInUid: MockPeople.meFor(signedInAs),
  );
  final notifications = PreviewNotificationRepository(MockNotifications.all);
  bool isAdmin(String uid) =>
      people.any((u) => u.uid == uid && u.defaultRole == UserRole.leader);
  final projects = PreviewProjectRepository(
    MockProjects.all,
    tasks,
    currentUid: () => auth.currentUser?.uid,
    isAdmin: isAdmin,
  );
  final activity = PreviewTaskActivityRepository(
    tasks,
    comments: MockActivity.comments,
    history: MockActivity.history,
    helpNotes: MockActivity.helpNotes,
    sink: notifications,
  );
  projects.activity = activity;

  return [
    firebaseAuthProvider.overrideWith((ref) => throw _noFirebase),
    firestoreProvider.overrideWith((ref) => throw _noFirebase),
    authRepositoryProvider.overrideWithValue(auth),
    userRepositoryProvider.overrideWithValue(users),
    emailAvailabilityRepositoryProvider.overrideWithValue(
      PreviewEmailAvailabilityRepository(users),
    ),
    projectRepositoryProvider.overrideWithValue(projects),
    taskRepositoryProvider.overrideWithValue(tasks),
    taskActivityRepositoryProvider.overrideWithValue(activity),
    leaveRepositoryProvider.overrideWithValue(
      PreviewLeaveRepository(requests: MockLeave.requests, sink: notifications),
    ),
    notificationRepositoryProvider.overrideWithValue(notifications),
    meetingRepositoryProvider.overrideWithValue(
      PreviewMeetingRepository(
        projectOf: projects.byId,
        currentUid: () => auth.currentUser?.uid,
        meetings: MockMeetings.all,
        sink: notifications,
        now: _previewNow(),
      ),
    ),
    chatRepositoryProvider.overrideWithValue(
      PreviewChatRepository(
        currentUid: () => auth.currentUser?.uid,
        userExists: (uid) => MockPeople.all.any((u) => u.uid == uid),
        isAdmin: (uid) => MockPeople.all.any(
          (u) => u.uid == uid && u.defaultRole == UserRole.leader,
        ),
        conversations: MockChats.conversations,
        messages: MockChats.messages,
        now: _previewNow(),
      ),
    ),
    userDirectoryRepositoryProvider.overrideWithValue(
      PreviewUserDirectory(people),
    ),
    // "Choose from gallery" returns a generated 400×300 JPEG.
    profilePhotoPickerProvider.overrideWithValue(
      () async => MockPhotos.pickedImage(),
    ),
    todayProvider.overrideWithValue(mockToday),
    // In-app meetings: placeholder settings, a fixed token and a fake
    // room with three people in it (no network, no camera).
    liveKitConfigProvider.overrideWithValue(MockCall.config),
    meetingTokenProvider.overrideWithValue(const PreviewTokenProvider()),
    meetingRoomControllerFactoryProvider.overrideWithValue(
      () => FakeMeetingRoomController(others: MockCall.others),
    ),
  ];
}

/// The preview's clock for new chat messages: `mockToday`, moving on with
/// real time, so new messages sort after the mock ones.
DateTime Function() _previewNow() {
  final started = DateTime.now();
  return () => mockToday.add(DateTime.now().difference(started));
}

final _noFirebase = UnsupportedError(
  'The dev preview has no Firebase. Add a preview fake for this '
  'repository in lib/dev_preview/preview_overrides.dart.',
);
