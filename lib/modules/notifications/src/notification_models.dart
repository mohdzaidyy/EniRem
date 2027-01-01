/// Message template category (`specs/01-data-model.md`).
enum MessageTemplateType { ready, trial, reminder, custom }

extension MessageTemplateTypeLabel on MessageTemplateType {
  String get label => switch (this) {
    MessageTemplateType.ready => 'Ready',
    MessageTemplateType.trial => 'Trial',
    MessageTemplateType.reminder => 'Reminder',
    MessageTemplateType.custom => 'Custom',
  };
}

/// Reusable WhatsApp message template with `{name}`, `{item}`, `{date}`, `{balance}`
/// placeholders (`specs/01-data-model.md`).
class MessageTemplate {
  const MessageTemplate({
    required this.id,
    required this.type,
    required this.name,
    required this.text,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
  });

  final String id;
  final MessageTemplateType type;
  final String name;
  final String text;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  MessageTemplate copyWith({
    MessageTemplateType? type,
    String? name,
    String? text,
    DateTime? updatedAt,
  }) {
    return MessageTemplate(
      id: id,
      type: type ?? this.type,
      name: name ?? this.name,
      text: text ?? this.text,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'type': type.name,
    'name': name,
    'text': text,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory MessageTemplate.fromMap(Map<String, Object?> map) {
    final String rawType = (map['type'] as String?) ?? 'custom';
    final MessageTemplateType type = MessageTemplateType.values.firstWhere(
      (MessageTemplateType t) => t.name == rawType,
      orElse: () => MessageTemplateType.custom,
    );
    return MessageTemplate(
      id: (map['id'] as String?) ?? '',
      type: type,
      name: (map['name'] as String?) ?? '',
      text: (map['text'] as String?) ?? '',
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MessageTemplate &&
        other.id == id &&
        other.type == type &&
        other.name == name &&
        other.text == text &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, type, name, text, createdAt, createdBy, updatedAt);
}

/// Local reminder bucket (`specs/02-business-rules.md`).
enum ReminderCategory {
  overdue,
  dueToday,
  dueTomorrow,
  bookedOrCuttingTwoDays,
}

/// Scheduled local notification entry persisted across restarts.
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.category,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.itemIds,
  });

  final String id;
  final ReminderCategory category;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final List<String> itemIds;

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'category': category.name,
    'scheduledAt': scheduledAt.toIso8601String(),
    'title': title,
    'body': body,
    'itemIds': itemIds,
  };

  factory ScheduledReminder.fromMap(Map<String, Object?> map) {
    final String rawCat = (map['category'] as String?) ?? 'dueToday';
    final ReminderCategory category = ReminderCategory.values.firstWhere(
      (ReminderCategory c) => c.name == rawCat,
      orElse: () => ReminderCategory.dueToday,
    );
    final List<String> items =
        (map['itemIds'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => e.toString())
            .toList();
    return ScheduledReminder(
      id: (map['id'] as String?) ?? '',
      category: category,
      scheduledAt: _parseDate(map['scheduledAt']),
      title: (map['title'] as String?) ?? '',
      body: (map['body'] as String?) ?? '',
      itemIds: items,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ScheduledReminder) return false;
    if (other.id != id ||
        other.category != category ||
        other.scheduledAt != scheduledAt ||
        other.title != title ||
        other.body != body ||
        other.itemIds.length != itemIds.length) {
      return false;
    }
    for (int i = 0; i < itemIds.length; i++) {
      if (other.itemIds[i] != itemIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    scheduledAt,
    title,
    body,
    Object.hashAll(itemIds),
  );
}

/// Platform-agnostic local notification scheduler seam.
abstract interface class LocalNotificationScheduler {
  Future<List<ScheduledReminder>> pendingReminders();
  Future<void> replaceAll(List<ScheduledReminder> reminders);
}

/// Public repository for WhatsApp message templates (`specs/06-architecture.md`).
abstract interface class MessageTemplatesRepository {
  Stream<List<MessageTemplate>> watchTemplates();
  Future<List<MessageTemplate>> listTemplates();
  Future<MessageTemplate> saveTemplate({
    String? id,
    required MessageTemplateType type,
    required String name,
    required String text,
    required String actorId,
  });
  Future<void> deleteTemplate(String id);
}

/// Public repository for computing and persisting local reminders.
abstract interface class RemindersRepository {
  Future<List<ScheduledReminder>> refreshReminders({DateTime? now});
  Future<List<ScheduledReminder>> getScheduledReminders();
  Stream<List<ScheduledReminder>> watchScheduledReminders();
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}
