import '../../orders/orders.dart';
import 'billing_models.dart';

/// Computes [OrderBillSummary] for [aggregate] and its [payments]
/// (`specs/02-business-rules.md`):
/// - Total = non-cancelled item prices + their purchase charges + extra charges - discount.
/// - Balance = total - non-voided payments (negative = refund due).
OrderBillSummary computeOrderBill(
  OrderAggregate aggregate,
  Iterable<Payment> payments,
) {
  int itemsTotal = 0;
  int purchasesTotal = 0;

  for (final OrderItem item in aggregate.items) {
    if (item.status == OrderItemStatus.cancelled) continue;
    itemsTotal += item.price;
    for (final Purchase purchase in aggregate.purchasesForItem(item.id)) {
      purchasesTotal += purchase.amountCharged;
    }
  }

  int extraChargesTotal = 0;
  for (final ExtraCharge charge in aggregate.order.extraCharges) {
    extraChargesTotal += charge.amount;
  }

  final int discount = aggregate.order.discount;
  final int total = itemsTotal + purchasesTotal + extraChargesTotal - discount;

  int paidTotal = 0;
  for (final Payment payment in payments) {
    if (payment.voided) continue;
    if (payment.orderId != aggregate.order.id) continue;
    paidTotal += payment.amount;
  }

  return OrderBillSummary(
    itemsTotal: itemsTotal,
    purchasesTotal: purchasesTotal,
    extraChargesTotal: extraChargesTotal,
    discount: discount,
    total: total,
    paidTotal: paidTotal,
    balance: total - paidTotal,
  );
}

/// Computes total outstanding balance across all [customerOrders]
/// (positive = customer owes, negative = refund due).
int computeCustomerBalance(
  Iterable<OrderAggregate> customerOrders,
  Iterable<Payment> payments,
) {
  int sum = 0;
  for (final OrderAggregate order in customerOrders) {
    sum += computeOrderBill(order, payments).balance;
  }
  return sum;
}

/// Delivery with a balance due is allowed after a warning (`02-business-rules.md`).
bool shouldWarnBalanceOnDelivery(OrderBillSummary bill) => bill.hasBalanceDue;
