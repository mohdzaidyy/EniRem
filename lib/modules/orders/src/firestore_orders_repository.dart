import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/foundation.dart';

import 'order_models.dart';
import 'order_rules.dart';

/// Callback invoked when a queued offline Firestore write later fails.
typedef OrdersWriteErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Minimal seam over Cloud Firestore operations for [FirestoreOrdersRepository].
abstract interface class OrdersFirestoreAdapter {
  Stream<List<Map<String, Object?>>> watchCollection(String name);
  Future<List<Map<String, Object?>>> getCollection(String name);
  Future<Map<String, Object?>?> getDoc(String collection, String id);
  String newDocId(String collection);
  Future<void> setDoc(String collection, String id, Map<String, Object?> data);
  Future<void> saveOrderBundle({
    required Map<String, Object?> order,
    required List<Map<String, Object?>> items,
    required List<Map<String, Object?>> purchases,
  });
}

class _RealOrdersFirestoreAdapter implements OrdersFirestoreAdapter {
  _RealOrdersFirestoreAdapter(this._firestore);

  final FirebaseFirestore _firestore;

  Map<String, Object?> _docToMap(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return <String, Object?>{
      ...data,
      'id': (data['id'] as String?) ?? doc.id,
    };
  }

  @override
  Stream<List<Map<String, Object?>>> watchCollection(String name) {
    return _firestore
        .collection(name)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getCollection(String name) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection(name)
        .get(const GetOptions(source: Source.serverAndCache));
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<Map<String, Object?>?> getDoc(String collection, String id) async {
    final DocumentReference<Map<String, dynamic>> ref = _firestore
        .collection(collection)
        .doc(id);
    try {
      final DocumentSnapshot<Map<String, dynamic>> cached = await ref.get(
        const GetOptions(source: Source.cache),
      );
      if (cached.exists) return _docToMap(cached);
    } on FirebaseException {
      // Fall through to serverAndCache.
    }
    final DocumentSnapshot<Map<String, dynamic>> doc = await ref.get(
      const GetOptions(source: Source.serverAndCache),
    );
    if (!doc.exists) return null;
    return _docToMap(doc);
  }

  @override
  String newDocId(String collection) => _firestore.collection(collection).doc().id;

  @override
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  ) {
    return _firestore.collection(collection).doc(id).set(data);
  }

  @override
  Future<void> saveOrderBundle({
    required Map<String, Object?> order,
    required List<Map<String, Object?>> items,
    required List<Map<String, Object?>> purchases,
  }) {
    final WriteBatch batch = _firestore.batch();
    batch.set(_firestore.collection('orders').doc(order['id']! as String), order);
    for (final Map<String, Object?> item in items) {
      batch.set(_firestore.collection('items').doc(item['id']! as String), item);
    }
    for (final Map<String, Object?> purchase in purchases) {
      batch.set(
        _firestore.collection('purchases').doc(purchase['id']! as String),
        purchase,
      );
    }
    return batch.commit();
  }
}

