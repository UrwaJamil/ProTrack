import 'package:go_router/go_router.dart';

import 'instant_meeting_screen.dart';
import 'meeting_call_screen.dart';
import 'meeting_detail_screen.dart';
import 'meeting_form_screen.dart';
import 'meetings_screen.dart';

/// Phase 13 routes, shared by `app_router.dart` and the dev preview's
/// router. Full-screen routes on both dashboards (no new tab); what each
/// screen allows comes from the meeting / project, never the route.
/// `new` comes before `:meetingId` so it isn't read as an id.
List<RouteBase> meetingRoutes() => [
  GoRoute(
    path: '/leader/meetings',
    builder: (context, state) => const MeetingsScreen(adminView: true),
    routes: [
      GoRoute(
        path: 'new',
        builder: (context, state) => const MeetingFormScreen(),
      ),
      GoRoute(
        path: 'instant',
        builder: (context, state) => const InstantMeetingScreen(),
      ),
      GoRoute(
        path: ':meetingId',
        builder: (context, state) =>
            MeetingDetailScreen(meetingId: state.pathParameters['meetingId']!),
        routes: [
          GoRoute(
            path: 'edit',
            builder: (context, state) => MeetingFormScreen(
              meetingId: state.pathParameters['meetingId']!,
            ),
          ),
        ],
      ),
    ],
  ),
  GoRoute(
    path: '/member/meetings',
    builder: (context, state) => const MeetingsScreen(adminView: false),
    routes: [
      GoRoute(
        path: ':meetingId',
        builder: (context, state) =>
            MeetingDetailScreen(meetingId: state.pathParameters['meetingId']!),
      ),
    ],
  ),
  // The in-app call, both roles: a top-level route, so it covers the
  // dashboard (no bottom nav). Who may join comes from the meeting.
  GoRoute(
    path: '/meeting/:meetingId/call',
    builder: (context, state) =>
        MeetingCallScreen(meetingId: state.pathParameters['meetingId']!),
  ),
];
