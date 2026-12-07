import '../../../core/utils/date_format.dart';
import '../data/chat_message.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Local midnight of [t].
DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// "3:05 PM", under each bubble.
String chatClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// Day separator text: "Today", "Yesterday", else "Nov 17, 2026".
String chatDayLabel(DateTime day, {required DateTime now}) {
  final diff = dayOf(now).difference(dayOf(day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return formatDate(day);
}

/// The Chats list's time: "now", "5m", "3h" (today), "Yesterday", a
/// weekday within the week, else "Nov 17" (or "Nov 17, 2025" another year).
String relativeChatTime(DateTime at, {required DateTime now}) {
  final ago = now.difference(at);
  final days = dayOf(now).difference(dayOf(at)).inDays;
  if (days <= 0) {
    if (ago.inMinutes < 1) return 'now';
    if (ago.inMinutes < 60) return '${ago.inMinutes}m';
    return '${ago.inHours}h';
  }
  if (days == 1) return 'Yesterday';
  if (days < 7) return _weekdays[at.weekday - 1];
  if (at.year == now.year) return '${_months[at.month - 1]} ${at.day}';
  return formatDate(at);
}

/// A row of the conversation: a message or the day separator above a
/// day's messages.
sealed class ChatItem {
  const ChatItem();
}

class MessageItem extends ChatItem {
  const MessageItem(this.message);
  final ChatMessage message;
}

class DayItem extends ChatItem {
  const DayItem(this.day);
  final DateTime day;
}

/// [newestFirst] messages with a [DayItem] after the oldest message of
/// each day, still newest first — so a reversed list shows each day's
/// separator above its messages. Pending messages (no time yet) count as
/// [now].
List<ChatItem> chatItems(
  List<ChatMessage> newestFirst, {
  required DateTime now,
}) {
  final items = <ChatItem>[];
  for (var i = 0; i < newestFirst.length; i++) {
    final m = newestFirst[i];
    items.add(MessageItem(m));
    final day = dayOf(m.createdAt ?? now);
    final older = i + 1 < newestFirst.length ? newestFirst[i + 1] : null;
    if (older == null || dayOf(older.createdAt ?? now) != day) {
      items.add(DayItem(day));
    }
  }
  return items;
}
