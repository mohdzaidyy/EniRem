import 'dart:async';

import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSchedulingAdapter implements SchedulingFirestoreAdapter {
  final Map<String, Map<String, Map<String, Object?>>> store =
      <String, Map<String, Map<String, Object?>>>{};
  final List<Completer<void>> pendingWrites = <Completer<void>>[];

  Map<String, Map<String, Object?>> _col(String name) =>
      store.putIfAbsent(name, () => <String, Map<String, Object?>>{});

  Future<void> _track() {
    final Completer<void> c = Completer<void>();
    pendingWrites.add(c);
    return c.future;
  }

  @override
  Future<void> deleteDoc(String collection, String id) {
    _col(collection).remove(id);
    return _track();
  }

  @override
  Future<Map<String, Object?>?> getDoc(String collection, String id) async =>
      _col(collection)[id];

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
  Stream<List<Map<String, Object?>>> watchCollection(String collection) =>
      Stream<List<Map<String, Object?>>>.value(_col(collection).values.toList());

  @override
  Stream<Map<String, Object?>?> watchDoc(String collection, String id) =>
      Stream<Map<String, Object?>?>.value(_col(collection)[id]);
}

void main() {
  final DateTime today = DateTime(2027, 1, 10, 9, 0);
  final DateTime targetDate = DateTime(2027, 1, 15);
  late InMemoryOrdersRepository ordersRepo;
  late InMemorySchedulingRepository schedulingRepo;

  OrderItem makeItem({
    required String id,
    required String orderId,
    required DateTime due,
    bool countsAsSuit = true,
    WorkType workType = WorkType.fresh,
    OrderItemStatus status = OrderItemStatus.booked,
  }) => OrderItem(
    id: id,
    orderId: orderId,
    garmentId: countsAsSuit ? 'g-suit' : 'g-blouse',
    garmentName: countsAsSuit ? 'Salwar Suit' : 'Blouse',
    profileId: 'p1',
    workType: workType,
    price: 1500,
    deliveryDate: due,
    status: status,
    countsAsSuit: countsAsSuit,
    createdAt: today.toUtc(),
    createdBy: 'reema',
    updatedAt: today.toUtc(),
  );

  setUp(() {
    ordersRepo = InMemoryOrdersRepository(clock: () => today.toUtc());
    schedulingRepo = InMemorySchedulingRepository(
      ordersRepository: ordersRepo,
      clock: () => today.toUtc(),
    );
  });

  tearDown(() async {
    await schedulingRepo.dispose();
    await ordersRepo.dispose();
  });

  test('4 suits on a date: fifth suit warns but can still be saved', () async {
    for (int i = 1; i <= 4; i++) {
      await ordersRepo.saveOrder(
        order: Order(
          id: 'ord-$i',
          number: 'RM-000$i',
          customerId: 'c1',
          orderDate: today.toUtc(),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          makeItem(
            id: 'item-$i',
            orderId: 'ord-$i',
            due: targetDate,
            // One is already Delivered — Delivered items still count!
            status: i == 1 ? OrderItemStatus.delivered : OrderItemStatus.booked,
          ),
        ],
        purchases: const <Purchase>[],
        actorId: 'reema',
      );
    }

    final DateCheckResult result = await schedulingRepo.checkDeliveryDate(
      date: targetDate,
      additionalSuits: 1,
      today: today,
    );

    expect(result.load.suitCount, 4);
    expect(result.suitCountAfterAdd, 5);
    expect(result.exceedsSuitLimit, isTrue);
    expect(result.canSave, isTrue);
    expect(
      result.warnings.any((String w) => w.contains('suit 5 of 4')),
      isTrue,
    );
  });

  test('excludes cancelled items and excludes blouses/alterations from suit count', () async {
    await ordersRepo.saveOrder(
      order: Order(
        id: 'ord-mix',
        number: 'RM-0010',
        customerId: 'c1',
        orderDate: today.toUtc(),
        createdAt: today.toUtc(),
        createdBy: 'reema',
        updatedAt: today.toUtc(),
      ),
      items: <OrderItem>[
        // Counts as 1 suit
        makeItem(id: 'i1', orderId: 'ord-mix', due: targetDate),
        // Cancelled suit -> excluded completely
        makeItem(
          id: 'i2',
          orderId: 'ord-mix',
          due: targetDate,
          status: OrderItemStatus.cancelled,
        ),
        // Blouse -> listed in itemCount, not counted as suit
        makeItem(
          id: 'i3',
          orderId: 'ord-mix',
          due: targetDate,
          countsAsSuit: false,
        ),
        // Suit alteration -> listed in itemCount, not counted toward full-suit limit
        makeItem(
          id: 'i4',
          orderId: 'ord-mix',
          due: targetDate,
          countsAsSuit: true,
          workType: WorkType.alteration,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: 'reema',
    );

    final DayLoad load = await schedulingRepo.loadFor(targetDate);
    expect(load.orderCount, 1);
    expect(load.itemCount, 3);
    expect(load.suitCount, 1);
  });

  test('rejects past date for new items and warns with note for Holiday/Reserved', () async {
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    final DateCheckResult pastCheck = await schedulingRepo.checkDeliveryDate(
      date: yesterday,
      isNewItem: true,
      today: today,
    );
    expect(pastCheck.isPastDate, isTrue);
    expect(pastCheck.canSave, isFalse);

    await schedulingRepo.markDay(
      date: targetDate,
      type: CalendarDayType.holiday,
      note: 'Eid holiday — shop closed',
      actorId: 'reema',
    );

    final DateCheckResult holidayCheck = await schedulingRepo.checkDeliveryDate(
      date: targetDate,
      today: today,
    );
    expect(holidayCheck.canSave, isTrue);
    expect(holidayCheck.load.calendarDay?.type, CalendarDayType.holiday);
    expect(
      holidayCheck.warnings.any(
        (String w) => w.contains('Eid holiday — shop closed'),
      ),
      isTrue,
    );
  });

  test('FirestoreSchedulingRepository queues writes without blocking offline', () async {
    final _FakeSchedulingAdapter adapter = _FakeSchedulingAdapter();
    final FirestoreSchedulingRepository repo = FirestoreSchedulingRepository(
      ordersRepository: ordersRepo,
      adapter: adapter,
      clock: () => today.toUtc(),
    );

    await repo
        .saveSettings(
          dailySuitLimit: 5,
          reminderTime: '08:30',
          actorId: 'reema',
        )
        .timeout(const Duration(milliseconds: 200));

    await repo
        .markDay(
          date: targetDate,
          type: CalendarDayType.reserved,
          note: 'Bridal order day',
          actorId: 'reema',
        )
        .timeout(const Duration(milliseconds: 200));

    expect(adapter.pendingWrites, hasLength(2));
    expect(
      adapter.pendingWrites.every((Completer<void> c) => !c.isCompleted),
      isTrue,
    );
  });
}
