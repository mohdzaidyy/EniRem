import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';

/// Function signature for launching a WhatsApp share URI (injectable for tests).
typedef WhatsAppLauncher = Future<bool> Function(Uri uri);

/// Formats a plain-text order receipt suitable for WhatsApp sharing.
String formatOrderReceiptText({
  required OrderAggregate aggregate,
  required OrderBillSummary bill,
  Customer? customer,
}) {
  final StringBuffer buf = StringBuffer()
    ..writeln('EniRem Boutique — Receipt')
    ..writeln('Order: ${aggregate.order.number}');
  if (customer != null) {
    buf.writeln('Customer: ${customer.name}');
  }
  buf.writeln('');

  for (final OrderItem item in aggregate.items) {
    if (item.status == OrderItemStatus.cancelled) continue;
    buf.writeln(
      '• ${item.garmentName} (${item.workType.label}): ₹${item.price}',
    );
    for (final Purchase purchase in aggregate.purchasesForItem(item.id)) {
      if (purchase.amountCharged > 0) {
        buf.writeln('  + ${purchase.name}: ₹${purchase.amountCharged}');
      }
    }
  }

  for (final ExtraCharge charge in aggregate.order.extraCharges) {
    buf.writeln('• ${charge.label}: ₹${charge.amount}');
  }
  if (aggregate.order.discount > 0) {
    buf.writeln('• Discount: -₹${aggregate.order.discount}');
  }

  buf
    ..writeln('')
    ..writeln('Total: ₹${bill.total}')
    ..writeln('Paid: ₹${bill.paidTotal}');

  if (bill.isRefundDue) {
    buf.writeln('Refund due: ₹${bill.refundDueAmount}');
  } else if (bill.isSettled) {
    buf.writeln('Balance: ₹0 (Settled)');
  } else {
    buf.writeln('Balance due: ₹${bill.balance}');
  }

  return buf.toString().trimRight();
}

/// Builds a `https://wa.me/...` URI prefilled with [text].
Uri buildWhatsAppUri({required String text, String? phone}) {
  String digits = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 10) {
    digits = '91$digits';
  }
  final String path = digits.length >= 10 ? '/$digits' : '/';
  return Uri.https('wa.me', path, <String, String>{'text': text});
}
