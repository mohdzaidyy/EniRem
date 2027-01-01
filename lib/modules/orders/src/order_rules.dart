import 'order_models.dart';

/// Derives a collision-free per-owner prefix for offline order numbering.
///
/// Examples:
/// - `enirem.reema@gmail.com` → `RM`
/// - `enirem.uzair@gmail.com` → `UZ`
/// - Any other actor string → first 2 uppercase alphanumeric chars (fallback `OR`).
String orderNumberPrefixFor(String actorId) {
  final String lower = actorId.trim().toLowerCase();
  if (lower.contains('reema')) return 'RM';
  if (lower.contains('uzair')) return 'UZ';
  final String cleaned = actorId
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (cleaned.length >= 2) return cleaned.substring(0, 2);
  if (cleaned.length == 1) return '${cleaned}0';
  return 'OR';
}

/// Formats an offline-safe order number combining user prefix and sequence.
String formatOrderNumber(String prefix, int sequence) {
  final String padded = sequence.toString().padLeft(4, '0');
  return '$prefix-$padded';
}

/// An order is Pending while ANY item is not Delivered or Cancelled.
bool isOrderPending(Iterable<OrderItem> items) =>
    items.any((OrderItem item) => !item.status.isClosed);

/// True when an item's delivery date is strictly before [today] (date-only)
/// and the item is not Delivered or Cancelled.
bool isItemOverdue(OrderItem item, DateTime today) {
  if (item.status.isClosed) return false;
  final DateTime due = _dateOnly(item.deliveryDate);
  final DateTime ref = _dateOnly(today);
  return due.isBefore(ref);
}

/// True when an item's delivery date is [today] (date-only)
/// and the item is not Delivered or Cancelled.
bool isItemDueToday(OrderItem item, DateTime today) {
  if (item.status.isClosed) return false;
  final DateTime due = _dateOnly(item.deliveryDate);
  final DateTime ref = _dateOnly(today);
  return due == ref;
}

/// Calculates order total in whole rupees:
/// non-cancelled item prices + their purchase charges + extra charges - discount.
int orderTotal(OrderAggregate aggregate) {
  int total = 0;
  for (final OrderItem item in aggregate.items) {
    if (item.status == OrderItemStatus.cancelled) continue;
    total += item.price;
    for (final Purchase purchase in aggregate.purchasesForItem(item.id)) {
      total += purchase.amountCharged;
    }
  }
  for (final ExtraCharge charge in aggregate.order.extraCharges) {
    total += charge.amount;
  }
  return total - aggregate.order.discount;
}

/// Earliest delivery date among open (non-Delivered, non-Cancelled) items.
DateTime nearestOpenDeliveryDate(OrderAggregate aggregate) {
  DateTime? earliest;
  for (final OrderItem item in aggregate.items) {
    if (item.status.isClosed) continue;
    final DateTime d = _dateOnly(item.deliveryDate);
    if (earliest == null || d.isBefore(earliest)) {
      earliest = d;
    }
  }
  return earliest ?? _dateOnly(aggregate.order.orderDate);
}

/// Sorts pending orders by nearest open delivery date first.
List<OrderAggregate> sortPendingOrdersNearestFirst(
  Iterable<OrderAggregate> orders,
) {
  final List<OrderAggregate> list = orders.toList();
  list.sort((OrderAggregate a, OrderAggregate b) {
    final int byDue = nearestOpenDeliveryDate(
      a,
    ).compareTo(nearestOpenDeliveryDate(b));
    if (byDue != 0) return byDue;
    return a.order.orderDate.compareTo(b.order.orderDate);
  });
  return list;
}

/// Groups pending orders into Today, Overdue, and all Pending (nearest date first).
({
  List<OrderAggregate> today,
  List<OrderAggregate> overdue,
  List<OrderAggregate> pending,
})
homeOrderBuckets(Iterable<OrderAggregate> pendingOrders, DateTime today) {
  final List<OrderAggregate> sorted = sortPendingOrdersNearestFirst(
    pendingOrders,
  );
  final List<OrderAggregate> dueToday = sorted
      .where(
        (OrderAggregate agg) =>
            agg.items.any((OrderItem i) => isItemDueToday(i, today)),
      )
      .toList();
  final List<OrderAggregate> overdue = sorted
      .where(
        (OrderAggregate agg) =>
            agg.items.any((OrderItem i) => isItemOverdue(i, today)),
      )
      .toList();
  return (today: dueToday, overdue: overdue, pending: sorted);
}

DateTime _dateOnly(DateTime d) {
  final DateTime local = d.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// Creates a deep immutable [MeasurementSnapshot] from raw values so later
/// changes to the source measurement never mutate existing order items.
MeasurementSnapshot buildMeasurementSnapshot({
  required Map<String, String> values,
  String? sourceMeasurementId,
  String? templateId,
  DateTime? date,
  String? note,
  bool sampleGarmentGiven = false,
}) {
  return MeasurementSnapshot(
    values: Map<String, String>.unmodifiable(Map<String, String>.from(values)),
    sourceMeasurementId: sourceMeasurementId,
    templateId: templateId,
    date: date?.toUtc(),
    note: note,
    sampleGarmentGiven: sampleGarmentGiven,
  );
}

/// Validates garment input before saving.
void validateGarmentInput({
  required String name,
  required int defaultFreshPrice,
  required int defaultAlterationPrice,
}) {
  if (name.trim().isEmpty) {
    throw const OrderValidationException('Garment name is required.');
  }
  if (defaultFreshPrice < 0 || defaultAlterationPrice < 0) {
    throw const OrderValidationException('Prices cannot be negative.');
  }
}

/// Validates order header and items before saving.
void validateOrderSave({
  required Order order,
  required List<OrderItem> items,
}) {
  if (order.number.trim().isEmpty) {
    throw const OrderValidationException('Order number is required.');
  }
  if (order.customerId.trim().isEmpty) {
    throw const OrderValidationException('Customer is required.');
  }
  if (items.isEmpty) {
    throw const OrderValidationException('Add at least one item to the order.');
  }
  if (order.discount < 0) {
    throw const OrderValidationException('Discount cannot be negative.');
  }
  for (final OrderItem item in items) {
    if (item.price < 0) {
      throw const OrderValidationException('Item price cannot be negative.');
    }
  }
}

/// Filters unbought purchases for open (non-cancelled, non-delivered) items,
/// sorted by delivery date ascending.
List<ToBuyEntry> buildToBuyList({
  required Iterable<Order> orders,
  required Iterable<OrderItem> items,
  required Iterable<Purchase> purchases,
}) {
  final Map<String, Order> orderById = <String, Order>{
    for (final Order o in orders) o.id: o,
  };
  final Map<String, OrderItem> itemById = <String, OrderItem>{
    for (final OrderItem i in items) i.id: i,
  };

  final List<ToBuyEntry> entries = <ToBuyEntry>[];
  for (final Purchase purchase in purchases) {
    if (purchase.bought) continue;
    final OrderItem? item = itemById[purchase.itemId];
    if (item == null || item.status.isClosed) continue;
    final Order? order = orderById[item.orderId];
    if (order == null) continue;
    entries.add(ToBuyEntry(purchase: purchase, item: item, order: order));
  }

  entries.sort((ToBuyEntry a, ToBuyEntry b) {
    final int byDate = a.item.deliveryDate.compareTo(b.item.deliveryDate);
    if (byDate != 0) return byDate;
    return a.purchase.name.toLowerCase().compareTo(
      b.purchase.name.toLowerCase(),
    );
  });
  return entries;
}
