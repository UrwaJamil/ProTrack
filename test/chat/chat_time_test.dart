import 'package:flutter_test/flutter_test.dart';

import 'package:team_project_manager/features/chat/application/chat_time.dart';
import 'package:team_project_manager/features/chat/data/chat_message.dart';

void main() {
  final now = DateTime(2026, 11, 9, 10); // Monday

  test('clock: 12-hour with AM / PM', () {
    expect(chatClock(DateTime(2026, 11, 9, 0, 5)), '12:05 AM');
    expect(chatClock(DateTime(2026, 11, 9, 9, 48)), '9:48 AM');
    expect(chatClock(DateTime(2026, 11, 9, 12)), '12:00 PM');
    expect(chatClock(DateTime(2026, 11, 9, 15, 7)), '3:07 PM');
  });

  test('day labels: Today, Yesterday, else the date', () {
    expect(chatDayLabel(DateTime(2026, 11, 9, 1), now: now), 'Today');
    expect(chatDayLabel(DateTime(2026, 11, 8, 23), now: now), 'Yesterday');
    expect(chatDayLabel(DateTime(2026, 11, 2), now: now), 'Nov 2, 2026');
  });

  test('relative time on the Chats list', () {
    expect(relativeChatTime(now, now: now), 'now');
    expect(relativeChatTime(DateTime(2026, 11, 9, 9, 55), now: now), '5m');
    expect(relativeChatTime(DateTime(2026, 11, 9, 7), now: now), '3h');
    expect(relativeChatTime(DateTime(2026, 11, 8, 22), now: now), 'Yesterday');
    expect(relativeChatTime(DateTime(2026, 11, 5, 12), now: now), 'Thu');
    expect(relativeChatTime(DateTime(2026, 10, 17), now: now), 'Oct 17');
    expect(
      relativeChatTime(DateTime(2025, 12, 1), now: now),
      'Dec 1, 2025',
    );
  });

  test('items: a day separator after the oldest message of each day', () {
    ChatMessage m(String id, DateTime? at) =>
        ChatMessage(id: id, senderId: 'a', text: id, createdAt: at);
    final newestFirst = [
      m('pending', null), // counts as now (today)
      m('t2', DateTime(2026, 11, 9, 9)),
      m('t1', DateTime(2026, 11, 9, 8)),
      m('y1', DateTime(2026, 11, 8, 17)),
    ];
    final items = chatItems(newestFirst, now: now);
    String describe(ChatItem i) => switch (i) {
      MessageItem(:final message) => message.id,
      DayItem(:final day) => 'day ${day.day}',
    };
    expect(items.map(describe), [
      'pending',
      't2',
      't1',
      'day 9',
      'y1',
      'day 8',
    ]);
    expect(chatItems(const [], now: now), isEmpty);
  });
}
