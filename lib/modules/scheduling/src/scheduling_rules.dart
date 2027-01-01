import '../../orders/orders.dart';
import 'scheduling_models.dart';

/// Strips time components in local boutique timezone.
DateTime dateOnlyLocal(DateTime date) {
  final DateTime local = date.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Formats [date] as a canonical `yyyy-MM-dd` key.
String formatDateKey(DateTime date) {
  final DateTime d = dateOnlyLocal(date);
  final String y = d.year.toString().padLeft(4, '0');
  final String m = d.month.toString().padLeft(2, '0');
  final String day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Counts whether [item] counts toward the daily suit limit:
/// full fresh suits (`countsAsSuit && workType == WorkType.fresh`),
/// excluding `Cancelled`. `Delivered` items still count (`02-business-rules.md`).
bool countsTowardSuitLimit(OrderItem item) {
  if (item.status == OrderItemStatus.cancelled) return false;
  return item.countsAsSuit && item.workType == WorkType.fresh;
}

/// Computes day load for [date] from a list of orders.
DayLoad computeDayLoad({
  required DateTime date,
  required Iterable<OrderAggregate> orders,
  required int dailySuitLimit,
  CalendarDay? calendarDay,
}) {
  final DateTime target = dateOnlyLocal(date);
  final Set<String> orderIds = <String>{};
  final List<OrderItem> dueItems = <OrderItem>[];
  int suits = 0;

  for (final OrderAggregate agg in orders) {
    for (final OrderItem item in agg.items) {
      if (item.status == OrderItemStatus.cancelled) continue;
      if (dateOnlyLocal(item.deliveryDate) != target) continue;
      orderIds.add(agg.order.id);
      dueItems.add(item);
      if (countsTowardSuitLimit(item)) {
        suits += 1;
      }
    }
  }

  return DayLoad(
    date: target,
    orderCount: orderIds.length,
    itemCount: dueItems.length,
    suitCount: suits,
    items: dueItems,
    dailySuitLimit: dailySuitLimit,
    calendarDay: calendarDay,
  );
}

/// Evaluates delivery date rules and returns warnings + `canSave`.
DateCheckResult evaluateDeliveryDate({
  required DayLoad load,
  int additionalSuits = 0,
  required bool isNewItem,
  required DateTime today,
}) {
  final DateTime target = dateOnlyLocal(load.date);
  final DateTime refToday = dateOnlyLocal(today);
  final bool isPast = isNewItem && target.isBefore(refToday);

  final int suitCountAfterAdd = load.suitCount + additionalSuits;
  final bool exceedsLimit = suitCountAfterAdd > load.dailySuitLimit;
  final List<String> warnings = <String>[];

  if (isPast) {
    warnings.add('Past delivery dates are not allowed for new items.');
  }
  if (exceedsLimit) {
    warnings.add(
      'This will be suit $suitCountAfterAdd of ${load.dailySuitLimit} for this date.',
    );
  }
  if (load.calendarDay != null) {
    final CalendarDay day = load.calendarDay!;
    final String noteSuffix =
        day.note != null ? ': ${day.note}' : '';
    warnings.add('Marked as ${day.type.label}$noteSuffix.');
  }

  return DateCheckResult(
    load: load,
    isPastDate: isPast,
    exceedsSuitLimit: exceedsLimit,
    suitCountAfterAdd: suitCountAfterAdd,
    warnings: warnings,
  );
}

/// Validates scheduling settings before saving.
void validateSchedulingSettings({
  required int dailySuitLimit,
  required String reminderTime,
}) {
  if (dailySuitLimit < 1) {
    throw const SchedulingValidationException(
      'Daily suit limit must be at least 1.',
    );
  }
  if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(reminderTime.trim())) {
    throw const SchedulingValidationException(
      'Reminder time must be in HH:MM format.',
    );
  }
}