/// Cloud Firestore implementation of [OrdersRepository].
///
/// Writes are queued **without awaiting server confirmation** so offline saves
/// return immediately; late write errors are forwarded to [onWriteError].
class FirestoreOrdersRepository implements OrdersRepository {
  FirestoreOrdersRepository({
    FirebaseFirestore? firestore,
    OrdersFirestoreAdapter? adapter,
    DateTime Function()? clock,
    OrdersWriteErrorHandler? onWriteError,
  }) : _adapter =
           adapter ??
           _RealOrdersFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? (() => DateTime.now().toUtc()),
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  final OrdersFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final OrdersWriteErrorHandler _onWriteError;
  final Map<String, int> _prefixSequences = <String, int>{};

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreOrdersRepository write failed: $error');
  }

  void _queueWrite(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  @override
  Stream<List<Garment>> watchGarments({bool includeInactive = false}) {
    return _adapter.watchCollection('garments').map((
      List<Map<String, Object?>> docs,
    ) {
      final List<Garment> list = docs
          .map((Map<String, Object?> d) => Garment.fromMap(d))
          .where((Garment g) => includeInactive || g.active)
          .toList();
      list.sort(
        (Garment a, Garment b) =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return list;
    });
  }

  @override
  Future<List<Garment>> listGarments({bool includeInactive = false}) async {
    final List<Map<String, Object?>> docs =
        await _adapter.getCollection('garments');
    final List<Garment> list = docs
        .map((Map<String, Object?> d) => Garment.fromMap(d))
        .where((Garment g) => includeInactive || g.active)
        .toList();
    list.sort(
      (Garment a, Garment b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return list;
  }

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
    if (id != null) {
      final Map<String, Object?>? existing =
          await _adapter.getDoc('garments', id);
      if (existing != null) {
        final Garment updated = Garment.fromMap(existing).copyWith(
          name: name.trim(),
          defaultFreshPrice: defaultFreshPrice,
          defaultAlterationPrice: defaultAlterationPrice,
          templateIds: List<String>.unmodifiable(templateIds),
          countsAsSuit: countsAsSuit,
          active: active,
          updatedAt: now,
        );
        _queueWrite(_adapter.setDoc('garments', id, updated.toMap()));
        return updated;
      }
    }

    final String garmentId = id ?? _adapter.newDocId('garments');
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
    _queueWrite(_adapter.setDoc('garments', garmentId, created.toMap()));
    return created;
  }

  @override
  String nextOrderNumber({required String actorId}) {
    final String prefix = orderNumberPrefixFor(actorId);
    final int next = (_prefixSequences[prefix] ?? 0) + 1;
    _prefixSequences[prefix] = next;
    return formatOrderNumber(prefix, next);
  }

  List<OrderAggregate> _buildAggregates({
    required List<Order> orders,
    required List<OrderItem> items,
    required List<Purchase> purchases,
    required bool wantPending,
  }) {
    final List<OrderAggregate> result = <OrderAggregate>[];
    for (final Order order in orders) {
      final List<OrderItem> orderItems = items
          .where((OrderItem i) => i.orderId == order.id)
          .toList();
      if (isOrderPending(orderItems) != wantPending) continue;
      final Set<String> itemIds = orderItems.map((OrderItem i) => i.id).toSet();
      final List<Purchase> orderPurchases = purchases
          .where((Purchase p) => itemIds.contains(p.itemId))
          .toList();
      result.add(
        OrderAggregate(
          order: order,
          items: orderItems,
          purchases: orderPurchases,
        ),
      );
    }
    result.sort(
      (OrderAggregate a, OrderAggregate b) =>
          b.order.orderDate.compareTo(a.order.orderDate),
    );
    return result;
  }

  Stream<void> _watchAnyOrderChange() {
    late StreamController<void> controller;
    StreamSubscription<List<Map<String, Object?>>>? subOrders;
    StreamSubscription<List<Map<String, Object?>>>? subItems;
    StreamSubscription<List<Map<String, Object?>>>? subPurchases;

    void emit(List<Map<String, Object?>> _) {
      if (!controller.isClosed) controller.add(null);
    }

    controller = StreamController<void>(
      onListen: () {
        subOrders = _adapter.watchCollection('orders').listen(emit);
        subItems = _adapter.watchCollection('items').listen(emit);
        subPurchases = _adapter.watchCollection('purchases').listen(emit);
      },
      onCancel: () async {
        await subOrders?.cancel();
        await subItems?.cancel();
        await subPurchases?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Stream<List<OrderAggregate>> watchPendingOrders() async* {
    yield await pending();
    await for (final void _ in _watchAnyOrderChange()) {
      yield await pending();
    }
  }

  @override
  Stream<List<OrderAggregate>> watchHistoryOrders() async* {
    yield await history();
    await for (final void _ in _watchAnyOrderChange()) {
      yield await history();
    }
  }

  @override
  Stream<OrderAggregate?> watchOrder(String orderId) async* {
    yield await getOrder(orderId);
    await for (final void _ in _watchAnyOrderChange()) {
      yield await getOrder(orderId);
    }
  }

  @override
  Future<List<OrderAggregate>> pending() async {
    final List<Order> orders = (await _adapter.getCollection('orders'))
        .map((Map<String, Object?> d) => Order.fromMap(d))
        .toList();
    final List<OrderItem> items = (await _adapter.getCollection('items'))
        .map((Map<String, Object?> d) => OrderItem.fromMap(d))
        .toList();
    final List<Purchase> purchases = (await _adapter.getCollection('purchases'))
        .map((Map<String, Object?> d) => Purchase.fromMap(d))
        .toList();
    return _buildAggregates(
      orders: orders,
      items: items,
      purchases: purchases,
      wantPending: true,
    );
  }

  @override
  Future<List<OrderAggregate>> history() async {
    final List<Order> orders = (await _adapter.getCollection('orders'))
        .map((Map<String, Object?> d) => Order.fromMap(d))
        .toList();
    final List<OrderItem> items = (await _adapter.getCollection('items'))
        .map((Map<String, Object?> d) => OrderItem.fromMap(d))
        .toList();
    final List<Purchase> purchases = (await _adapter.getCollection('purchases'))
        .map((Map<String, Object?> d) => Purchase.fromMap(d))
        .toList();
    return _buildAggregates(
      orders: orders,
      items: items,
      purchases: purchases,
      wantPending: false,
    );
  }

  @override
  Future<OrderAggregate?> getOrder(String orderId) async {
    final Map<String, Object?>? doc = await _adapter.getDoc('orders', orderId);
    if (doc == null) return null;
    final Order order = Order.fromMap(doc);
    final List<OrderItem> items = (await _adapter.getCollection('items'))
        .map((Map<String, Object?> d) => OrderItem.fromMap(d))
        .where((OrderItem i) => i.orderId == order.id)
        .toList();
    final Set<String> itemIds = items.map((OrderItem i) => i.id).toSet();
    final List<Purchase> purchases = (await _adapter.getCollection('purchases'))
        .map((Map<String, Object?> d) => Purchase.fromMap(d))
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
    final List<OrderItem> savedItems = items
        .map((OrderItem i) => i.copyWith(updatedAt: now))
        .toList();
    final List<Purchase> savedPurchases = purchases
        .map((Purchase p) => p.copyWith(updatedAt: now))
        .toList();

    _queueWrite(
      _adapter.saveOrderBundle(
        order: savedOrder.toMap(),
        items: savedItems.map((OrderItem i) => i.toMap()).toList(),
        purchases: savedPurchases.map((Purchase p) => p.toMap()).toList(),
      ),
    );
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
    final Map<String, Object?>? doc = await _adapter.getDoc('items', itemId);
    if (doc == null) {
      throw OrderValidationException('Item $itemId not found.');
    }
    final OrderItem updated = OrderItem.fromMap(doc).copyWith(
      status: status,
      updatedAt: _clock().toUtc(),
    );
    _queueWrite(_adapter.setDoc('items', itemId, updated.toMap()));
    return updated;
  }

  @override
  Future<Purchase> setPurchaseBought({
    required String purchaseId,
    required bool bought,
    required String actorId,
  }) async {
    final Map<String, Object?>? doc =
        await _adapter.getDoc('purchases', purchaseId);
    if (doc == null) {
      throw OrderValidationException('Purchase $purchaseId not found.');
    }
    final Purchase updated = Purchase.fromMap(doc).copyWith(
      bought: bought,
      updatedAt: _clock().toUtc(),
    );
    _queueWrite(_adapter.setDoc('purchases', purchaseId, updated.toMap()));
    return updated;
  }

  @override
  Stream<List<ToBuyEntry>> watchToBuy() async* {
    yield await toBuy();
    await for (final void _ in _watchAnyOrderChange()) {
      yield await toBuy();
    }
  }

  @override
  Future<List<ToBuyEntry>> toBuy() async {
    final List<Order> orders = (await _adapter.getCollection('orders'))
        .map((Map<String, Object?> d) => Order.fromMap(d))
        .toList();
    final List<OrderItem> items = (await _adapter.getCollection('items'))
        .map((Map<String, Object?> d) => OrderItem.fromMap(d))
        .toList();
    final List<Purchase> purchases = (await _adapter.getCollection('purchases'))
        .map((Map<String, Object?> d) => Purchase.fromMap(d))
        .toList();
    return buildToBuyList(orders: orders, items: items, purchases: purchases);
  }
}
