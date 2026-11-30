import 'package:go_router/go_router.dart';

import '../../leave/presentation/monthly_leave_screen.dart';
import '../../meetings/presentation/meeting_record_screen.dart';
import '../../meetings/presentation/meeting_records_screen.dart';
import '../../team/presentation/all_members_screen.dart';
import 'appearance_screen.dart';
import 'change_password_screen.dart';
import 'settings_paths.dart';

/// The screens opened from the Profile tab's settings list. Shared by
/// `app_router.dart` and the preview router. `/leader/...` routes are
/// Admin-only: `authRedirect` sends Members away from every `/leader` path.
List<GoRoute> settingsRoutes() => [
  GoRoute(
    path: appearancePath,
    builder: (context, state) => const AppearanceScreen(),
  ),
  GoRoute(
    path: changePasswordPath,
    builder: (context, state) => const ChangePasswordScreen(),
  ),
  GoRoute(
    path: monthlyLeavePath,
    builder: (context, state) => const MonthlyLeaveScreen(),
  ),
  GoRoute(
    path: allMembersPath,
    builder: (context, state) => const AllMembersScreen(),
  ),
  GoRoute(
    path: meetingRecordsPath,
    builder: (context, state) => const MeetingRecordsScreen(),
    routes: [
      GoRoute(
        path: ':meetingId',
        builder: (context, state) => MeetingRecordScreen(
          meetingId: state.pathParameters['meetingId']!,
        ),
      ),
    ],
  ),
];
