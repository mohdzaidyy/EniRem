import 'dart:async';

import 'order_models.dart';
import 'order_rules.dart';

/// Deterministic in-memory [OrdersRepository] for unit/widget tests and previews.
class InMemoryOrdersRepository implements OrdersRepository {
  InMemoryOrdersRepository({DateTime Function()? clock})
    : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;
  final Map<String, Garment> _garments = <String, Garment>{};
  final Map<String, Order> _orders = <String, Order>{};
  final Map<String, OrderItem> _items = <String, OrderItem>{};
  final Map<String, Purchase> _purchases = <String, Purchase>{};
  final Map<String, int> _prefixSequences = <String, int>{};

  final StreamController<void> _garmentChanges =
      StreamController<void>.broadcast();
  final StreamController<void> _orderChanges =
      StreamController<void>.broadcast();
  int _idSeq = 0;

  String _nextId(String prefix) => '$prefix-${++_idSeq}';

  List<Garment> _sortedGarments(bool includeInactive) {
    final List<Garment> list = _garments.values
        .where((Garment g) => includeInactive || g.active)
        .toList();
    list.sort(
      (Garment a, Garment b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return list;
  }

  @override
  Stream<List<Garment>> watchGarments({bool includeInactive = false}) async* {
    yield _sortedGarments(includeInactive);
    await for (final void _ in _garmentChanges.stream) {
      yield _sortedGarments(includeInactive);
    }
  }

  @override
  Future<List<Garment>> listGarments({bool includeInactive = false}) async =>
      _sortedGarments(includeInactive);

  @override
  Future<Garment> saveGarment({
    String? id,
    required String name,
    required int defaultFreshPrice,
    required int defaultAlterationPrice,
    List<String> templateIds = const <String>[],
    bool countsAsSuit = false,
    bool active = true,
    required String actorId,
  }) async {
    validateGarmentInput(
      name: name,
      defaultFreshPrice: defaultFreshPrice,
      defaultAlterationPrice: defaultAlterationPrice,
    );
    final DateTime now = _clock().toUtc();
    if (id != null && _garments.containsKey(id)) {
      final Garment updated = _garments[id]!.copyWith(
        name: name.trim(),
        defaultFreshPrice: defaultFreshPrice,
        defaultAlterationPrice: defaultAlterationPrice,
        templateIds: List<String>.unmodifiable(templateIds),
        countsAsSuit: countsAsSuit,
        active: active,
        updatedAt: now,
      );
      _garments[id] = updated;
      _garmentChanges.add(null);
      return updated;
    }

    final String garmentId = id ?? _nextId('garm');
    final Garment created = Garment(
      id: garmentId,
      name: name.trim(),
      defaultFreshPrice: defaultFreshPrice,
      defaultAlterationPrice: defaultAlterationPrice,
      templateIds: List<String>.unmodifiable(templateIds),
      countsAsSuit: countsAsSuit,
      active: active,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _garments[garmentId] = created;
    _garmentChanges.add(null);
    return created;
  }

  @override
  String nextOrderNumber({required String actorId}) {
    final String prefix = orderNumberPrefixFor(actorId);
    final int next = (_prefixSequences[prefix] ?? 0) + 1;
    _prefixSequences[prefix] = next;
    return formatOrderNumber(prefix, next);
  }

  List<OrderAggregate> _aggregates({required bool wantPending}) {
    final List<OrderAggregate> result = <OrderAggregate>[];
    for (final Order order in _orders.values) {
      final List<OrderItem> items = _items.values
          .where((OrderItem i) => i.orderId == order.id)
          .toList();
      final bool isPending = isOrderPending(items);
      if (isPending != wantPending) continue;
      final Set<String> itemIds = items.map((OrderItem i) => i.id).toSet();
      final List<Purchase> purchases = _purchases.values
          .where((Purchase p) => itemIds.contains(p.itemId))
          .toList();
      result.add(
        OrderAggregate(order: order, items: items, purchases: purchases),
      );
    }
    result.sort(
      (OrderAggregate a, OrderAggregate b) =>
          b.order.orderDate.compareTo(a.order.orderDate),
    );
    return result;
  }

  @override
  Stream<List<OrderAggregate>> watchPendingOrders() async* {
    yield _aggregates(wantPending: true);
    await for (final void _ in _orderChanges.stream) {
      yield _aggregates(wantPending: true);
    }
  }

  @override
  Stream<List<OrderAggregate>> watchHistoryOrders() async* {
    yield _aggregates(wantPending: false);
    await for (final void _ in _orderChanges.stream) {
      yield _aggregates(wantPending: false);
    }
  }

  @override
  Stream<OrderAggregate?> watchOrder(String orderId) async* {
    yield await getOrder(orderId);
    await for (final void _ in _orderChanges.stream) {
      yield await getOrder(orderId);
    }
  }

  @override
  Future<List<OrderAggregate>> pending() async => _aggregates(wantPending: true);

  @override
  Future<List<OrderAggregate>> history() async =>
      _aggregates(wantPending: false);

  @override
  Future<OrderAggregate?> getOrder(String orderId) async {
    final Order? order = _orders[orderId];
    if (order == null) return null;
    final List<OrderItem> items = _items.values
        .where((OrderItem i) => i.orderId == order.id)
        .toList();
    final Set<String> itemIds = items.map((OrderItem i) => i.id).toSet();
    final List<Purchase> purchases = _purchases.values
        .where((Purchase p) => itemIds.contains(p.itemId))
        .toList();
    return OrderAggregate(order: order, items: items, purchases: purchases);
  }

  @override
  Future<OrderAggregate> saveOrder({
    required Order order,
    required List<OrderItem> items,
    required List<Purchase> purchases,
    required String actorId,
  }) async {
    validateOrderSave(order: order, items: items);
    final DateTime now = _clock().toUtc();
    final Order savedOrder = order.copyWith(updatedAt: now);
    _orders[savedOrder.id] = savedOrder;

    // Deep-copy measurement snapshots so external mutations can't alter stored items.
    final List<OrderItem> savedItems = items.map((OrderItem item) {
      final OrderItem copy = item.copyWith(
        measurementSnapshot: item.measurementSnapshot == null
            ? null
            : buildMeasurementSnapshot(
                values: item.measurementSnapshot!.values,
                sourceMeasurementId:
                    item.measurementSnapshot!.sourceMeasurementId,
                templateId: item.measurementSnapshot!.templateId,
                date: item.measurementSnapshot!.date,
                note: item.measurementSnapshot!.note,
                sampleGarmentGiven:
                    item.measurementSnapshot!.sampleGarmentGiven,
              ),
        updatedAt: now,
      );
      _items[copy.id] = copy;
      return copy;
    }).toList();

    final List<Purchase> savedPurchases = purchases.map((Purchase p) {
      final Purchase copy = p.copyWith(updatedAt: now);
      _purchases[copy.id] = copy;
      return copy;
    }).toList();

    _orderChanges.add(null);
    return OrderAggregate(
      order: savedOrder,
      items: savedItems,
      purchases: savedPurchases,
    );
  }

  @override
  Future<OrderItem> setStatus({
    required String itemId,
    required OrderItemStatus status,
    required String actorId,
  }) async {
    final OrderItem? existing = _items[itemId];
    if (existing == null) {
      throw OrderValidationException('Item $itemId not found.');
    }
    final OrderItem updated = existing.copyWith(
      status: status,
      updatedAt: _clock().toUtc(),
    );
    _items[itemId] = updated;
    _orderChanges.add(null);
    return updated;
  }

  @override
  Future<Purchase> setPurchaseBought({
    required String purchaseId,
    required bool bought,
    required String actorId,
  }) async {
    final Purchase? existing = _purchases[purchaseId];
    if (existing == null) {
      throw OrderValidationException('Purchase $purchaseId not found.');
    }
    final Purchase updated = existing.copyWith(
      bought: bought,
      updatedAt: _clock().toUtc(),
    );
    _purchases[purchaseId] = updated;
    _orderChanges.add(null);
    return updated;
  }

  @override
  Stream<List<ToBuyEntry>> watchToBuy() async* {
    yield await toBuy();
    await for (final void _ in _orderChanges.stream) {
      yield await toBuy();
    }
  }

  @override
  Future<List<ToBuyEntry>> toBuy() async => buildToBuyList(
    orders: _orders.values,
    items: _items.values,
    purchases: _purchases.values,
  );

  Future<void> dispose() async {
    await _garmentChanges.close();
    await _orderChanges.close();
  }
}
