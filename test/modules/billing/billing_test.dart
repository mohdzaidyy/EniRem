import 'dart:async';

import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime.utc(2027, 1, 10, 9);
  const String actor = 'enirem.reema@gmail.com';

  OrderItem makeItem({
    required String id,
    required String orderId,
    required int price,
    OrderItemStatus status = OrderItemStatus.booked,
  }) =>
      OrderItem(
        id: id,
        orderId: orderId,
        garmentId: 'gar-1',
        garmentName: 'Suit',
        profileId: 'prof-1',
        workType: WorkType.fresh,
        price: price,
        deliveryDate: now.add(const Duration(days: 3)),
        status: status,
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
      );

  test(
    '1500+800+200-100-1000 gives total 2400, balance 1400; without 800 item gives 1600 and 600',
    () async {
      final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
        clock: () => now,
      );
      final InMemoryBillingRepository billing = InMemoryBillingRepository(
        ordersRepository: orders,
        clock: () => now,
      );
      addTearDown(orders.dispose);
      addTearDown(billing.dispose);

      await orders.saveOrder(
        order: Order(
          id: 'ord-1',
          number: 'RM-0001',
          customerId: 'cust-1',
          orderDate: now,
          discount: 100,
          createdAt: now,
          createdBy: actor,
          updatedAt: now,
        ),
        items: <OrderItem>[
          makeItem(id: 'item-1', orderId: 'ord-1', price: 1500),
          makeItem(id: 'item-2', orderId: 'ord-1', price: 800),
        ],
        purchases: <Purchase>[
          Purchase(
            id: 'pur-1',
            itemId: 'item-1',
            name: 'Lace',
            quantity: '2m',
            amountCharged: 200,
            bought: true,
            createdAt: now,
            createdBy: actor,
            updatedAt: now,
          ),
        ],
        actorId: actor,
      );

      await billing.recordPayment(
        orderId: 'ord-1',
        amount: 1000,
        mode: PaymentMode.upi,
        actorId: actor,
      );

      final OrderBillSummary fullBill = await billing.getOrderBill('ord-1');
      expect(fullBill.total, 2400);
      expect(fullBill.paidTotal, 1000);
      expect(fullBill.balance, 1400);
      expect(shouldWarnBalanceOnDelivery(fullBill), isTrue);

      // Cancel the 800 item -> excluded from total & balance.
      await orders.setStatus(
        itemId: 'item-2',
        status: OrderItemStatus.cancelled,
        actorId: actor,
      );

      final OrderBillSummary without800 = await billing.getOrderBill('ord-1');
      expect(without800.total, 1600);
      expect(without800.paidTotal, 1000);
      expect(without800.balance, 600);
    },
  );

  test('refunds, overpayment refund due, and voiding payments', () async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => now,
    );
    addTearDown(orders.dispose);
    addTearDown(billing.dispose);

    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: 'cust-1',
        orderDate: now,
        extraCharges: const <ExtraCharge>[
          ExtraCharge(label: 'Cancellation fee', amount: 200),
        ],
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
      ),
      items: <OrderItem>[makeItem(id: 'item-1', orderId: 'ord-1', price: 1000)],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    final Payment p1 = await billing.recordPayment(
      orderId: 'ord-1',
      amount: 1500,
      mode: PaymentMode.cash,
      actorId: actor,
    );
    final Payment p2 = await billing.recordPayment(
      orderId: 'ord-1',
      amount: 500,
      mode: PaymentMode.upi,
      actorId: actor,
    );

    // Total = 1000 + 200 = 1200, paid = 2000 -> balance = -800 (Refund due).
    OrderBillSummary bill = await billing.getOrderBill('ord-1');
    expect(bill.total, 1200);
    expect(bill.balance, -800);
    expect(bill.isRefundDue, isTrue);
    expect(bill.refundDueAmount, 800);

    // Void the 500 payment -> paid = 1500, balance = -300.
    final Payment voided = await billing.voidPayment(p2.id, actorId: actor);
    expect(voided.voided, isTrue);
    bill = await billing.getOrderBill('ord-1');
    expect(bill.paidTotal, 1500);
    expect(bill.balance, -300);

    // Voided payment is retained in history.
    final List<Payment> history = await billing.getPaymentsForOrder('ord-1');
    expect(history.length, 2);
    expect(history.where((Payment p) => p.voided).single.id, p2.id);

    // Record 300 refund -> balance = 0 (settled).
    final Payment refund = await billing.recordRefund(
      orderId: 'ord-1',
      amount: 300,
      mode: PaymentMode.cash,
      actorId: actor,
    );
    expect(refund.isRefund, isTrue);
    expect(refund.amount, -300);

    bill = await billing.getOrderBill('ord-1');
    expect(bill.paidTotal, 1200);
    expect(bill.balance, 0);
    expect(bill.isSettled, isTrue);
    expect(p1.voided, isFalse);
  });

  test('customerBalance sums across orders and rejects invalid amounts', () async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => now,
    );
    addTearDown(orders.dispose);
    addTearDown(billing.dispose);

    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
      ),
      items: <OrderItem>[makeItem(id: 'item-1', orderId: 'ord-1', price: 1000)],
      purchases: const <Purchase>[],
      actorId: actor,
    );
    await orders.saveOrder(
      order: Order(
        id: 'ord-2',
        number: 'RM-0002',
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
      ),
      items: <OrderItem>[makeItem(id: 'item-2', orderId: 'ord-2', price: 500)],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    await billing.recordPayment(
      orderId: 'ord-1',
      amount: 400,
      mode: PaymentMode.cash,
      actorId: actor,
    );

    expect(await billing.customerBalance('cust-1'), 1100);

    expect(
      () => billing.recordPayment(
        orderId: 'ord-1',
        amount: 0,
        mode: PaymentMode.cash,
        actorId: actor,
      ),
      throwsA(isA<BillingValidationException>()),
    );
    expect(
      () => billing.recordRefund(
        orderId: 'ord-1',
        amount: 0,
        mode: PaymentMode.cash,
        actorId: actor,
      ),
      throwsA(isA<BillingValidationException>()),
    );
    expect(
      () => billing.voidPayment('missing', actorId: actor),
      throwsA(isA<BillingValidationException>()),
    );
  });

  test('FirestoreBillingRepository queues writes without blocking offline', () async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final _HangingBillingAdapter adapter = _HangingBillingAdapter();
    final List<Object> writeErrors = <Object>[];
    final FirestoreBillingRepository billing = FirestoreBillingRepository(
      ordersRepository: orders,
      adapter: adapter,
      clock: () => now,
      onWriteError: (Object error, StackTrace _) => writeErrors.add(error),
    );
    addTearDown(orders.dispose);

    final Payment saved = await billing
        .recordPayment(
          orderId: 'ord-1',
          amount: 500,
          mode: PaymentMode.upi,
          actorId: actor,
        )
        .timeout(const Duration(milliseconds: 200));

    expect(saved.amount, 500);
    expect(adapter.pendingWrites.length, 1);

    adapter.pendingWrites.first.completeError(Exception('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(writeErrors.length, 1);
  });
}

class _HangingBillingAdapter implements BillingFirestoreAdapter {
  final List<Completer<void>> pendingWrites = <Completer<void>>[];

  @override
  Future<List<Map<String, Object?>>> getCollection(String collection) async =>
      const <Map<String, Object?>>[];

  @override
  Future<Map<String, Object?>?> getDoc(String collection, String id) async =>
      null;

  @override
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  ) {
    final Completer<void> completer = Completer<void>();
    pendingWrites.add(completer);
    return completer.future;
  }

  @override
  Stream<List<Map<String, Object?>>> watchCollection(String collection) =>
      const Stream<List<Map<String, Object?>>>.empty();
}
