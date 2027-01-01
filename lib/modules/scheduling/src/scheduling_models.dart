import '../../orders/orders.dart';

/// Calendar day marker type (`specs/01-data-model.md`).
enum CalendarDayType { holiday, reserved }

extension CalendarDayTypeLabel on CalendarDayType {
  String get label => switch (this) {
    CalendarDayType.holiday => 'Holiday',
    CalendarDayType.reserved => 'Reserved',
  };
}

/// Thrown when scheduling input violates domain rules.
class SchedulingValidationException implements Exception {
  const SchedulingValidationException(this.message);
  final String message;

  @override
  String toString() => 'SchedulingValidationException: $message';
}

/// Marked Holiday or Reserved date (`specs/01-data-model.md`).
class CalendarDay {
  const CalendarDay({
    required this.id,
    required this.dateKey,
    required this.date,
    required this.type,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.note,
  });

  final String id;

  /// Canonical `yyyy-MM-dd` key in local boutique date.
  final String dateKey;
  final DateTime date;
  final CalendarDayType type;
  final String? note;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  CalendarDay copyWith({
    CalendarDayType? type,
    String? note,
    bool clearNote = false,
    DateTime? updatedAt,
  }) {
    return CalendarDay(
      id: id,
      dateKey: dateKey,
      date: date,
      type: type ?? this.type,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'dateKey': dateKey,
    'date': date.toUtc().toIso8601String(),
    'type': type.name,
    'note': note,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory CalendarDay.fromMap(Map<String, Object?> map, {String? fallbackId}) {
    final String rawType =
        (map['type'] as String?) ?? CalendarDayType.holiday.name;
    final CalendarDayType type = CalendarDayType.values.firstWhere(
      (CalendarDayType t) => t.name == rawType,
      orElse: () => CalendarDayType.holiday,
    );
    final String? rawNote = map['note'] as String?;
    return CalendarDay(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      dateKey: (map['dateKey'] as String?) ?? fallbackId ?? '',
      date: _parseDate(map['date']),
      type: type,
      note: (rawNote != null && rawNote.trim().isNotEmpty)
          ? rawNote.trim()
          : null,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}

/// Global boutique scheduling & reminder settings (`specs/01-data-model.md`).
class SchedulingSettings {
  const SchedulingSettings({
    this.dailySuitLimit = 4,
    this.reminderTime = '09:00',
    required this.updatedAt,
    required this.updatedBy,
  });

  final int dailySuitLimit;
  final String reminderTime;
  final DateTime updatedAt;
  final String updatedBy;

  static SchedulingSettings defaults() => SchedulingSettings(
    dailySuitLimit: 4,
    reminderTime: '09:00',
    updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    updatedBy: 'system',
  );

  SchedulingSettings copyWith({
    int? dailySuitLimit,
    String? reminderTime,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return SchedulingSettings(
      dailySuitLimit: dailySuitLimit ?? this.dailySuitLimit,
      reminderTime: reminderTime ?? this.reminderTime,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'dailySuitLimit': dailySuitLimit,
    'reminderTime': reminderTime,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'updatedBy': updatedBy,
  };

  factory SchedulingSettings.fromMap(Map<String, Object?> map) {
    return SchedulingSettings(
      dailySuitLimit: (map['dailySuitLimit'] as num?)?.toInt() ?? 4,
      reminderTime: (map['reminderTime'] as String?) ?? '09:00',
      updatedAt: _parseDate(map['updatedAt']),
      updatedBy: (map['updatedBy'] as String?) ?? '',
    );
  }
}

/// Summary of items and suits due on a specific calendar date.
class DayLoad {
  const DayLoad({
    required this.date,
    required this.orderCount,
    required this.itemCount,
    required this.suitCount,
    required this.items,
    required this.dailySuitLimit,
    this.calendarDay,
  });

  final DateTime date;
  final int orderCount;
  final int itemCount;
  final int suitCount;
  final List<OrderItem> items;
  final int dailySuitLimit;
  final CalendarDay? calendarDay;

  bool get exceedsLimit => suitCount > dailySuitLimit;
}

/// Validation and warning result when picking a delivery date.
class DateCheckResult {
  const DateCheckResult({
    required this.load,
    required this.isPastDate,
    required this.exceedsSuitLimit,
    required this.suitCountAfterAdd,
    required this.warnings,
  });

  final DayLoad load;
  final bool isPastDate;
  final bool exceedsSuitLimit;
  final int suitCountAfterAdd;
  final List<String> warnings;

  /// Saving is rejected only for past dates on new items.
  bool get canSave => !isPastDate;
}

/// Public interface consumed by UI screens (never exposes Firestore).
abstract interface class SchedulingRepository {
  Stream<SchedulingSettings> watchSettings();
  Future<SchedulingSettings> getSettings();
  Future<SchedulingSettings> saveSettings({
    required int dailySuitLimit,
    required String reminderTime,
    required String actorId,
  });

  Stream<List<CalendarDay>> watchCalendarDays();
  Future<CalendarDay?> getDay(DateTime date);
  Future<CalendarDay> markDay({
    required DateTime date,
    required CalendarDayType type,
    String? note,
    required String actorId,
  });
  Future<void> clearDay(DateTime date);

  Future<DayLoad> loadFor(DateTime date);
  Future<DateCheckResult> checkDeliveryDate({
    required DateTime date,
    int additionalSuits = 0,
    bool isNewItem = true,
    DateTime? today,
  });
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) {
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}
