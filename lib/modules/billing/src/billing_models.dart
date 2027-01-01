/// Payment method (`specs/01-data-model.md`).
enum PaymentMode { cash, upi }

extension PaymentModeLabel on PaymentMode {
  String get label => switch (this) {
    PaymentMode.cash => 'Cash',
    PaymentMode.upi => 'UPI',
  };
}

/// Thrown when billing input or state transition violates domain rules.
class BillingValidationException implements Exception {
  const BillingValidationException(this.message);
  final String message;

  @override
  String toString() => 'BillingValidationException: $message';
}

/// Payment or refund recorded against an order (`specs/01-data-model.md`).
///
/// Negative [amount] represents a refund. Voided payments are retained for audit
/// and excluded from balance calculations (`specs/02-business-rules.md`).
class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.date,
    required this.mode,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.voided = false,
  });

  final String id;
  final String orderId;

  /// Whole rupees. Positive = payment received, negative = refund given.
  final int amount;
  final DateTime date;
  final PaymentMode mode;
  final bool voided;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  bool get isRefund => amount < 0;

  Payment copyWith({
    int? amount,
    DateTime? date,
    PaymentMode? mode,
    bool? voided,
    DateTime? updatedAt,
  }) {
    return Payment(
      id: id,
      orderId: orderId,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      mode: mode ?? this.mode,
      voided: voided ?? this.voided,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'orderId': orderId,
    'amount': amount,
    'date': date.toUtc().toIso8601String(),
    'mode': mode.name,
    'voided': voided,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Payment.fromMap(Map<String, Object?> map) {
    final String rawMode = (map['mode'] as String?) ?? 'cash';
    final PaymentMode mode = PaymentMode.values.firstWhere(
      (PaymentMode m) => m.name == rawMode,
      orElse: () => PaymentMode.cash,
    );
    return Payment(
      id: (map['id'] as String?) ?? '',
      orderId: (map['orderId'] as String?) ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      date: _parseDate(map['date']),
      mode: mode,
      voided: (map['voided'] as bool?) ?? false,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Payment &&
        other.id == id &&
        other.orderId == orderId &&
        other.amount == amount &&
        other.date == date &&
        other.mode == mode &&
        other.voided == voided &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    orderId,
    amount,
    date,
    mode,
    voided,
    createdAt,
    createdBy,
    updatedAt,
  );
}

/// Computed billing breakdown for one [OrderAggregate] in whole rupees.
class OrderBillSummary {
  const OrderBillSummary({
    required this.itemsTotal,
    required this.purchasesTotal,
    required this.extraChargesTotal,
    required this.discount,
    required this.total,
    required this.paidTotal,
    required this.balance,
  });

  final int itemsTotal;
  final int purchasesTotal;
  final int extraChargesTotal;
  final int discount;
  final int total;
  final int paidTotal;
  final int balance;

  bool get hasBalanceDue => balance > 0;
  bool get isRefundDue => balance < 0;
  int get refundDueAmount => balance < 0 ? -balance : 0;
  bool get isSettled => balance == 0;
}

/// Public billing repository interface (`specs/06-architecture.md`).
abstract interface class BillingRepository {
  Stream<List<Payment>> watchPaymentsForOrder(String orderId);
  Future<List<Payment>> getPaymentsForOrder(String orderId);
  Stream<List<Payment>> watchAllPayments();

  /// Records a payment (positive) or refund (negative). Rejects 0.
  Future<Payment> recordPayment({
    required String orderId,
    required int amount,
    required PaymentMode mode,
    DateTime? date,
    required String actorId,
  });

  /// Convenience method to record a refund of positive [amount] (stored as `-amount`).
  Future<Payment> recordRefund({
    required String orderId,
    required int amount,
    required PaymentMode mode,
    DateTime? date,
    required String actorId,
  });

  /// Voids a payment or refund without deleting it.
  Future<Payment> voidPayment(String paymentId, {required String actorId});

  Future<OrderBillSummary> getOrderBill(String orderId);
  Stream<OrderBillSummary?> watchOrderBill(String orderId);

  Future<int> customerBalance(String customerId);
  Stream<int> watchCustomerBalance(String customerId);
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw) ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}
