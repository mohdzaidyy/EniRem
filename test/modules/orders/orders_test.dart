import 'dart:async';

import 'package:enirem/modules/orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeOrdersAdapter implements OrdersFirestoreAdapter {
  final Map<String, Map<String, Map<String, Object?>>> collections =
      <String, Map<String, Map<String, Object?>>>{};
  final List<Completer<void>> pendingWrites = <Completer<void>>[];
  int _seq = 0;

  Future<void> _track() {
    final Completer<void> completer = Completer<void>();
    pendingWrites.add(completer);
    return completer.future;
  }

  Map<String, Map<String, Object?>> _col(String name) =>
      collections.putIfAbsent(name, () => <String, Map<String, Object?>>{});

  @override
  Future<List<Map<String, Object?>>> getCollection(String name) async =>
      _col(name).values.toList();

  @override
  Future<Map<String, Object?>?> getDoc(String collection, String id) async =>
      _col(collection)[id];

  @override
  String newDocId(String collection) => '$collection-${++_seq}';

  @override
  Future<void> saveOrderBundle({
    required Map<String, Object?> order,
    required List<Map<String, Object?>> items,
    required List<Map<String, Object?>> purchases,
  }) {
    _col('orders')[order['id']! as String] = order;
    for (final Map<String, Object?> i in items) {
      _col('items')[i['id']! as String] = i;
    }
    for (final Map<String, Object?> p in purchases) {
      _col('purchases')[p['id']! as String] = p;
    }
    return _track();
  }

  @override
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  ) {
    _col(collection)[id] = data;
    return _track();
  }

  @override
  Stream<List<Map<String, Object?>>> watchCollection(String name) =>
      Stream<List<Map<String, Object?>>>.value(_col(name).values.toList());
}

