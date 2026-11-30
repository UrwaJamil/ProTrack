import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/chat/application/chat_providers.dart';
import 'adaptive_shell.dart';
import 'protrack_app_bar.dart';

/// Member tabs: Home 0, My Tasks 1, Chat 2, Meet 3, Profile 4. Leave opens
/// from Home's Leave banner; notifications from the app bar bell. Chat and
/// Meet are the same screens as the Admin's (under /member/...).
const memberDestinations = [
  NavDestinationSpec(
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
    label: 'Home',
  ),
  NavDestinationSpec(
    icon: Icons.checklist_outlined,
    selectedIcon: Icons.checklist,
    label: 'My Tasks',
  ),
  NavDestinationSpec(
    icon: Icons.chat_bubble_outline,
    selectedIcon: Icons.chat_bubble,
    label: 'Chat',
  ),
  NavDestinationSpec(
    icon: Icons.videocam_outlined,
    selectedIcon: Icons.videocam,
    label: 'Meet',
  ),
  NavDestinationSpec(
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
    label: 'Profile',
  ),
];

class MemberShell extends ConsumerWidget {
  const MemberShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AdaptiveShell(
      appBar: const ProTrackAppBar(profileLocation: '/member/profile'),
      destinations: memberDestinations,
      // Chat (index 2) gets a dot while any conversation is unread.
      dotIndexes: {if (ref.watch(hasUnreadChatsProvider)) 2},
      selectedIndex: navigationShell.currentIndex,
      onDestinationSelected: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == navigationShell.currentIndex,
      ),
      body: navigationShell,
    );
  }
}
