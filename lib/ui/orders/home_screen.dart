import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/notifications/notifications.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../customers/customers_ui.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'order_detail_screen.dart';

/// Home bucket filter per `03-screens.md`.
enum HomeOrderFilter { today, overdue, pending }

/// Home screen showing Today, Overdue, and Pending (nearest date first)
/// plus a quick "New customer" button alongside the shell's "New order" FAB.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.ordersRepository,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.actorId,
    this.schedulingRepository,
    this.billingRepository,
    this.templatesRepository,
    this.photosRepository,
    this.photoPicker,
    this.clock,
    super.key,
  });

  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final SchedulingRepository? schedulingRepository;
  final BillingRepository? billingRepository;
  final MessageTemplatesRepository? templatesRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final DateTime Function()? clock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeOrderFilter _filter = HomeOrderFilter.today;

  DateTime get _today => (widget.clock ?? DateTime.now)();

  Future<void> _openNewCustomer() async {
    final Customer? created = await Navigator.of(context).push<Customer>(
      MaterialPageRoute<Customer>(
        builder: (BuildContext context) => CustomerFormScreen(
          repository: widget.customersRepository,
          actorId: widget.actorId,
          measurementsRepository: widget.measurementsRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
    if (!mounted || created == null) return;
    showEniRemToast(
      context,
      message: 'Customer saved',
      subtitle: '${created.name} added with Self profile.',
    );
  }

  Future<void> _openOrder(
    OrderAggregate aggregate,
    Customer? customer,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => OrderDetailScreen(
          orderId: aggregate.order.id,
          ordersRepository: widget.ordersRepository,
          customersRepository: widget.customersRepository,
          measurementsRepository: widget.measurementsRepository,
          schedulingRepository: widget.schedulingRepository,
          billingRepository: widget.billingRepository,
          templatesRepository: widget.templatesRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          actorId: widget.actorId,
          initialOrder: aggregate,
          initialCustomer: customer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Customer>>(
      stream: widget.customersRepository.watchCustomers(includeArchived: true),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<Customer>> customersSnap,
      ) {
        final Map<String, Customer> customerById = <String, Customer>{
          for (final Customer c in customersSnap.data ?? const <Customer>[])
            c.id: c,
        };

        return StreamBuilder<List<OrderAggregate>>(
          stream: widget.ordersRepository.watchPendingOrders(),
          builder: (
            BuildContext context,
            AsyncSnapshot<List<OrderAggregate>> ordersSnap,
          ) {
            final List<OrderAggregate> allPending =
                ordersSnap.data ?? const <OrderAggregate>[];
            final ({
              List<OrderAggregate> today,
              List<OrderAggregate> overdue,
              List<OrderAggregate> pending,
            }) buckets = homeOrderBuckets(allPending, _today);

            final List<OrderAggregate> visible = switch (_filter) {
              HomeOrderFilter.today => buckets.today,
              HomeOrderFilter.overdue => buckets.overdue,
              HomeOrderFilter.pending => buckets.pending,
            };

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.md,
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.sm,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: EniRemSpacing.sm,
                    runSpacing: EniRemSpacing.sm,
                    children: <Widget>[
                      const Text('EniRem', style: EniRemTypography.screenTitle),
                      EniRemSecondaryButton(
                        label: 'New customer',
                        icon: Icons.person_add_alt_1_rounded,
                        expand: false,
                        onPressed: _openNewCustomer,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: EniRemSpacing.screenPadding,
                  ),
                  child: MediaQuery.textScalerOf(context).scale(1) > 1.35
                      ? Wrap(
                          spacing: EniRemSpacing.sm,
                          runSpacing: EniRemSpacing.xs,
                          children: <Widget>[
                            EniRemFilterChip(
                              label: 'Today (${buckets.today.length})',
                              selected: _filter == HomeOrderFilter.today,
                              onTap: () => setState(
                                () => _filter = HomeOrderFilter.today,
                              ),
                            ),
                            EniRemFilterChip(
                              label: 'Overdue (${buckets.overdue.length})',
                              selected: _filter == HomeOrderFilter.overdue,
                              onTap: () => setState(
                                () => _filter = HomeOrderFilter.overdue,
                              ),
                            ),
                            EniRemFilterChip(
                              label: 'Pending (${buckets.pending.length})',
                              selected: _filter == HomeOrderFilter.pending,
                              onTap: () => setState(
                                () => _filter = HomeOrderFilter.pending,
                              ),
                            ),
                          ],
                        )
                      : EniRemSegmentedControl<HomeOrderFilter>(
                          segments: <(HomeOrderFilter, String)>[
                            (
                              HomeOrderFilter.today,
                              'Today (${buckets.today.length})',
                            ),
                            (
                              HomeOrderFilter.overdue,
                              'Overdue (${buckets.overdue.length})',
                            ),
                            (
                              HomeOrderFilter.pending,
                              'Pending (${buckets.pending.length})',
                            ),
                          ],
                          selected: _filter,
                          onChanged: (HomeOrderFilter next) =>
                              setState(() => _filter = next),
                        ),
                ),
                const SizedBox(height: EniRemSpacing.sm),
                Expanded(
                  child: !ordersSnap.hasData
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: EniRemColors.primary,
                          ),
                        )
                      : visible.isEmpty
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            EniRemSpacing.screenPadding,
                            EniRemSpacing.md,
                            EniRemSpacing.screenPadding,
                            104,
                          ),
                          child: EniRemEmptyState(
                            icon: _filter == HomeOrderFilter.overdue
                                ? Icons.check_circle_outline_rounded
                                : Icons.checkroom_rounded,
                            title: switch (_filter) {
                              HomeOrderFilter.today => 'Nothing due today',
                              HomeOrderFilter.overdue => 'No overdue items',
                              HomeOrderFilter.pending => 'No pending orders',
                            },
                            message: switch (_filter) {
                              HomeOrderFilter.today =>
                                'Orders due today will appear here.',
                              HomeOrderFilter.overdue =>
                                'Everything is on schedule.',
                              HomeOrderFilter.pending =>
                                'Tap New order to book a new order.',
                            },
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            EniRemSpacing.screenPadding,
                            EniRemSpacing.xs,
                            EniRemSpacing.screenPadding,
                            104,
                          ),
                          itemCount: visible.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: EniRemSpacing.sm),
                          itemBuilder: (BuildContext context, int index) {
                            final OrderAggregate agg = visible[index];
                            final Customer? customer =
                                customerById[agg.order.customerId];
                            final DateTime due = nearestOpenDeliveryDate(agg);
                            final bool hasOverdue = agg.items.any(
                              (OrderItem i) => isItemOverdue(i, _today),
                            );
                            final List<OrderItem> openItems = agg.items
                                .where((OrderItem i) => !i.status.isClosed)
                                .toList();
                            final String garmentSummary = openItems.isEmpty
                                ? '${agg.order.number} · ${agg.items.length} item(s)'
                                : openItems.length == 1
                                ? '${openItems.first.garmentName} · ${openItems.first.workType.label}'
                                : '${openItems.first.garmentName} +${openItems.length - 1} more';
                            final OrderItem? primaryItem = openItems.isNotEmpty
                                ? openItems.first
                                : (agg.items.isNotEmpty
                                      ? agg.items.first
                                      : null);

                            return EniRemOrderCard(
                              customerName:
                                  customer?.name ?? agg.order.number,
                              garmentSummary: garmentSummary,
                              dueDateLabel: _formatShortDate(due),
                              statusLabel: hasOverdue
                                  ? 'Overdue'
                                  : (primaryItem?.status.label ?? 'Pending'),
                              statusTone: hasOverdue
                                  ? EniRemStatusTone.danger
                                  : itemStatusTone(
                                      primaryItem?.status ??
                                          OrderItemStatus.booked,
                                    ),
                              balanceCaption: 'Total',
                              balanceLabel: '₹${orderTotal(agg)}',
                              isBalanceOverdue: hasOverdue,
                              onTap: () => _openOrder(agg, customer),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

String _formatShortDate(DateTime date) {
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
