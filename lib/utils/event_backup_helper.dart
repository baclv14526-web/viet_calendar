import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/calendar_event.dart';

class EventImportResult {
  final List<CalendarEvent> events;
  final int skippedCount;

  const EventImportResult({
    required this.events,
    this.skippedCount = 0,
  });
}

class EventBackupHelper {
  static const int currentFormatVersion = 1;
  static const _uuid = Uuid();

  /// Xuất danh sách sự kiện sang chuỗi JSON định dạng chuẩn
  static String exportToJson(List<CalendarEvent> events) {
    final payload = {
      'app': 'viet_calendar',
      'version': currentFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'count': events.length,
      'events': events.map((e) => e.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Phân tích chuỗi JSON thành danh sách CalendarEvent hợp lệ.
  /// Hỗ trợ cả object `{ "events": [...] }` và mảng `[...]` trực tiếp.
  static EventImportResult parseFromJson(String rawJson) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Dữ liệu JSON trống.');
    }

    final dynamic decoded = jsonDecode(trimmed);
    final List<dynamic> rawList;

    if (decoded is Map<String, dynamic>) {
      final eventsField = decoded['events'];
      if (eventsField is! List) {
        throw const FormatException(
            'JSON không hợp lệ: thiếu danh sách "events".');
      }
      rawList = eventsField;
    } else if (decoded is List) {
      rawList = decoded;
    } else {
      throw const FormatException('Định dạng JSON không được hỗ trợ.');
    }

    final List<CalendarEvent> validEvents = [];
    int skipped = 0;

    for (final item in rawList) {
      if (item is! Map) {
        skipped++;
        continue;
      }
      try {
        final map = Map<String, dynamic>.from(item);
        final event = _parseEventMap(map);
        validEvents.add(event);
      } catch (_) {
        skipped++;
      }
    }

    if (validEvents.isEmpty && rawList.isNotEmpty) {
      throw const FormatException(
          'Không tìm thấy sự kiện hợp lệ nào trong dữ liệu JSON.');
    }

    return EventImportResult(events: validEvents, skippedCount: skipped);
  }

  static CalendarEvent _parseEventMap(Map<String, dynamic> map) {
    final title = (map['title'] as String?)?.trim() ?? '';
    if (title.isEmpty) {
      throw const FormatException('Thiếu tiêu đề sự kiện');
    }

    final dateRaw = map['date'];
    if (dateRaw is! String || dateRaw.trim().isEmpty) {
      throw const FormatException('Thiếu ngày sự kiện');
    }
    final date = DateTime.parse(dateRaw);

    final idRaw = (map['id'] as String?)?.trim();
    final id = (idRaw != null && idRaw.isNotEmpty) ? idRaw : _uuid.v4();

    final typeIndex = map['type'] is int ? map['type'] as int : 0;
    final type = (typeIndex >= 0 && typeIndex < EventType.values.length)
        ? EventType.values[typeIndex]
        : EventType.personal;

    final repeatIndex = map['repeatType'] is int ? map['repeatType'] as int : 0;
    final repeatType =
        (repeatIndex >= 0 && repeatIndex < RepeatType.values.length)
            ? RepeatType.values[repeatIndex]
            : RepeatType.none;

    final colorVal = map['color'] is int ? map['color'] as int : 0xFF2196F3;

    TimeOfDay? startTime;
    if (map['startTimeHour'] is int && map['startTimeMinute'] is int) {
      startTime = TimeOfDay(
        hour: (map['startTimeHour'] as int).clamp(0, 23),
        minute: (map['startTimeMinute'] as int).clamp(0, 59),
      );
    }

    TimeOfDay? endTime;
    if (map['endTimeHour'] is int && map['endTimeMinute'] is int) {
      endTime = TimeOfDay(
        hour: (map['endTimeHour'] as int).clamp(0, 23),
        minute: (map['endTimeMinute'] as int).clamp(0, 59),
      );
    }

    bool parseBoolFlag(dynamic value, {bool fallback = false}) {
      if (value is bool) return value;
      if (value is int) return value == 1;
      return fallback;
    }

    return CalendarEvent(
      id: id,
      title: title,
      description: map['description'] as String?,
      date: date,
      startTime: startTime,
      endTime: endTime,
      type: type,
      repeatType: repeatType,
      color: Color(colorVal),
      hasNotification: parseBoolFlag(map['hasNotification'], fallback: true),
      notificationMinutesBefore: map['notificationMinutesBefore'] as int?,
      isAllDay: parseBoolFlag(map['isAllDay'], fallback: false),
      isLunarBased: parseBoolFlag(map['isLunarBased'], fallback: false),
      lunarDay: map['lunarDay'] as int?,
      lunarMonth: map['lunarMonth'] as int?,
    );
  }
}
