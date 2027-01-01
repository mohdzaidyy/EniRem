import 'dart:async';

import '../../orders/orders.dart';
import 'billing_models.dart';
import 'billing_rules.dart';

/// In-memory implementation of [BillingRepository] for tests and previews.
class InMemoryBillingRepository implements BillingRepository {
  InMemoryBillingRepository({
    required this.ordersRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final OrdersRepository ordersRepository;
  final DateTime Function() _clock;
  final Map<String, Payment> _payments = <String, Payment>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _sequence = 0;

  List<Payment> _sortedPayments({String? orderId}) {
    final List<Payment> list = _payments.values
        .where((Payment p) => orderId == null || p.orderId == orderId)
        .toList();
    list.sort((Payment a, Payment b) {
      final int byDate = b.date.compareTo(a.date);
      if (byDate != 0) return byDate;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  @override
  Stream<List<Payment>> watchPaymentsForOrder(String orderId) async* {
    yield _sortedPayments(orderId: orderId);
    await for (final void _ in _changes.stream) {
      yield _sortedPayments(orderId: orderId);
    }
  }

  @override
  Future<List<Payment>> getPaymentsForOrder(String orderId) async {
    return _sortedPayments(orderId: orderId);
  }

  @override
  Stream<List<Payment>> watchAllPayments() async* {
    yield _sortedPayments();
    await for (final void _ in _changes.stream) {
      yield _sortedPayments();
    }
  }

  @override
  Future<Payment> recordPayment({
    required String orderId,
    required int amount,
    required PaymentMode mode,
    DateTime? date,
    required String actorId,
  }) async {
    if (orderId.trim().isEmpty) {
      throw const BillingValidationException('Order ID is required.');
    }
    if (amount == 0) {
      throw const BillingValidationException('Payment amount cannot be zero.');
    }
    final DateTime now = _clock().toUtc();
    _sequence += 1;
    final Payment payment = Payment(
      id: 'pay-${now.microsecondsSinceEpoch}-$_sequence',
      orderId: orderId,
      amount: amount,
      date: (date ?? _clock()).toUtc(),
      mode: mode,
      voided: false,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _payments[payment.id] = payment;
    _changes.add(null);
    return payment;
  }

  @override
  Future<Payment> recordRefund({
    required String orderId,
    required int amount,
    required PaymentMode mode,
    DateTime? date,
    required String actorId,
  }) {
    if (amount <= 0) {
      throw const BillingValidationException(
        'Refund amount must be greater than zero.',
      );
    }
    return recordPayment(
      orderId: orderId,
      amount: -amount,
      mode: mode,
      date: date,
      actorId: actorId,
    );
  }

  @override
  Future<Payment> voidPayment(
    String paymentId, {
    required String actorId,
  }) async {
    final Payment? existing = _payments[paymentId];
    if (existing == null) {
      throw const BillingValidationException('Payment not found.');
    }
    if (existing.voided) return existing;
    final Payment updated = existing.copyWith(
      voided: true,
      updatedAt: _clock().toUtc(),
    );
    _payments[paymentId] = updated;
    _changes.add(null);
    return updated;
  }

  @override
  Future<OrderBillSummary> getOrderBill(String orderId) async {
    final OrderAggregate? agg = await ordersRepository.getOrder(orderId);
    if (agg == null) {
      throw const BillingValidationException('Order not found.');
    }
    return computeOrderBill(agg, _sortedPayments(orderId: orderId));
  }

  @override
  Stream<OrderBillSummary?> watchOrderBill(String orderId) async* {
    OrderAggregate? latestOrder = await ordersRepository.getOrder(orderId);
    yield latestOrder == null
        ? null
        : computeOrderBill(latestOrder, _sortedPayments(orderId: orderId));

    final StreamController<OrderBillSummary?> out =
        StreamController<OrderBillSummary?>();
    late final StreamSubscription<OrderAggregate?> orderSub;
    late final StreamSubscription<void> paySub;

    void emit() {
      final OrderAggregate? agg = latestOrder;
      if (!out.isClosed) {
        out.add(
          agg == null
              ? null
              : computeOrderBill(agg, _sortedPayments(orderId: orderId)),
        );
      }
    }

    orderSub = ordersRepository.watchOrder(orderId).listen((
      OrderAggregate? agg,
    ) {
      latestOrder = agg;
      emit();
    });
    paySub = _changes.stream.listen((_) => emit());

    try {
      await for (final OrderBillSummary? summary in out.stream) {
        yield summary;
      }
    } finally {
      await orderSub.cancel();
      await paySub.cancel();
      await out.close();
    }
  }

  Future<List<OrderAggregate>> _ordersForCustomer(String customerId) async {
    final List<OrderAggregate> pending = await ordersRepository.pending();
    final List<OrderAggregate> history = await ordersRepository.history();
    return <OrderAggregate>[
      ...pending,
      ...history,
    ].where((OrderAggregate agg) => agg.order.customerId == customerId).toList();
  }

  @override
  Future<int> customerBalance(String customerId) async {
    final List<OrderAggregate> orders = await _ordersForCustomer(customerId);
    return computeCustomerBalance(orders, _payments.values);
  }

  @override
  Stream<int> watchCustomerBalance(String customerId) async* {
    yield await customerBalance(customerId);
    await for (final void _ in _changes.stream) {
      yield await customerBalance(customerId);
    }
  }

  void dispose() {
    _changes.close();
  }
}