void main() {
  final DateTime now = DateTime.utc(2027, 1, 1, 9, 0);

  group('Offline order numbering', () {
    test('two offline phones produce non-colliding prefixed order numbers', () {
      final InMemoryOrdersRepository phoneReema = InMemoryOrdersRepository();
      final InMemoryOrdersRepository phoneUzair = InMemoryOrdersRepository();
      addTearDown(phoneReema.dispose);
      addTearDown(phoneUzair.dispose);

      final String r1 = phoneReema.nextOrderNumber(
        actorId: 'enirem.reema@gmail.com',
      );
      final String r2 = phoneReema.nextOrderNumber(
        actorId: 'enirem.reema@gmail.com',
      );
      final String u1 = phoneUzair.nextOrderNumber(
        actorId: 'enirem.uzair@gmail.com',
      );

      expect(r1, 'RM-0001');
      expect(r2, 'RM-0002');
      expect(u1, 'UZ-0001');
      expect(<String>{r1, r2, u1}, hasLength(3));
    });
  });

  group('Measurement snapshot & price-list isolation', () {
    test('snapshot stays unchanged after source measurement map mutates', () async {
      final InMemoryOrdersRepository repo = InMemoryOrdersRepository(
        clock: () => now,
      );
      addTearDown(repo.dispose);

      final Garment suit = await repo.saveGarment(
        name: 'Anarkali Suit',
        defaultFreshPrice: 1500,
        defaultAlterationPrice: 400,
        countsAsSuit: true,
        actorId: 'reema',
      );

      final Map<String, String> sourceValues = <String, String>{
        'Length': '42',
        'Chest': '36 1/2',
      };
      final MeasurementSnapshot snapshot = buildMeasurementSnapshot(
        values: sourceValues,
        sourceMeasurementId: 'meas-v1',
        templateId: 'tpl_kameez',
        date: now,
      );

      final Order order = Order(
        id: 'ord-1',
        number: repo.nextOrderNumber(actorId: 'enirem.reema@gmail.com'),
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );
      final OrderItem item = OrderItem(
        id: 'item-1',
        orderId: order.id,
        garmentId: suit.id,
        garmentName: suit.name,
        profileId: 'prof-1',
        workType: WorkType.fresh,
        price: suit.defaultPriceFor(WorkType.fresh),
        deliveryDate: now.add(const Duration(days: 5)),
        status: OrderItemStatus.booked,
        countsAsSuit: suit.countsAsSuit,
        measurementSnapshot: snapshot,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );

      await repo.saveOrder(
        order: order,
        items: <OrderItem>[item],
        purchases: const <Purchase>[],
        actorId: 'reema',
      );

      // Mutate source measurement & raise price list — existing order must NOT change.
      sourceValues['Chest'] = '40';
      await repo.saveGarment(
        id: suit.id,
        name: 'Anarkali Suit',
        defaultFreshPrice: 2000,
        defaultAlterationPrice: 500,
        countsAsSuit: true,
        actorId: 'reema',
      );

      final OrderAggregate? loaded = await repo.getOrder('ord-1');
      expect(loaded, isNotNull);
      expect(loaded!.items.single.price, 1500);
      expect(loaded.items.single.measurementSnapshot!.values['Chest'], '36 1/2');
    });
  });

  group('Order status & Pending/History lifecycle', () {
    test('order stays Pending until every item is Delivered or Cancelled', () async {
      final InMemoryOrdersRepository repo = InMemoryOrdersRepository(
        clock: () => now,
      );
      addTearDown(repo.dispose);

      final Order order = Order(
        id: 'ord-2',
        number: 'RM-0001',
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );
      final OrderItem item1 = OrderItem(
        id: 'i1',
        orderId: order.id,
        garmentId: 'g1',
        garmentName: 'Suit',
        profileId: 'p1',
        workType: WorkType.fresh,
        price: 1500,
        deliveryDate: now.add(const Duration(days: 2)),
        status: OrderItemStatus.booked,
        countsAsSuit: true,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );
      final OrderItem item2 = OrderItem(
        id: 'i2',
        orderId: order.id,
        garmentId: 'g2',
        garmentName: 'Blouse',
        profileId: 'p1',
        workType: WorkType.fresh,
        price: 800,
        deliveryDate: now.add(const Duration(days: 5)),
        status: OrderItemStatus.booked,
        countsAsSuit: false,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );

      await repo.saveOrder(
        order: order,
        items: <OrderItem>[item1, item2],
        purchases: const <Purchase>[],
        actorId: 'reema',
      );

      expect(await repo.pending(), hasLength(1));
      expect(await repo.history(), isEmpty);

      // Deliver item 1; item 2 is still open so order stays Pending.
      await repo.setStatus(
        itemId: 'i1',
        status: OrderItemStatus.delivered,
        actorId: 'reema',
      );
      expect(await repo.pending(), hasLength(1));
      expect(await repo.history(), isEmpty);

      // Cancel item 2; now every item is closed -> moves to History.
      await repo.setStatus(
        itemId: 'i2',
        status: OrderItemStatus.cancelled,
        actorId: 'reema',
      );
      expect(await repo.pending(), isEmpty);
      expect(await repo.history(), hasLength(1));

      // Moving status backward to fix a mistake re-opens the order.
      await repo.setStatus(
        itemId: 'i2',
        status: OrderItemStatus.stitching,
        actorId: 'uzair',
      );
      expect(await repo.pending(), hasLength(1));
      expect(await repo.history(), isEmpty);
    });
  });

  group('To buy list', () {
    test('returns unbought purchases on open items sorted by delivery date', () async {
      final InMemoryOrdersRepository repo = InMemoryOrdersRepository(
        clock: () => now,
      );
      addTearDown(repo.dispose);

      final Order order = Order(
        id: 'ord-3',
        number: 'UZ-0001',
        customerId: 'c1',
        orderDate: now,
        createdAt: now,
        createdBy: 'uzair',
        updatedAt: now,
      );
      final OrderItem lateItem = OrderItem(
        id: 'late',
        orderId: order.id,
        garmentId: 'g1',
        garmentName: 'Suit',
        profileId: 'p1',
        workType: WorkType.fresh,
        price: 1500,
        deliveryDate: now.add(const Duration(days: 6)),
        status: OrderItemStatus.cutting,
        createdAt: now,
        createdBy: 'uzair',
        updatedAt: now,
      );
      final OrderItem soonItem = OrderItem(
        id: 'soon',
        orderId: order.id,
        garmentId: 'g2',
        garmentName: 'Blouse',
        profileId: 'p1',
        workType: WorkType.fresh,
        price: 800,
        deliveryDate: now.add(const Duration(days: 1)),
        status: OrderItemStatus.booked,
        createdAt: now,
        createdBy: 'uzair',
        updatedAt: now,
      );

      final Purchase pLate = Purchase(
        id: 'pur-1',
        itemId: 'late',
        name: 'Gold buttons',
        amountCharged: 100,
        bought: false,
        createdAt: now,
        createdBy: 'uzair',
        updatedAt: now,
      );
      final Purchase pSoon = Purchase(
        id: 'pur-2',
        itemId: 'soon',
        name: 'Lace',
        quantity: '2m',
        amountCharged: 200,
        bought: false,
        createdAt: now,
        createdBy: 'uzair',
        updatedAt: now,
      );

      await repo.saveOrder(
        order: order,
        items: <OrderItem>[lateItem, soonItem],
        purchases: <Purchase>[pLate, pSoon],
        actorId: 'uzair',
      );

      final List<ToBuyEntry> list = await repo.toBuy();
      expect(list.map((ToBuyEntry e) => e.purchase.name), <String>[
        'Lace',
        'Gold buttons',
      ]);

      await repo.setPurchaseBought(
        purchaseId: 'pur-2',
        bought: true,
        actorId: 'uzair',
      );
      final List<ToBuyEntry> afterBuy = await repo.toBuy();
      expect(afterBuy.map((ToBuyEntry e) => e.purchase.name), <String>[
        'Gold buttons',
      ]);
    });
  });

  group('FirestoreOrdersRepository offline safety', () {
    test('writes queue immediately without awaiting server confirmation', () async {
      final _FakeOrdersAdapter adapter = _FakeOrdersAdapter();
      final List<Object> errors = <Object>[];
      final FirestoreOrdersRepository repo = FirestoreOrdersRepository(
        adapter: adapter,
        clock: () => now,
        onWriteError: (Object error, StackTrace _) => errors.add(error),
      );

      final Garment garment = await repo
          .saveGarment(
            name: 'Suit',
            defaultFreshPrice: 1500,
            defaultAlterationPrice: 300,
            countsAsSuit: true,
            actorId: 'reema',
          )
          .timeout(const Duration(milliseconds: 200));

      final Order order = Order(
        id: 'ord-f1',
        number: repo.nextOrderNumber(actorId: 'enirem.reema@gmail.com'),
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );
      final OrderItem item = OrderItem(
        id: 'item-f1',
        orderId: order.id,
        garmentId: garment.id,
        garmentName: garment.name,
        profileId: 'prof-1',
        workType: WorkType.fresh,
        price: 1500,
        deliveryDate: now.add(const Duration(days: 3)),
        status: OrderItemStatus.booked,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      );
      await repo
          .saveOrder(
            order: order,
            items: <OrderItem>[item],
            purchases: const <Purchase>[],
            actorId: 'reema',
          )
          .timeout(const Duration(milliseconds: 200));

      await repo
          .setStatus(
            itemId: 'item-f1',
            status: OrderItemStatus.cutting,
            actorId: 'reema',
          )
          .timeout(const Duration(milliseconds: 200));

      expect(adapter.pendingWrites, hasLength(3));
      expect(
        adapter.pendingWrites.every((Completer<void> c) => !c.isCompleted),
        isTrue,
      );

      adapter.pendingWrites.last.completeError(StateError('permission-denied'));
      await Future<void>.delayed(Duration.zero);
      expect(errors, hasLength(1));
      expect(errors.single.toString(), contains('permission-denied'));
    });
  });

  group('Home buckets & totals', () {
    test('sorts Pending nearest date first, puts yesterday in Overdue, and computes orderTotal', () {
      final DateTime today = DateTime(2027, 1, 10);
      OrderItem makeItem({
        required String id,
        required String orderId,
        required DateTime due,
        OrderItemStatus status = OrderItemStatus.booked,
        int price = 1000,
      }) => OrderItem(
        id: id,
        orderId: orderId,
        garmentId: 'g1',
        garmentName: 'Suit',
        profileId: 'p1',
        workType: WorkType.fresh,
        price: price,
        deliveryDate: due,
        status: status,
        createdAt: today.toUtc(),
        createdBy: 'reema',
        updatedAt: today.toUtc(),
      );

      final OrderAggregate aggLater = OrderAggregate(
        order: Order(
          id: 'o-late',
          number: 'RM-0001',
          customerId: 'c1',
          orderDate: today.toUtc(),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          makeItem(
            id: 'i-late',
            orderId: 'o-late',
            due: today.add(const Duration(days: 4)),
          ),
        ],
        purchases: const <Purchase>[],
      );

      final OrderAggregate aggToday = OrderAggregate(
        order: Order(
          id: 'o-today',
          number: 'RM-0002',
          customerId: 'c2',
          orderDate: today.toUtc(),
          discount: 100,
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          makeItem(id: 'i-today', orderId: 'o-today', due: today, price: 1500),
          makeItem(
            id: 'i-cancel',
            orderId: 'o-today',
            due: today,
            price: 800,
            status: OrderItemStatus.cancelled,
          ),
        ],
        purchases: <Purchase>[
          Purchase(
            id: 'p1',
            itemId: 'i-today',
            name: 'Lace',
            amountCharged: 200,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
      );

      final OrderAggregate aggOverdue = OrderAggregate(
        order: Order(
          id: 'o-over',
          number: 'RM-0003',
          customerId: 'c3',
          orderDate: today.toUtc(),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          makeItem(
            id: 'i-over',
            orderId: 'o-over',
            due: today.subtract(const Duration(days: 1)),
          ),
        ],
        purchases: const <Purchase>[],
      );

      final buckets = homeOrderBuckets(
        <OrderAggregate>[aggLater, aggToday, aggOverdue],
        today,
      );

      expect(buckets.today.map((OrderAggregate a) => a.order.id), <String>[
        'o-today',
      ]);
      expect(buckets.overdue.map((OrderAggregate a) => a.order.id), <String>[
        'o-over',
      ]);
      expect(buckets.pending.map((OrderAggregate a) => a.order.id), <String>[
        'o-over',
        'o-today',
        'o-late',
      ]);
      // 1500 + 200 - 100 = 1600 (cancelled 800 excluded)
      expect(orderTotal(aggToday), 1600);
    });
  });
}
