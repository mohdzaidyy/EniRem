import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../measurements/measurements_ui.dart';
import '../orders/order_detail_screen.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'customer_form_screen.dart';

/// Customer detail screen with contact details, profiles, direct
/// Measure / History buttons, and archive action.
class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({
    required this.repository,
    required this.actorId,
    required this.customerId,
    this.initialCustomer,
    this.measurementsRepository,
    this.ordersRepository,
    this.billingRepository,
    this.schedulingRepository,
    this.photosRepository,
    this.photoPicker,
    super.key,
  });

  final CustomersRepository repository;
  final String actorId;
  final String customerId;
  final Customer? initialCustomer;
  final MeasurementsRepository? measurementsRepository;
  final OrdersRepository? ordersRepository;
  final BillingRepository? billingRepository;
  final SchedulingRepository? schedulingRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Customer? _customer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _customer = widget.initialCustomer;
    _loading = widget.initialCustomer == null;
    _reload();
  }

  Future<void> _reload() async {
    final Customer? fresh = await widget.repository.getById(widget.customerId);
    if (!mounted) return;
    setState(() {
      _customer = fresh;
      _loading = false;
    });
  }

  Future<void> _editCustomer(Customer customer) async {
    final Customer? updated = await Navigator.of(context).push<Customer>(
      MaterialPageRoute<Customer>(
        builder: (BuildContext context) => CustomerFormScreen(
          repository: widget.repository,
          actorId: widget.actorId,
          existingCustomer: customer,
          measurementsRepository: widget.measurementsRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => _customer = updated);
    showEniRemToast(context, message: 'Customer updated');
  }

  Future<void> _toggleArchive(Customer customer) async {
    final bool nextArchived = !customer.archived;
    if (nextArchived) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          backgroundColor: EniRemColors.surface,
          shape: RoundedRectangleBorder(borderRadius: EniRemRadii.cardBorder),
          title: const Text(
            'Archive customer?',
            style: EniRemTypography.sectionTitle,
          ),
          content: Text(
            '${customer.name} will be hidden from the active list. Past records stay safe and you can restore them anytime.',
            style: EniRemTypography.body,
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: EniRemTypography.secondaryStrong.copyWith(
                  color: EniRemColors.inkMuted,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(
                'Archive',
                style: EniRemTypography.secondaryStrong.copyWith(
                  color: EniRemColors.primary,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final Customer updated = await widget.repository.setArchived(
      customer.id,
      archived: nextArchived,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    setState(() => _customer = updated);
    showEniRemToast(
      context,
      message: nextArchived ? 'Customer archived' : 'Customer restored',
    );
  }

  Future<void> _showProfileDialog({CustomerProfile? existing}) async {
    final String? entered = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _ProfileDialog(existing: existing),
    );

    if (entered == null || !mounted) return;
    await widget.repository.saveProfile(
      id: existing?.id,
      customerId: widget.customerId,
      name: entered,
      isDefault: existing?.isDefault ?? false,
      actorId: widget.actorId,
    );
    if (!mounted) return;
    showEniRemToast(
      context,
      message: existing == null ? 'Profile added' : 'Profile updated',
    );
  }

  Future<void> _openMeasureForm(CustomerProfile profile) async {
    final MeasurementsRepository? repo = widget.measurementsRepository;
    if (repo == null) return;
    final Measurement? saved = await Navigator.of(context).push<Measurement>(
      MaterialPageRoute<Measurement>(
        builder: (BuildContext context) => MeasurementFormScreen(
          repository: repo,
          profile: profile,
          actorId: widget.actorId,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
    if (!mounted || saved == null) return;
    showEniRemToast(
      context,
      message: 'Measurement saved',
      subtitle: 'Saved for ${profile.name}.',
    );
  }

  Future<void> _openHistory(CustomerProfile profile) async {
    final MeasurementsRepository? repo = widget.measurementsRepository;
    if (repo == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => MeasurementHistoryScreen(
          repository: repo,
          profile: profile,
          actorId: widget.actorId,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Customer? customer = _customer;

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: Text(customer?.name ?? 'Customer'),
        actions: <Widget>[
          if (customer != null)
            IconButton(
              tooltip: 'Edit customer',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editCustomer(customer),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: EniRemColors.primary),
                )
              : customer == null
              ? const Padding(
                  padding: EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: Center(
                    child: EniRemEmptyState(
                      icon: Icons.person_off_outlined,
                      title: 'Customer not found',
                      message: 'This record could not be loaded.',
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.sm,
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.xl,
                  ),
                  children: <Widget>[
                    _DetailsCard(customer: customer),
                    const SizedBox(height: EniRemSpacing.lg),
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Text(
                            'Profiles',
                            style: EniRemTypography.sectionTitle,
                          ),
                        ),
                        EniRemSecondaryButton(
                          label: 'Add profile',
                          icon: Icons.add_rounded,
                          expand: false,
                          onPressed: () => _showProfileDialog(),
                        ),
                      ],
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                    StreamBuilder<List<CustomerProfile>>(
                      stream: widget.repository.watchProfiles(customer.id),
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<List<CustomerProfile>> snapshot,
                      ) {
                        final List<CustomerProfile> profiles =
                            snapshot.data ?? const <CustomerProfile>[];
                        if (profiles.isEmpty) {
                          return const EniRemCard(
                            child: Text(
                              'No profiles yet.',
                              style: EniRemTypography.secondary,
                            ),
                          );
                        }
                        return Column(
                          children: profiles
                              .map(
                                (CustomerProfile profile) => Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: EniRemSpacing.sm,
                                  ),
                                  child: EniRemCard(
                                    onTap: () =>
                                        _showProfileDialog(existing: profile),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Row(
                                          children: <Widget>[
                                            const Icon(
                                              Icons.person_outline_rounded,
                                              color: EniRemColors.inkMuted,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                profile.name,
                                                style: EniRemTypography
                                                    .bodyStrong,
                                              ),
                                            ),
                                            if (profile.isDefault)
                                              const EniRemStatusChip(
                                                label: 'Default',
                                                tone: EniRemStatusTone.primary,
                                              ),
                                          ],
                                        ),
                                        if (widget.measurementsRepository !=
                                            null) ...<Widget>[
                                          const SizedBox(
                                            height: EniRemSpacing.sm,
                                          ),
                                          Wrap(
                                            spacing: EniRemSpacing.sm,
                                            runSpacing: EniRemSpacing.sm,
                                            children: <Widget>[
                                              EniRemSecondaryButton(
                                                label: 'Measure',
                                                icon: Icons.straighten_rounded,
                                                expand: false,
                                                onPressed: () =>
                                                    _openMeasureForm(profile),
                                              ),
                                              EniRemSecondaryButton(
                                                label: 'History',
                                                icon: Icons.history_rounded,
                                                expand: false,
                                                onPressed: () =>
                                                    _openHistory(profile),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                    const SizedBox(height: EniRemSpacing.lg),
                    const Text(
                      'Orders & balance',
                      style: EniRemTypography.sectionTitle,
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                    _CustomerOrdersAndBalanceSection(
                      customer: customer,
                      customersRepository: widget.repository,
                      measurementsRepository: widget.measurementsRepository,
                      ordersRepository: widget.ordersRepository,
                      billingRepository: widget.billingRepository,
                      schedulingRepository: widget.schedulingRepository,
                      photosRepository: widget.photosRepository,
                      photoPicker: widget.photoPicker,
                      actorId: widget.actorId,
                    ),
                    const SizedBox(height: EniRemSpacing.lg),
                    EniRemSecondaryButton(
                      label: customer.archived
                          ? 'Restore customer'
                          : 'Archive customer',
                      icon: customer.archived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                      onPressed: () => _toggleArchive(customer),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({this.existing});

  final CustomerProfile? existing;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EniRemColors.surface,
      shape: RoundedRectangleBorder(borderRadius: EniRemRadii.cardBorder),
      title: Text(
        widget.existing == null ? 'Add profile' : 'Edit profile',
        style: EniRemTypography.sectionTitle,
      ),
      content: EniRemTextField(
        label: 'Profile name *',
        controller: _controller,
        hintText: 'Daughter, Mother, Sister...',
        errorText: _error,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: EniRemTypography.secondaryStrong.copyWith(
              color: EniRemColors.inkMuted,
            ),
          ),
        ),
        TextButton(
          onPressed: () {
            final String text = _controller.text.trim();
            if (text.isEmpty) {
              setState(() => _error = 'Enter a profile name.');
              return;
            }
            Navigator.of(context).pop(text);
          },
          child: Text(
            'Save',
            style: EniRemTypography.secondaryStrong.copyWith(
              color: EniRemColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(customer.name, style: EniRemTypography.sectionTitle),
              ),
              if (customer.archived)
                const EniRemStatusChip(
                  label: 'Archived',
                  tone: EniRemStatusTone.neutral,
                )
              else
                const EniRemStatusChip(
                  label: 'Active',
                  tone: EniRemStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.md),
          _InfoRow(
            icon: Icons.phone_outlined,
            label: 'Phone',
            value: customer.phone,
          ),
          if (customer.whatsapp != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.sm),
            _InfoRow(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'WhatsApp',
              value: customer.whatsapp!,
            ),
          ],
          if (customer.address != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.sm),
            _InfoRow(
              icon: Icons.location_on_outlined,
              label: 'Address',
              value: customer.address!,
            ),
          ],
          if (customer.notes != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.sm),
            _InfoRow(
              icon: Icons.notes_rounded,
              label: 'Notes',
              value: customer.notes!,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 20, color: EniRemColors.inkMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: EniRemTypography.chip.copyWith(
                  color: EniRemColors.inkMuted,
                ),
              ),
              Text(value, style: EniRemTypography.body),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerOrdersAndBalanceSection extends StatelessWidget {
  const _CustomerOrdersAndBalanceSection({
    required this.customer,
    required this.customersRepository,
    required this.actorId,
    this.measurementsRepository,
    this.ordersRepository,
    this.billingRepository,
    this.schedulingRepository,
    this.photosRepository,
    this.photoPicker,
  });

  final Customer customer;
  final CustomersRepository customersRepository;
  final String actorId;
  final MeasurementsRepository? measurementsRepository;
  final OrdersRepository? ordersRepository;
  final BillingRepository? billingRepository;
  final SchedulingRepository? schedulingRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;

  @override
  Widget build(BuildContext context) {
    final OrdersRepository? ordersRepo = ordersRepository;
    final BillingRepository? billingRepo = billingRepository;
    if (ordersRepo == null) {
      return const EniRemCard(
        child: Text(
          'No orders loaded.',
          style: EniRemTypography.secondary,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (billingRepo != null)
          StreamBuilder<int>(
            stream: billingRepo.watchCustomerBalance(customer.id),
            initialData: 0,
            builder: (BuildContext context, AsyncSnapshot<int> balSnap) {
              final int bal = balSnap.data ?? 0;
              final String label = bal < 0
                  ? 'Refund due'
                  : bal == 0
                  ? 'Settled'
                  : 'Balance due';
              final String amountText = bal < 0 ? '₹${-bal}' : '₹$bal';
              final Color color = bal < 0
                  ? EniRemColors.warning
                  : bal == 0
                  ? EniRemColors.success
                  : EniRemColors.danger;
              return Padding(
                padding: const EdgeInsets.only(bottom: EniRemSpacing.sm),
                child: EniRemCard(
                  padding: const EdgeInsets.all(EniRemSpacing.md),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        label,
                        style: EniRemTypography.bodyStrong.copyWith(color: color),
                      ),
                      Text(
                        amountText,
                        style: EniRemTypography.money.copyWith(color: color),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        StreamBuilder<List<OrderAggregate>>(
          stream: ordersRepo.watchPendingOrders(),
          builder: (
            BuildContext context,
            AsyncSnapshot<List<OrderAggregate>> pendingSnap,
          ) {
            return StreamBuilder<List<OrderAggregate>>(
              stream: ordersRepo.watchHistoryOrders(),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<OrderAggregate>> historySnap,
              ) {
                final List<OrderAggregate> all = <OrderAggregate>[
                  ...?pendingSnap.data,
                  ...?historySnap.data,
                ]
                    .where(
                      (OrderAggregate agg) => agg.order.customerId == customer.id,
                    )
                    .toList();

                if (all.isEmpty) {
                  return const EniRemCard(
                    child: Text(
                      'No orders yet for this customer.',
                      style: EniRemTypography.secondary,
                    ),
                  );
                }

                return Column(
                  children: all.map((OrderAggregate agg) {
                    final bool pending = isOrderPending(agg.items);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: EniRemSpacing.sm),
                      child: EniRemCard(
                        onTap: measurementsRepository == null
                            ? null
                            : () {
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (BuildContext context) =>
                                        OrderDetailScreen(
                                          orderId: agg.order.id,
                                          ordersRepository: ordersRepo,
                                          customersRepository:
                                              customersRepository,
                                          measurementsRepository:
                                              measurementsRepository!,
                                          schedulingRepository:
                                              schedulingRepository,
                                          billingRepository: billingRepo,
                                          photosRepository: photosRepository,
                                          photoPicker: photoPicker,
                                          actorId: actorId,
                                          initialOrder: agg,
                                          initialCustomer: customer,
                                        ),
                                  ),
                                );
                              },
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    agg.order.number,
                                    style: EniRemTypography.bodyStrong,
                                  ),
                                  Text(
                                    '${agg.items.length} '
                                    '${agg.items.length == 1 ? 'item' : 'items'}'
                                    ' · ₹${orderTotal(agg)}',
                                    style: EniRemTypography.secondary,
                                  ),
                                ],
                              ),
                            ),
                            EniRemStatusChip(
                              label: pending ? 'Pending' : 'Closed',
                              tone: pending
                                  ? EniRemStatusTone.primary
                                  : EniRemStatusTone.neutral,
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }
}
