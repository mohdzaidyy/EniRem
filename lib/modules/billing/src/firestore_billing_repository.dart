import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../orders/orders.dart';
import 'billing_models.dart';
import 'billing_rules.dart';

/// Callback invoked when a queued offline Firestore write later fails.
typedef BillingWriteErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Minimal seam over Cloud Firestore for [FirestoreBillingRepository].
abstract interface class BillingFirestoreAdapter {
  Stream<List<Map<String, Object?>>> watchCollection(String collection);
  Future<List<Map<String, Object?>>> getCollection(String collection);
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  );
  Future<Map<String, Object?>?> getDoc(String collection, String id);
}

class _RealBillingFirestoreAdapter implements BillingFirestoreAdapter {
  _RealBillingFirestoreAdapter(this._firestore);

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
  Stream<List<Map<String, Object?>>> watchCollection(String collection) {
    return _firestore
        .collection(collection)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getCollection(String collection) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection(collection)
        .get(const GetOptions(source: Source.serverAndCache));
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  ) {
    return _firestore.collection(collection).doc(id).set(data);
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
}

/// Firestore implementation of [BillingRepository].
///
/// Writes are queued immediately (`unawaited`) so offline saves never hang.
class FirestoreBillingRepository implements BillingRepository {
  FirestoreBillingRepository({
    required this.ordersRepository,
    BillingFirestoreAdapter? adapter,
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
    BillingWriteErrorHandler? onWriteError,
  }) : _adapter =
           adapter ??
           _RealBillingFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? DateTime.now,
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  static const String paymentsCollection = 'payments';

  final OrdersRepository ordersRepository;
  final BillingFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final BillingWriteErrorHandler _onWriteError;
  int _sequence = 0;

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreBillingRepository write failed: $error');
  }

  void _queueWrite(Future<void> future) {
    unawaited(
      future.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  List<Payment> _parseAndSort(
    List<Map<String, Object?>> docs, {
    String? orderId,
  }) {
    final List<Payment> list = docs
        .map(Payment.fromMap)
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
  Stream<List<Payment>> watchPaymentsForOrder(String orderId) {
    return _adapter
        .watchCollection(paymentsCollection)
        .map((List<Map<String, Object?>> docs) => _parseAndSort(docs, orderId: orderId));
  }

  @override
  Future<List<Payment>> getPaymentsForOrder(String orderId) async {
    final List<Map<String, Object?>> docs = await _adapter.getCollection(
      paymentsCollection,
    );
    return _parseAndSort(docs, orderId: orderId);
  }

  @override
  Stream<List<Payment>> watchAllPayments() {
    return _adapter
        .watchCollection(paymentsCollection)
        .map((List<Map<String, Object?>> docs) => _parseAndSort(docs));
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
    _queueWrite(_adapter.setDoc(paymentsCollection, payment.id, payment.toMap()));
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
    final Map<String, Object?>? doc = await _adapter.getDoc(
      paymentsCollection,
      paymentId,
    );
    if (doc == null) {
      throw const BillingValidationException('Payment not found.');
    }
    final Payment existing = Payment.fromMap(doc);
    if (existing.voided) return existing;
    final Payment updated = existing.copyWith(
      voided: true,
      updatedAt: _clock().toUtc(),
    );
    _queueWrite(_adapter.setDoc(paymentsCollection, updated.id, updated.toMap()));
    return updated;
  }

  @override
  Future<OrderBillSummary> getOrderBill(String orderId) async {
    final OrderAggregate? agg = await ordersRepository.getOrder(orderId);
    if (agg == null) {
      throw const BillingValidationException('Order not found.');
    }
    final List<Payment> payments = await getPaymentsForOrder(orderId);
    return computeOrderBill(agg, payments);
  }

  @override
  Stream<OrderBillSummary?> watchOrderBill(String orderId) async* {
    OrderAggregate? latestOrder = await ordersRepository.getOrder(orderId);
    List<Payment> latestPayments = await getPaymentsForOrder(orderId);
    yield latestOrder == null
        ? null
        : computeOrderBill(latestOrder, latestPayments);

    final StreamController<OrderBillSummary?> out =
        StreamController<OrderBillSummary?>();
    late final StreamSubscription<OrderAggregate?> orderSub;
    late final StreamSubscription<List<Payment>> paySub;

    void emit() {
      final OrderAggregate? agg = latestOrder;
      if (!out.isClosed) {
        out.add(
          agg == null ? null : computeOrderBill(agg, latestPayments),
        );
      }
    }

    orderSub = ordersRepository.watchOrder(orderId).listen((
      OrderAggregate? agg,
    ) {
      latestOrder = agg;
      emit();
    });
    paySub = watchPaymentsForOrder(orderId).listen((List<Payment> list) {
      latestPayments = list;
      emit();
    });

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
    final List<Map<String, Object?>> docs = await _adapter.getCollection(
      paymentsCollection,
    );
    final List<Payment> payments = docs.map(Payment.fromMap).toList();
    return computeCustomerBalance(orders, payments);
  }

  @override
  Stream<int> watchCustomerBalance(String customerId) {
    return watchAllPayments().asyncMap((List<Payment> payments) async {
      final List<OrderAggregate> orders = await _ordersForCustomer(customerId);
      return computeCustomerBalance(orders, payments);
    });
  }
}
