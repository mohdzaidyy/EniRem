import 'dart:async';

import '../../orders/orders.dart';
import '../../scheduling/scheduling.dart';
import 'local_notification_scheduler.dart';
import 'notification_models.dart';
import 'notification_rules.dart';

/// In-memory implementation of [MessageTemplatesRepository] for tests/previews.
class InMemoryMessageTemplatesRepository implements MessageTemplatesRepository {
  InMemoryMessageTemplatesRepository({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    for (final MessageTemplate tpl in defaultMessageTemplates(_clock().toUtc())) {
      _templates[tpl.id] = tpl;
    }
  }

  final DateTime Function() _clock;
  final Map<String, MessageTemplate> _templates = <String, MessageTemplate>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _sequence = 0;

  List<MessageTemplate> _sorted() {
    final List<MessageTemplate> list = _templates.values.toList();
    list.sort((MessageTemplate a, MessageTemplate b) {
      final int byType = a.type.index.compareTo(b.type.index);
      if (byType != 0) return byType;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  @override
  Stream<List<MessageTemplate>> watchTemplates() async* {
    yield _sorted();
    await for (final void _ in _changes.stream) {
      yield _sorted();
    }
  }

  @override
  Future<List<MessageTemplate>> listTemplates() async => _sorted();

  @override
  Future<MessageTemplate> saveTemplate({
    String? id,
    required MessageTemplateType type,
    required String name,
    required String text,
    required String actorId,
  }) async {
    final DateTime now = _clock().toUtc();
    final MessageTemplate? existing = id != null ? _templates[id] : null;
    final String resolvedId =
        id ?? 'tpl-${now.microsecondsSinceEpoch}-${++_sequence}';
    final MessageTemplate saved = MessageTemplate(
      id: resolvedId,
      type: type,
      name: name.trim(),
      text: text.trim(),
      createdAt: existing?.createdAt ?? now,
      createdBy: existing?.createdBy ?? actorId,
      updatedAt: now,
    );
    _templates[resolvedId] = saved;
    _changes.add(null);
    return saved;
  }

  @override
  Future<void> deleteTemplate(String id) async {
    _templates.remove(id);
    _changes.add(null);
  }

  void dispose() {
    _changes.close();
  }
}

/// Shared [RemindersRepository] coordinating orders, settings, and local scheduler.
class BoutiqueRemindersRepository implements RemindersRepository {
  BoutiqueRemindersRepository({
    required this.ordersRepository,
    required this.schedulingRepository,
    LocalNotificationScheduler? scheduler,
    DateTime Function()? clock,
  }) : _scheduler = scheduler ?? InMemoryLocalNotificationScheduler(),
       _clock = clock ?? DateTime.now;

  final OrdersRepository ordersRepository;
  final SchedulingRepository schedulingRepository;
  final LocalNotificationScheduler _scheduler;
  final DateTime Function() _clock;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  @override
  Future<List<ScheduledReminder>> refreshReminders({DateTime? now}) async {
    final List<OrderAggregate> pending = await ordersRepository.pending();
    final SchedulingSettings settings =
        await schedulingRepository.getSettings();
    final List<ScheduledReminder> reminders = computeReminders(
      orders: pending,
      reminderTime: settings.reminderTime,
      now: now ?? _clock(),
    );
    await _scheduler.replaceAll(reminders);
    _changes.add(null);
    return reminders;
  }

  @override
  Future<List<ScheduledReminder>> getScheduledReminders() =>
      _scheduler.pendingReminders();

  @override
  Stream<List<ScheduledReminder>> watchScheduledReminders() async* {
    yield await _scheduler.pendingReminders();
    await for (final void _ in _changes.stream) {
      yield await _scheduler.pendingReminders();
    }
  }

  void dispose() {
    _changes.close();
  }
}
