import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/auth/application/auth_controller.dart';
import 'package:team_project_manager/features/auth/data/app_user.dart';
import 'package:team_project_manager/navigation/leader_shell.dart';
import 'package:team_project_manager/navigation/member_shell.dart';
import 'package:team_project_manager/routing/app_router.dart';

import 'support/fake_auth.dart';

AuthState _signedIn(UserRole role) => AuthState.authenticated(
  user: FakeUser('u'),
  profile: AppUser(
    uid: 'u',
    name: 'U',
    email: 'u@example.com',
    defaultRole: role,
    skillTags: const [],
    createdAt: DateTime(2026),
  ),
);

void main() {
  test('Admin tabs: Home, Calendar, Chat, Meet, Profile', () {
    expect(leaderDestinations.map((d) => d.label), [
      'Home',
      'Calendar',
      'Chat',
      'Meet',
      'Profile',
    ]);
  });

  test('Member tabs: Home, My Tasks, Chat, Meet, Profile', () {
    expect(memberDestinations.map((d) => d.label), [
      'Home',
      'My Tasks',
      'Chat',
      'Meet',
      'Profile',
    ]);
  });

  test('Members land on their Projects tab', () {
    expect(
      authRedirect(_signedIn(UserRole.member), '/splash'),
      '/member/projects',
    );
  });

  test('Home: everyone lands on Home (the Projects path), Admins too', () {
    expect(
      authRedirect(_signedIn(UserRole.leader), '/splash'),
      '/leader/projects',
    );
  });

  test(
    'Meet tab, Leave screens, Completed projects: each role only its own',
    () {
      const member = [
        '/member/meet',
        '/member/leave',
        '/member/leave/new',
        '/member/leave/l1',
        '/member/projects/completed',
      ];
      const leader = [
        '/leader/meet',
        '/leader/leave',
        '/leader/leave/new',
        '/leader/projects/completed',
      ];
      for (final path in member) {
        expect(authRedirect(_signedIn(UserRole.member), path), isNull);
        expect(
          authRedirect(_signedIn(UserRole.leader), path),
          '/leader/projects',
        );
      }
      for (final path in leader) {
        expect(authRedirect(_signedIn(UserRole.leader), path), isNull);
        // Members are still redirected from every /leader route.
        expect(
          authRedirect(_signedIn(UserRole.member), path),
          '/member/projects',
        );
      }
    },
  );

  test('the bell and Analytics pages are reachable outside the tabs', () {
    expect(authRedirect(_signedIn(UserRole.member), '/notifications'), isNull);
    expect(authRedirect(_signedIn(UserRole.leader), '/notifications'), isNull);
    expect(
      authRedirect(_signedIn(UserRole.leader), '/leader/analytics'),
      isNull,
    );
    // Analytics is Admin-only, like every /leader route.
    expect(
      authRedirect(_signedIn(UserRole.member), '/leader/analytics'),
      '/member/projects',
    );
  });

  test('Chat tab and the pushed Team page are Admin-only routes', () {
    for (final path in ['/leader/chat', '/leader/team']) {
      expect(authRedirect(_signedIn(UserRole.leader), path), isNull);
      expect(
        authRedirect(_signedIn(UserRole.member), path),
        '/member/projects',
      );
    }
  });

  test('Chat routes: each role reaches only its own dashboard', () {
    const member = [
      '/member/chat',
      '/member/chat/new',
      '/member/chat/u2',
      '/member/chat/g/grp1',
      '/member/chat/g/grp1/members',
    ];
    // Create group is Admin-dashboard only: Members are sent home.
    const leader = [
      '/leader/chat',
      '/leader/chat/new',
      '/leader/chat/u2',
      '/leader/chat/new-group',
      '/leader/chat/g/grp1',
      '/leader/chat/g/grp1/members',
    ];
    for (final path in member) {
      expect(authRedirect(_signedIn(UserRole.member), path), isNull);
      expect(
        authRedirect(_signedIn(UserRole.leader), path),
        '/leader/projects',
      );
    }
    for (final path in leader) {
      expect(authRedirect(_signedIn(UserRole.leader), path), isNull);
      expect(
        authRedirect(_signedIn(UserRole.member), path),
        '/member/projects',
      );
    }
  });

  test(
    'Settings: /settings/* for both roles; Admin-only pages redirect Members',
    () {
      for (final path in [
        '/settings/appearance',
        '/settings/change-password',
        '/settings/monthly-leave',
      ]) {
        expect(authRedirect(_signedIn(UserRole.member), path), isNull);
        expect(authRedirect(_signedIn(UserRole.leader), path), isNull);
      }
      for (final path in [
        '/leader/settings/team',
        '/leader/meeting-records',
        '/leader/meeting-records/mt1',
      ]) {
        expect(authRedirect(_signedIn(UserRole.leader), path), isNull);
        expect(
          authRedirect(_signedIn(UserRole.member), path),
          '/member/projects',
        );
      }
    },
  );

  test('creating a project is Admin-dashboard only', () {
    expect(
      authRedirect(_signedIn(UserRole.member), '/leader/projects/new'),
      '/member/projects',
    );
  });
}
