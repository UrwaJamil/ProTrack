import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/state_views.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../projects/application/projects_providers.dart';
import '../../application/chat_providers.dart';
import '../../application/chat_time.dart';
import 'day_separator.dart';
import 'group_avatar.dart';
import 'message_bubble.dart';

/// The messages of an existing conversation, newest at the bottom, with
/// day separators. Scrolling to the top loads older messages (also a
/// "Load older" button); while they load, the current ones stay.
class MessagesList extends ConsumerWidget {
  const MessagesList({super.key, required this.cid, this.senderNames});

  final String cid;

  /// Groups: each member's first name by uid, shown (colored) above other
  /// people's bubbles. `null` in 1:1 chats.
  final Map<String, String>? senderNames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(chatMessagesProvider(cid));
    final messages = async.value;
    if (messages == null) {
      if (async.hasError) {
        return ErrorState(
          message: "We couldn't load the messages.",
          onRetry: () => ref.invalidate(chatMessagesProvider(cid)),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    final me = ref.watch(currentUidProvider);
    final now = ref.watch(chatClockProvider)();
    final limit = ref.watch(messageLimitProvider(cid));
    final hasOlder = messages.length >= limit;
    final loadingOlder = async.isLoading;
    final items = chatItems(messages, now: now);
    void loadOlder() =>
        ref.read(messageLimitProvider(cid).notifier).loadOlder();

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: items.length + (hasOlder ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == items.length) {
          return _LoadOlder(loading: loadingOlder, onLoadOlder: loadOlder);
        }
        return switch (items[i]) {
          DayItem(:final day) => DaySeparator(
            label: chatDayLabel(day, now: now),
          ),
          MessageItem(:final message) => Padding(
            key: ValueKey('message-${message.id}'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: _withSenderAvatar(
              message.senderId,
              mine: message.senderId == me,
              child: MessageBubble(
                text: message.text,
                time: chatClock(message.createdAt ?? now),
                mine: message.senderId == me,
                senderName: senderNames == null
                    ? null
                    : senderNames![message.senderId] ?? 'Unknown',
                senderColor: senderNames == null
                    ? null
                    : senderColor(context, message.senderId),
              ),
            ),
          ),
        };
      },
    );
  }

  /// Groups: a small avatar (photo or initials) beside other people's
  /// bubbles; never beside mine, never in 1:1 chats.
  Widget _withSenderAvatar(
    String senderId, {
    required bool mine,
    required Widget child,
  }) {
    if (senderNames == null || mine) return child;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        UserAvatar(
          key: ValueKey('sender-avatar-$senderId'),
          uid: senderId,
          name: senderNames![senderId] ?? '?',
          size: 28,
        ),
        const SizedBox(width: 6),
        Expanded(child: child),
      ],
    );
  }
}

/// Top of the list: built only when scrolled near it, which loads the
/// next older page; the button is there too.
class _LoadOlder extends StatefulWidget {
  const _LoadOlder({required this.loading, required this.onLoadOlder});

  final bool loading;
  final VoidCallback onLoadOlder;

  @override
  State<_LoadOlder> createState() => _LoadOlderState();
}

class _LoadOlderState extends State<_LoadOlder> {
  @override
  void initState() {
    super.initState();
    // Once per time the top comes into view, not on every rebuild.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.loading) widget.onLoadOlder();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: widget.loading
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : TextButton.icon(
                onPressed: widget.onLoadOlder,
                icon: const Icon(Icons.history),
                label: const Text('Load older'),
              ),
      ),
    );
  }
}
