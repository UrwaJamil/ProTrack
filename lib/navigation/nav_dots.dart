import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/chat/application/chat_providers.dart';
import '../features/meetings/application/live_meetings.dart';

/// The Chat tab's index on both dashboards.
const chatTabIndex = 2;

/// The Meet tab's index on both dashboards.
const meetTabIndex = 3;

/// The small dots on the bottom bar / rail, the same for Admins and
/// Members: Chat while any conversation is unread for me, Meet while a
/// meeting of mine is live or starts within 10 minutes (exactly when
/// Home's Live meeting card shows).
final navDotIndexesProvider = Provider.autoDispose<Set<int>>(
  (ref) => {
    if (ref.watch(hasUnreadChatsProvider)) chatTabIndex,
    if (ref.watch(hasLiveMeetingProvider)) meetTabIndex,
  },
);
