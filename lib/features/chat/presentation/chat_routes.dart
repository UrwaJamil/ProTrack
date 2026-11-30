import 'package:go_router/go_router.dart';

import 'chat_paths.dart';
import 'conversation_screen.dart';
import 'create_group_screen.dart';
import 'group_conversation_screen.dart';
import 'group_members_screen.dart';
import 'new_chat_screen.dart';

/// New chat, Create group (Admin), the 1:1 conversation and group screens,
/// pushed over the Chat tab, on both dashboards. Shared by
/// `app_router.dart` and the preview router. The Chat tab itself
/// (`/leader/chat`, `/member/chat`) is a shell branch.
List<GoRoute> chatRoutes() => [
  // Before ':uid' so "new-group" isn't read as a uid.
  GoRoute(
    path: newGroupPath,
    builder: (context, state) => const CreateGroupScreen(),
  ),
  for (final adminView in [true, false]) ...[
    // Before ':uid' so "new" isn't read as a uid.
    GoRoute(
      path: newChatPath(adminView: adminView),
      builder: (context, state) => NewChatScreen(adminView: adminView),
    ),
    GoRoute(
      path: '${chatsPath(adminView: adminView)}/g/:cid',
      builder: (context, state) => GroupConversationScreen(
        cid: state.pathParameters['cid']!,
        adminView: adminView,
      ),
      routes: [
        GoRoute(
          path: 'members',
          builder: (context, state) =>
              GroupMembersScreen(cid: state.pathParameters['cid']!),
        ),
      ],
    ),
    GoRoute(
      path: '${chatsPath(adminView: adminView)}/:uid',
      builder: (context, state) => ConversationScreen(
        otherUid: state.pathParameters['uid']!,
        adminView: adminView,
      ),
    ),
  ],
];
