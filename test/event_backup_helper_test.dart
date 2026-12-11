import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viet_calendar/models/calendar_event.dart';
import 'package:viet_calendar/utils/event_backup_helper.dart';

void main() {
  group('EventBackupHelper', () {
    test('Export và Import giữ nguyên đầy đủ thông tin sự kiện', () {
      final events = [
        CalendarEvent(
          id: 'ev-1',
          title: 'Họp nhóm',
          description: 'Phòng A1',
          date: DateTime(2026, 12, 20),
          startTime: const TimeOfDay(hour: 9, minute: 30),
          endTime: const TimeOfDay(hour: 11, minute: 0),
          type: EventType.personal,
          repeatType: RepeatType.weekly,
          color: const Color(0xFF4CAF50),
          hasNotification: true,
          notificationMinutesBefore: 15,
          isAllDay: false,
        ),
        CalendarEvent(
          id: 'ev-2',
          title: 'Giỗ ông nội',
          date: DateTime(2026, 5, 10),
          type: EventType.reminder,
          repeatType: RepeatType.yearly,
          isAllDay: true,
          isLunarBased: true,
          lunarDay: 24,
          lunarMonth: 3,
        ),
      ];

      final jsonStr = EventBackupHelper.exportToJson(events);
      final result = EventBackupHelper.parseFromJson(jsonStr);

      expect(result.skippedCount, equals(0));
      expect(result.events.length, equals(2));

      expect(result.events[0].id, equals('ev-1'));
      expect(result.events[0].title, equals('Họp nhóm'));
      expect(result.events[0].startTime, equals(const TimeOfDay(hour: 9, minute: 30)));
      expect(result.events[0].endTime, equals(const TimeOfDay(hour: 11, minute: 0)));
      expect(result.events[0].repeatType, equals(RepeatType.weekly));

      expect(result.events[1].id, equals('ev-2'));
      expect(result.events[1].isLunarBased, isTrue);
      expect(result.events[1].lunarDay, equals(24));
      expect(result.events[1].lunarMonth, equals(3));
    });

    test('Tự sinh UUID khi sự kiện import thiếu id', () {
      const raw = '[{"title": "Sự kiện mới", "date": "2026-12-25T00:00:00.000"}]';
      final result = EventBackupHelper.parseFromJson(raw);

      expect(result.events.length, equals(1));
      expect(result.events.first.id, isNotEmpty);
      expect(result.events.first.title, equals('Sự kiện mới'));
    });

    test('Ném FormatException khi JSON không hợp lệ', () {
      expect(
        () => EventBackupHelper.parseFromJson('not json'),
        throwsFormatException,
      );
      expect(
        () => EventBackupHelper.parseFromJson('{"app": "viet_calendar"}'),
        throwsFormatException,
      );
    });
  });
}
