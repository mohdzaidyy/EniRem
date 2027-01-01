import 'dart:async';

import '../../orders/orders.dart';
import 'scheduling_models.dart';
import 'scheduling_rules.dart';

/// Deterministic in-memory [SchedulingRepository] for tests and previews.
class InMemorySchedulingRepository implements SchedulingRepository {
  InMemorySchedulingRepository({
    required this.ordersRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final OrdersRepository ordersRepository;
  final DateTime Function() _clock;
  SchedulingSettings _settings = SchedulingSettings.defaults();
  final Map<String, CalendarDay> _days = <String, CalendarDay>{};

  final StreamController<SchedulingSettings> _settingsController =
      StreamController<SchedulingSettings>.broadcast();
  final StreamController<List<CalendarDay>> _daysController =
      StreamController<List<CalendarDay>>.broadcast();

  List<CalendarDay> _sortedDays() {
    final List<CalendarDay> list = _days.values.toList();
    list.sort((CalendarDay a, CalendarDay b) => a.dateKey.compareTo(b.dateKey));
    return list;
  }

  @override
  Stream<SchedulingSettings> watchSettings() async* {
    yield _settings;
    await for (final SchedulingSettings s in _settingsController.stream) {
      yield s;
    }
  }

  @override
  Future<SchedulingSettings> getSettings() async => _settings;

  @override
  Future<SchedulingSettings> saveSettings({
    required int dailySuitLimit,
    required String reminderTime,
    required String actorId,
  }) async {
    validateSchedulingSettings(
      dailySuitLimit: dailySuitLimit,
      reminderTime: reminderTime,
    );
    _settings = SchedulingSettings(
      dailySuitLimit: dailySuitLimit,
      reminderTime: reminderTime.trim(),
      updatedAt: _clock().toUtc(),
      updatedBy: actorId,
    );
    if (!_settingsController.isClosed) {
      _settingsController.add(_settings);
    }
    return _settings;
  }

  @override
  Stream<List<CalendarDay>> watchCalendarDays() async* {
    yield _sortedDays();
    await for (final List<CalendarDay> list in _daysController.stream) {
      yield list;
    }
  }

  @override
  Future<CalendarDay?> getDay(DateTime date) async =>
      _days[formatDateKey(date)];

  @override
  Future<CalendarDay> markDay({
    required DateTime date,
    required CalendarDayType type,
    String? note,
    required String actorId,
  }) async {
    final String key = formatDateKey(date);
    final DateTime now = _clock().toUtc();
    final DateTime dateOnly = dateOnlyLocal(date);
    final String? cleanNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : null;

    final CalendarDay? existing = _days[key];
    final CalendarDay saved = existing != null
        ? existing.copyWith(
            type: type,
            note: cleanNote,
            clearNote: cleanNote == null,
            updatedAt: now,
          )
        : CalendarDay(
            id: key,
            dateKey: key,
            date: DateTime.utc(dateOnly.year, dateOnly.month, dateOnly.day),
            type: type,
            note: cleanNote,
            createdAt: now,
            createdBy: actorId,
            updatedAt: now,
          );
    _days[key] = saved;
    if (!_daysController.isClosed) {
      _daysController.add(_sortedDays());
    }
    return saved;
  }

  @override
  Future<void> clearDay(DateTime date) async {
    _days.remove(formatDateKey(date));
    if (!_daysController.isClosed) {
      _daysController.add(_sortedDays());
    }
  }

  Future<List<OrderAggregate>> _allOrders() async {
    final List<OrderAggregate> open = await ordersRepository.pending();
    final List<OrderAggregate> closed = await ordersRepository.history();
    return <OrderAggregate>[...open, ...closed];
  }

  @override
  Future<DayLoad> loadFor(DateTime date) async {
    final List<OrderAggregate> all = await _allOrders();
    final CalendarDay? marked = await getDay(date);
    return computeDayLoad(
      date: date,
      orders: all,
      dailySuitLimit: _settings.dailySuitLimit,
      calendarDay: marked,
    );
  }

  @override
  Future<DateCheckResult> checkDeliveryDate({
    required DateTime date,
    int additionalSuits = 0,
    bool isNewItem = true,
    DateTime? today,
  }) async {
    final DayLoad load = await loadFor(date);
    return evaluateDeliveryDate(
      load: load,
      additionalSuits: additionalSuits,
      isNewItem: isNewItem,
      today: today ?? _clock(),
    );
  }

  Future<void> dispose() async {
    await _settingsController.close();
    await _daysController.close();
  }
}
