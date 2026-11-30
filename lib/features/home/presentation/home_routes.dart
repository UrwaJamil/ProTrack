import 'package:go_router/go_router.dart';

import '../../leader/screens/leave_requests_screen.dart';
import '../../leave/presentation/leave_paths.dart';
import '../../leave/presentation/leave_request_form_screen.dart';
import '../../member/screens/request_leave_screen.dart';
import '../../projects/presentation/completed_projects_screen.dart';
import 'home_paths.dart';

/// Routes opened from Home, shared by `app_router.dart` and the preview
/// router: the Leave screens (no longer tabs; same paths as before, so
/// notification links keep working) and Completed projects. Put these
/// before `/…/projects/:projectId`, so "completed" isn't read as an id.
List<GoRoute> homeRoutes() => [
  // Admin: Leave requests to decide ("Approve requests").
  GoRoute(
    path: leaveManagementPath,
    builder: (context, state) => const LeaveRequestsScreen(),
  ),
  // Admin: the Request Leave form ("Apply leave").
  GoRoute(
    path: applyLeavePath(adminView: true),
    builder: (context, state) => const LeaveRequestFormScreen(),
  ),
  // Member: balance and my requests ("My leaves"). The form and details
  // keep their `/member/leave/new` and `/member/leave/:leaveId` routes.
  GoRoute(
    path: myLeavesPath,
    builder: (context, state) => const RequestLeaveScreen(),
  ),
  for (final adminView in [true, false])
    GoRoute(
      path: completedProjectsPath(adminView: adminView),
      builder: (context, state) =>
          CompletedProjectsScreen(adminView: adminView),
    ),
];
