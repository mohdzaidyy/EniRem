import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'order_detail_screen.dart';

/// Finished orders (all items Delivered or Cancelled), searchable by customer.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.ordersRepository,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.actorId,
    this.photosRepository,
    this.billingRepository,
    this.templatesRepository,
    this.photoPicker,
    super.key,
  });

  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final PhotosRepository? photosRepository;
  final BillingRepository? billingRepository;
  final MessageTemplatesRepository? templatesRepository;
  final PhotoPicker? photoPicker;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: const Text('History')),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: StreamBuilder<List<Customer>>(
            stream: widget.customersRepository.watchCustomers(
              includeArchived: true,
            ),
            builder: (
              BuildContext context,
              AsyncSnapshot<List<Customer>> customersSnap,
            ) {
              final Map<String, Customer> customerById = <String, Customer>{
                for (final Customer c
                    in customersSnap.data ?? const <Customer>[])
                  c.id: c,
              };

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      EniRemSpacing.screenPadding,
                      EniRemSpacing.xs,
                      EniRemSpacing.screenPadding,
                      EniRemSpacing.sm,
                    ),
                    child: EniRemSearchField(
                      hintText: 'Search by customer or order #',
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      onClear: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    ),
                  ),
                  Expanded(
                    child: StreamBuilder<List<OrderAggregate>>(
                      stream: widget.ordersRepository.watchHistoryOrders(),
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<List<OrderAggregate>> snapshot,
                      ) {
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: EniRemColors.primary,
                            ),
                          );
                        }

                        final String query =
                            _searchController.text.trim().toLowerCase();
                        final List<OrderAggregate> filtered = snapshot.data!
                            .where((OrderAggregate agg) {
                              if (query.isEmpty) return true;
                              final Customer? customer =
                                  customerById[agg.order.customerId];
                              final bool nameHit =
                                  customer?.name.toLowerCase().contains(
                                    query,
                                  ) ??
                                  false;
                              final bool phoneHit =
                                  customer?.phone.toLowerCase().contains(
                                    query,
                                  ) ??
                                  false;
                              final bool numberHit = agg.order.number
                                  .toLowerCase()
                                  .contains(query);
                              return nameHit || phoneHit || numberHit;
                            })
                            .toList();

                        if (filtered.isEmpty) {
                          final bool searching = query.isNotEmpty;
                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(
                              EniRemSpacing.screenPadding,
                            ),
                            child: EniRemEmptyState(
                              icon: searching
                                  ? Icons.search_off_rounded
                                  : Icons.history_rounded,
                              title: searching
                                  ? 'No matching orders'
                                  : 'No finished orders yet',
                              message: searching
                                  ? 'Try a different customer name or order number.'
                                  : 'Orders appear here once every item is Delivered or Cancelled.',
                            ),
                          );
                        }

                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            EniRemSpacing.screenPadding,
                            EniRemSpacing.xs,
                            EniRemSpacing.screenPadding,
                            EniRemSpacing.xl,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: EniRemSpacing.sm),
                          itemBuilder: (BuildContext context, int index) {
                            final OrderAggregate agg = filtered[index];
                            final Customer? customer =
                                customerById[agg.order.customerId];
                            final bool allCancelled = agg.items.every(
                              (OrderItem i) =>
                                  i.status == OrderItemStatus.cancelled,
                            );

                            return EniRemOrderCard(
                              customerName:
                                  customer?.name ?? agg.order.number,
                              garmentSummary:
                                  '${agg.order.number} · ${agg.items.length} item(s)',
                              dueDateLabel: _formatDate(agg.order.orderDate),
                              statusLabel: allCancelled
                                  ? 'Cancelled'
                                  : 'Delivered',
                              statusTone: allCancelled
                                  ? EniRemStatusTone.danger
                                  : EniRemStatusTone.success,
                              balanceCaption: 'Total',
                              balanceLabel: '₹${orderTotal(agg)}',
                              onTap: () {
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (BuildContext context) =>
                                        OrderDetailScreen(
                                          orderId: agg.order.id,
                                          ordersRepository:
                                              widget.ordersRepository,
                                          customersRepository:
                                              widget.customersRepository,
                                          measurementsRepository:
                                              widget.measurementsRepository,
                                          billingRepository:
                                              widget.billingRepository,
                                          templatesRepository:
                                              widget.templatesRepository,
                                          photosRepository:
                                              widget.photosRepository,
                                          photoPicker: widget.photoPicker,
                                          actorId: widget.actorId,
                                          initialOrder: agg,
                                          initialCustomer: customer,
                                        ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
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
  return '${local.day} ${months[local.month - 1]}';
}
