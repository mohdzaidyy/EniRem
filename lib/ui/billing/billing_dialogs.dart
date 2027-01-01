import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../shared/shared.dart';
import 'receipt_formatter.dart';

/// Opens a dialog to record a payment or refund on an order.
Future<Payment?> showRecordPaymentDialog(
  BuildContext context, {
  required BillingRepository billingRepository,
  required String orderId,
  required String actorId,
  bool initialRefund = false,
}) {
  return showDialog<Payment>(
    context: context,
    builder: (BuildContext context) => _RecordPaymentDialog(
      billingRepository: billingRepository,
      orderId: orderId,
      actorId: actorId,
      initialRefund: initialRefund,
    ),
  );
}

/// Opens a receipt preview dialog with Copy and Send on WhatsApp actions.
Future<void> showReceiptPreviewDialog(
  BuildContext context, {
  required OrderAggregate aggregate,
  required OrderBillSummary bill,
  Customer? customer,
  WhatsAppLauncher? whatsAppLauncher,
}) {
  final String receiptText = formatOrderReceiptText(
    aggregate: aggregate,
    bill: bill,
    customer: customer,
  );
  final Uri whatsappUri = buildWhatsAppUri(
    text: receiptText,
    phone: customer?.whatsapp ?? customer?.phone,
  );
  final WhatsAppLauncher launcher =
      whatsAppLauncher ??
      ((Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Text('Receipt · ${aggregate.order.number}'),
        content: SingleChildScrollView(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(EniRemSpacing.md),
            decoration: BoxDecoration(
              color: EniRemColors.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: EniRemColors.line),
            ),
            child: SelectableText(
              receiptText,
              style: EniRemTypography.body,
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: receiptText));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              showEniRemToast(context, message: 'Receipt copied');
            },
            child: const Text('Copy'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final bool launched = await launcher(whatsappUri);
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              if (!launched) {
                await Clipboard.setData(ClipboardData(text: receiptText));
                if (!context.mounted) return;
                showEniRemToast(
                  context,
                  message: 'WhatsApp not available',
                  subtitle: 'Receipt copied to clipboard instead.',
                );
              }
            },
            icon: const Icon(Icons.share_outlined, size: 18),
            label: const Text('Send on WhatsApp'),
          ),
        ],
      );
    },
  );
}

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({
    required this.billingRepository,
    required this.orderId,
    required this.actorId,
    required this.initialRefund,
  });

  final BillingRepository billingRepository;
  final String orderId;
  final String actorId;
  final bool initialRefund;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  late bool _isRefund = widget.initialRefund;
  PaymentMode _mode = PaymentMode.cash;
  final TextEditingController _amountController = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final int? amount = int.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter a whole rupee amount greater than 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final Payment saved = _isRefund
        ? await widget.billingRepository.recordRefund(
            orderId: widget.orderId,
            amount: amount,
            mode: _mode,
            actorId: widget.actorId,
          )
        : await widget.billingRepository.recordPayment(
            orderId: widget.orderId,
            amount: amount,
            mode: _mode,
            actorId: widget.actorId,
          );
    if (!mounted) return;
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isRefund ? 'Record refund' : 'Record payment'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            EniRemSegmentedControl<bool>(
              segments: const <(bool, String)>[
                (false, 'Payment'),
                (true, 'Refund'),
              ],
              selected: _isRefund,
              onChanged: (bool value) => setState(() => _isRefund = value),
            ),
            const SizedBox(height: EniRemSpacing.md),
            EniRemTextField(
              label: 'Amount (₹)',
              controller: _amountController,
              keyboardType: TextInputType.number,
              hintText: '500',
            ),
            const SizedBox(height: EniRemSpacing.md),
            const Text('Mode', style: EniRemTypography.label),
            const SizedBox(height: EniRemSpacing.xs),
            EniRemSegmentedControl<PaymentMode>(
              segments: const <(PaymentMode, String)>[
                (PaymentMode.cash, 'Cash'),
                (PaymentMode.upi, 'UPI'),
              ],
              selected: _mode,
              onChanged: (PaymentMode mode) => setState(() => _mode = mode),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: EniRemSpacing.sm),
              Text(
                _error!,
                style: EniRemTypography.secondary.copyWith(
                  color: EniRemColors.danger,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
