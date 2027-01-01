import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../billing/billing_ui.dart';
import '../notifications/notifications_ui.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'new_order_screen.dart';

/// Maps [OrderItemStatus] to an accessible status chip tone.
EniRemStatusTone itemStatusTone(OrderItemStatus status) => switch (status) {
  OrderItemStatus.booked || OrderItemStatus.cutting => EniRemStatusTone.neutral,
  OrderItemStatus.stitching ||
  OrderItemStatus.trial => EniRemStatusTone.primary,
  OrderItemStatus.ready || OrderItemStatus.delivered => EniRemStatusTone.success,
  OrderItemStatus.cancelled => EniRemStatusTone.danger,
};

/// Order detail page showing items with status controls, purchases,
/// measurement snapshots, and bill summary.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    required this.orderId,
    required this.ordersRepository,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.actorId,
    this.schedulingRepository,
    this.billingRepository,
    this.templatesRepository,
    this.whatsAppLauncher,
    this.photosRepository,
    this.photoPicker,
    this.initialOrder,
    this.initialCustomer,
    super.key,
  });

  final String orderId;
  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final SchedulingRepository? schedulingRepository;
  final BillingRepository? billingRepository;
  final MessageTemplatesRepository? templatesRepository;
  final WhatsAppLauncher? whatsAppLauncher;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final OrderAggregate? initialOrder;
  final Customer? initialCustomer;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Customer? _customer;

  @override
  void initState() {
    super.initState();
    _customer = widget.initialCustomer;
    _loadCustomer();
  }

  Future<void> _loadCustomer() async {
    String? customerId = widget.initialOrder?.order.customerId;
    if (customerId == null) {
      final OrderAggregate? agg = await widget.ordersRepository.getOrder(
        widget.orderId,
      );
      customerId = agg?.order.customerId;
    }
    if (customerId == null) return;
    final Customer? found = await widget.customersRepository.getById(
      customerId,
    );
    if (!mounted || found == null) return;
    setState(() => _customer = found);
  }

  Future<void> _editOrder(OrderAggregate aggregate) async {
    final OrderAggregate? updated = await Navigator.of(context)
        .push<OrderAggregate>(
          MaterialPageRoute<OrderAggregate>(
            builder: (BuildContext context) => NewOrderScreen(
              ordersRepository: widget.ordersRepository,
              customersRepository: widget.customersRepository,
              measurementsRepository: widget.measurementsRepository,
              schedulingRepository: widget.schedulingRepository,
              photosRepository: widget.photosRepository,
              photoPicker: widget.photoPicker,
              actorId: widget.actorId,
              existing: aggregate,
              initialCustomer: _customer,
            ),
          ),
        );
    if (!mounted || updated == null) return;
    showEniRemToast(context, message: 'Order updated');
  }

  Future<void> _setStatus(OrderItem item, OrderItemStatus status) async {
    if (item.status == status) return;
    if (status == OrderItemStatus.delivered &&
        widget.billingRepository != null) {
      final OrderBillSummary bill = await widget.billingRepository!.getOrderBill(
        widget.orderId,
      );
      if (!mounted) return;
      if (shouldWarnBalanceOnDelivery(bill)) {
        final bool? proceed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) {
            return AlertDialog(
              title: Text('Balance due: ₹${bill.balance}'),
              content: Text(
                'This order still has an unpaid balance of ₹${bill.balance}. '
                'Mark ${item.garmentName} as Delivered anyway?',
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Deliver anyway'),
                ),
              ],
            );
          },
        );
        if (proceed != true || !mounted) return;
      }
    }
    await widget.ordersRepository.setStatus(
      itemId: item.id,
      status: status,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    showEniRemToast(
      context,
      message: '${item.garmentName}: ${status.label}',
    );
  }

  Future<void> _togglePurchase(Purchase purchase) async {
    final bool next = !purchase.bought;
    await widget.ordersRepository.setPurchaseBought(
      purchaseId: purchase.id,
      bought: next,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    showEniRemToast(
      context,
      message: next ? '${purchase.name} bought' : '${purchase.name} marked to buy',
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<OrderAggregate?>(
      stream: widget.ordersRepository.watchOrder(widget.orderId),
      initialData: widget.initialOrder,
      builder: (
        BuildContext context,
        AsyncSnapshot<OrderAggregate?> snapshot,
      ) {
        final OrderAggregate? aggregate = snapshot.data;

        return Scaffold(
          backgroundColor: EniRemColors.bg,
          appBar: AppBar(
            title: Text(aggregate?.order.number ?? 'Order'),
            actions: <Widget>[
              if (aggregate != null)
                IconButton(
                  tooltip: 'Edit order',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editOrder(aggregate),
                ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: EniRemContentWidth(
              child: aggregate == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: EniRemColors.primary,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        EniRemSpacing.screenPadding,
                        EniRemSpacing.xs,
                        EniRemSpacing.screenPadding,
                        EniRemSpacing.xl,
                      ),
                      children: <Widget>[
                        _OrderHeaderCard(
                          aggregate: aggregate,
                          customer: _customer,
                        ),
                        const SizedBox(height: EniRemSpacing.lg),
                        const Text(
                          'Items',
                          style: EniRemTypography.sectionTitle,
                        ),
                        const SizedBox(height: EniRemSpacing.sm),
                        ...aggregate.items.map(
                          (OrderItem item) => Padding(
                            padding: const EdgeInsets.only(
                              bottom: EniRemSpacing.md,
                            ),
                            child: _OrderItemCard(
                              item: item,
                              purchases: aggregate.purchasesForItem(item.id),
                              photosRepository: widget.photosRepository,
                              onStatusSelected: (OrderItemStatus status) =>
                                  _setStatus(item, status),
                              onTogglePurchase: _togglePurchase,
                            ),
                          ),
                        ),
                        const SizedBox(height: EniRemSpacing.sm),
                        _BillSummaryCard(
                          aggregate: aggregate,
                          customer: _customer,
                          actorId: widget.actorId,
                          billingRepository: widget.billingRepository,
                          templatesRepository: widget.templatesRepository,
                          whatsAppLauncher: widget.whatsAppLauncher,
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _OrderHeaderCard extends StatelessWidget {
  const _OrderHeaderCard({required this.aggregate, required this.customer});

  final OrderAggregate aggregate;
  final Customer? customer;

  @override
  Widget build(BuildContext context) {
    final bool pending = aggregate.isPending;

    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  customer?.name ?? 'Customer',
                  style: EniRemTypography.sectionTitle,
                ),
              ),
              EniRemStatusChip(
                label: pending ? 'Pending' : 'Completed',
                tone: pending
                    ? EniRemStatusTone.primary
                    : EniRemStatusTone.success,
              ),
            ],
          ),
          if (customer != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.xs),
            Text(customer!.phone, style: EniRemTypography.secondary),
          ],
          const SizedBox(height: EniRemSpacing.sm),
          Text(
            'Booked ${_formatDate(aggregate.order.orderDate)} · ${aggregate.items.length} item(s)',
            style: EniRemTypography.secondary,
          ),
        ],
      ),
    );
  }
}

class _OrderItemCard extends StatelessWidget {
  const _OrderItemCard({
    required this.item,
    required this.purchases,
    required this.onStatusSelected,
    required this.onTogglePurchase,
    this.photosRepository,
  });

  final OrderItem item;
  final List<Purchase> purchases;
  final PhotosRepository? photosRepository;
  final ValueChanged<OrderItemStatus> onStatusSelected;
  final ValueChanged<Purchase> onTogglePurchase;

  @override
  Widget build(BuildContext context) {
    final bool cancelled = item.status == OrderItemStatus.cancelled;

    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${item.garmentName} · ${item.workType.label}',
                      style: EniRemTypography.sectionTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Due ${_formatDate(item.deliveryDate)}',
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              Text(
                '₹${item.price}',
                style: EniRemTypography.money.copyWith(
                  decoration: cancelled ? TextDecoration.lineThrough : null,
                  color: cancelled ? EniRemColors.inkMuted : EniRemColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.sm),
          EniRemStatusChip(
            label: item.status.label,
            tone: itemStatusTone(item.status),
          ),
          const SizedBox(height: EniRemSpacing.md),
          const Text('Status', style: EniRemTypography.label),
          const SizedBox(height: EniRemSpacing.xs),
          Wrap(
            spacing: EniRemSpacing.sm,
            runSpacing: EniRemSpacing.xs,
            children: OrderItemStatus.values.map((OrderItemStatus s) {
              return EniRemFilterChip(
                label: s.label,
                selected: item.status == s,
                onTap: () => onStatusSelected(s),
              );
            }).toList(),
          ),
          if (_hasDesignNotes(item)) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            const Divider(),
            const SizedBox(height: EniRemSpacing.sm),
            if (item.fabricNotes != null)
              _DetailLine('Fabric', item.fabricNotes!),
            if (item.defects != null) _DetailLine('Defects', item.defects!),
            if (item.trims != null) _DetailLine('Trims', item.trims!),
            if (item.embellishments != null)
              _DetailLine('Embellishments', item.embellishments!),
            if (item.styleNotes != null) _DetailLine('Style', item.styleNotes!),
          ],
          if (item.measurementSnapshot != null &&
              item.measurementSnapshot!.values.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            const Divider(),
            const SizedBox(height: EniRemSpacing.sm),
            const Text('Measurements', style: EniRemTypography.label),
            const SizedBox(height: EniRemSpacing.xs),
            Wrap(
              spacing: EniRemSpacing.md,
              runSpacing: EniRemSpacing.xs,
              children: item.measurementSnapshot!.values.entries
                  .map(
                    (MapEntry<String, String> e) => Text(
                      '${e.key}: ${e.value}',
                      style: EniRemTypography.secondaryStrong,
                    ),
                  )
                  .toList(),
            ),
          ],
          if (purchases.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            const Divider(),
            const SizedBox(height: EniRemSpacing.sm),
            const Text('Purchases', style: EniRemTypography.label),
            const SizedBox(height: EniRemSpacing.xs),
            ...purchases.map(
              (Purchase p) => InkWell(
                onTap: () => onTogglePurchase(p),
                borderRadius: EniRemRadii.inputBorder,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        p.bought
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: p.bought
                            ? EniRemColors.success
                            : EniRemColors.control,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.quantity != null
                              ? '${p.name} (${p.quantity})'
                              : p.name,
                          style: EniRemTypography.body.copyWith(
                            decoration: p.bought
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      Text(
                        '₹${p.amountCharged}',
                        style: EniRemTypography.secondaryStrong,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (photosRepository != null && item.photos.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            StreamBuilder<List<PhotoRecord>>(
              stream: photosRepository!.watchFor(item.id),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<PhotoRecord>> snapshot,
              ) {
                final List<PhotoRecord> list =
                    snapshot.data ?? const <PhotoRecord>[];
                if (list.isEmpty) return const SizedBox.shrink();
                return PhotoAttachmentsSection(
                  title: 'Photos',
                  subtitle: 'Tap any photo to view.',
                  photosRepository: photosRepository!,
                  photos: list,
                  canAdd: false,
                  onRetryUpload: photosRepository!.retryFailed,
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  bool _hasDesignNotes(OrderItem item) =>
      item.fabricNotes != null ||
      item.defects != null ||
      item.trims != null ||
      item.embellishments != null ||
      item.styleNotes != null;
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 112,
            child: Text(label, style: EniRemTypography.secondary),
          ),
          Expanded(child: Text(value, style: EniRemTypography.body)),
        ],
      ),
    );
  }
}

class _BillSummaryCard extends StatelessWidget {
  const _BillSummaryCard({
    required this.aggregate,
    required this.customer,
    required this.actorId,
    this.billingRepository,
    this.templatesRepository,
    this.whatsAppLauncher,
  });

  final OrderAggregate aggregate;
  final Customer? customer;
  final String actorId;
  final BillingRepository? billingRepository;
  final MessageTemplatesRepository? templatesRepository;
  final WhatsAppLauncher? whatsAppLauncher;

  @override
  Widget build(BuildContext context) {
    final BillingRepository? billing = billingRepository;
    if (billing == null) {
      final int total = orderTotal(aggregate);
      return EniRemCard(
        padding: const EdgeInsets.all(EniRemSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Bill', style: EniRemTypography.sectionTitle),
            const SizedBox(height: EniRemSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text('Total', style: EniRemTypography.bodyStrong),
                Text('₹$total', style: EniRemTypography.money),
              ],
            ),
          ],
        ),
      );
    }

    return StreamBuilder<OrderBillSummary?>(
      stream: billing.watchOrderBill(aggregate.order.id),
      initialData: computeOrderBill(aggregate, const <Payment>[]),
      builder: (
        BuildContext context,
        AsyncSnapshot<OrderBillSummary?> billSnap,
      ) {
        final OrderBillSummary bill =
            billSnap.data ?? computeOrderBill(aggregate, const <Payment>[]);

        return StreamBuilder<List<Payment>>(
          stream: billing.watchPaymentsForOrder(aggregate.order.id),
          initialData: const <Payment>[],
          builder: (
            BuildContext context,
            AsyncSnapshot<List<Payment>> paymentsSnap,
          ) {
            final List<Payment> payments =
                paymentsSnap.data ?? const <Payment>[];

            final String balanceLabel = bill.isRefundDue
                ? 'Refund due'
                : bill.isSettled
                ? 'Balance'
                : 'Balance due';
            final String balanceAmount = bill.isRefundDue
                ? '₹${bill.refundDueAmount}'
                : '₹${bill.balance}';
            final Color balanceColor = bill.isRefundDue
                ? EniRemColors.warning
                : bill.isSettled
                ? EniRemColors.success
                : EniRemColors.danger;

            return EniRemCard(
              padding: const EdgeInsets.all(EniRemSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('Bill', style: EniRemTypography.sectionTitle),
                  const SizedBox(height: EniRemSpacing.sm),
                  _BillLine(label: 'Items', value: '₹${bill.itemsTotal}'),
                  if (bill.purchasesTotal > 0)
                    _BillLine(
                      label: 'Purchases',
                      value: '₹${bill.purchasesTotal}',
                    ),
                  for (final ExtraCharge c in aggregate.order.extraCharges)
                    _BillLine(label: c.label, value: '₹${c.amount}'),
                  if (bill.discount > 0)
                    _BillLine(label: 'Discount', value: '-₹${bill.discount}'),
                  const SizedBox(height: EniRemSpacing.xs),
                  const Divider(),
                  const SizedBox(height: EniRemSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Text('Total', style: EniRemTypography.bodyStrong),
                      Text('₹${bill.total}', style: EniRemTypography.money),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _BillLine(label: 'Paid', value: '₹${bill.paidTotal}'),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        balanceLabel,
                        style: EniRemTypography.bodyStrong.copyWith(
                          color: balanceColor,
                        ),
                      ),
                      Text(
                        balanceAmount,
                        style: EniRemTypography.money.copyWith(
                          color: balanceColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: EniRemSpacing.md),
                  Wrap(
                    spacing: EniRemSpacing.sm,
                    runSpacing: EniRemSpacing.sm,
                    children: <Widget>[
                      FilledButton.icon(
                        onPressed: () async {
                          final Payment? saved = await showRecordPaymentDialog(
                            context,
                            billingRepository: billing,
                            orderId: aggregate.order.id,
                            actorId: actorId,
                            initialRefund: bill.isRefundDue,
                          );
                          if (!context.mounted || saved == null) return;
                          showEniRemToast(
                            context,
                            message: saved.isRefund
                                ? 'Refund recorded'
                                : 'Payment recorded',
                            subtitle:
                                '₹${saved.amount.abs()} (${saved.mode.label})',
                          );
                        },
                        icon: const Icon(Icons.payments_outlined, size: 18),
                        label: const Text('Add payment'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => showReceiptPreviewDialog(
                          context,
                          aggregate: aggregate,
                          bill: bill,
                          customer: customer,
                          whatsAppLauncher: whatsAppLauncher,
                        ),
                        icon: const Icon(Icons.share_outlined, size: 18),
                        label: const Text('Share receipt'),
                      ),
                      if (templatesRepository != null)
                        OutlinedButton.icon(
                          onPressed: () => showSendWhatsAppDialog(
                            context,
                            templatesRepository: templatesRepository!,
                            aggregate: aggregate,
                            bill: bill,
                            customer: customer,
                            whatsAppLauncher: whatsAppLauncher,
                          ),
                          icon: const Icon(Icons.chat_outlined, size: 18),
                          label: const Text('Message'),
                        ),
                    ],
                  ),
                  if (payments.isNotEmpty) ...<Widget>[
                    const SizedBox(height: EniRemSpacing.md),
                    const Text(
                      'Payments',
                      style: EniRemTypography.bodyStrong,
                    ),
                    const SizedBox(height: EniRemSpacing.xs),
                    for (final Payment p in payments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${p.isRefund ? 'Refund' : 'Payment'} · '
                                '${p.mode.label} · ${_formatDate(p.date)}',
                                style: EniRemTypography.secondary.copyWith(
                                  decoration: p.voided
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            Text(
                              '${p.isRefund ? '-' : ''}₹${p.amount.abs()}',
                              style: EniRemTypography.secondaryStrong.copyWith(
                                decoration: p.voided
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (p.voided)
                              const EniRemStatusChip(
                                label: 'Voided',
                                tone: EniRemStatusTone.neutral,
                              )
                            else
                              TextButton(
                                onPressed: () async {
                                  await billing.voidPayment(
                                    p.id,
                                    actorId: actorId,
                                  );
                                  if (!context.mounted) return;
                                  showEniRemToast(
                                    context,
                                    message: 'Payment voided',
                                  );
                                },
                                child: const Text('Void'),
                              ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: EniRemTypography.secondary),
          Text(value, style: EniRemTypography.secondaryStrong),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final DateTime local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
