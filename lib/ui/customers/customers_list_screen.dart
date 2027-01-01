import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/billing/billing.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'customer_detail_screen.dart';
import 'customer_form_screen.dart';

/// Customer directory with name/phone search, archive filter, and add button.
class CustomersListScreen extends StatefulWidget {
  const CustomersListScreen({
    required this.repository,
    required this.actorId,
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
  final MeasurementsRepository? measurementsRepository;
  final OrdersRepository? ordersRepository;
  final BillingRepository? billingRepository;
  final SchedulingRepository? schedulingRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;

  @override
  State<CustomersListScreen> createState() => _CustomersListScreenState();
}

class _CustomersListScreenState extends State<CustomersListScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _showArchived = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openAddCustomer() async {
    final Customer? created = await Navigator.of(context).push<Customer>(
      MaterialPageRoute<Customer>(
        builder: (BuildContext context) => CustomerFormScreen(
          repository: widget.repository,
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
    await _openDetail(created);
  }

  Future<void> _openDetail(Customer customer) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CustomerDetailScreen(
          repository: widget.repository,
          actorId: widget.actorId,
          customerId: customer.id,
          initialCustomer: customer,
          measurementsRepository: widget.measurementsRepository,
          ordersRepository: widget.ordersRepository,
          billingRepository: widget.billingRepository,
          schedulingRepository: widget.schedulingRepository,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
        ),
      ),
    );
  }

  List<Customer> _filterLocal(List<Customer> customers) {
    final String query = _searchController.text.trim().toLowerCase();
    final String digits = normalizePhone(_searchController.text);
    if (query.isEmpty) return customers;
    return customers.where((Customer c) {
      final bool byName = c.name.toLowerCase().contains(query);
      final bool byRaw = c.phone.toLowerCase().contains(query);
      final bool byDigits =
          digits.isNotEmpty && c.phoneNormalized.contains(digits);
      return byName || byRaw || byDigits;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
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
          child: Row(
            children: <Widget>[
              const Expanded(
                child: Text('Customers', style: EniRemTypography.screenTitle),
              ),
              const SizedBox(width: EniRemSpacing.sm),
              EniRemPrimaryButton(
                label: 'Add',
                icon: Icons.person_add_alt_1_rounded,
                expand: false,
                onPressed: _openAddCustomer,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: EniRemSpacing.screenPadding,
          ),
          child: EniRemSearchField(
            hintText: 'Search name or phone',
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            onClear: () {
              _searchController.clear();
              setState(() {});
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            EniRemSpacing.screenPadding,
            EniRemSpacing.sm,
            EniRemSpacing.screenPadding,
            EniRemSpacing.sm,
          ),
          child: Wrap(
            spacing: EniRemSpacing.sm,
            children: <Widget>[
              EniRemFilterChip(
                label: 'Active',
                selected: !_showArchived,
                onTap: () => setState(() => _showArchived = false),
              ),
              EniRemFilterChip(
                label: 'Include archived',
                selected: _showArchived,
                onTap: () => setState(() => _showArchived = true),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Customer>>(
            stream: widget.repository.watchCustomers(
              includeArchived: _showArchived,
            ),
            builder: (
              BuildContext context,
              AsyncSnapshot<List<Customer>> snapshot,
            ) {
              if (snapshot.hasError) {
                return const Padding(
                  padding: EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: Center(
                    child: EniRemToastBanner(
                      isError: true,
                      message: 'Could not load customers',
                      subtitle: 'Check your connection or try again.',
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: EniRemColors.primary,
                  ),
                );
              }

              final List<Customer> all = snapshot.data!;
              final List<Customer> visible = _filterLocal(all);

              if (visible.isEmpty) {
                final bool isSearching =
                    _searchController.text.trim().isNotEmpty;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: EniRemEmptyState(
                    icon: isSearching
                        ? Icons.search_off_rounded
                        : Icons.people_outline_rounded,
                    title: isSearching
                        ? 'No matching customers'
                        : 'No customers yet',
                    message: isSearching
                        ? 'Try a different name or phone number.'
                        : 'Add your first customer to save profiles and measurements.',
                    actionLabel: isSearching ? null : 'New customer',
                    onAction: isSearching ? null : _openAddCustomer,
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
                itemCount: visible.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: EniRemSpacing.sm),
                itemBuilder: (BuildContext context, int index) {
                  final Customer customer = visible[index];
                  return _CustomerListTile(
                    customer: customer,
                    onTap: () => _openDetail(customer),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CustomerListTile extends StatelessWidget {
  const _CustomerListTile({required this.customer, required this.onTap});

  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return EniRemCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: EniRemColors.apricotSoft,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              customer.name.isNotEmpty
                  ? customer.name.substring(0, 1).toUpperCase()
                  : '?',
              style: EniRemTypography.sectionTitle.copyWith(
                color: EniRemColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(customer.name, style: EniRemTypography.bodyStrong),
                const SizedBox(height: 2),
                Text(customer.phone, style: EniRemTypography.secondary),
              ],
            ),
          ),
          if (customer.archived) ...<Widget>[
            const SizedBox(width: EniRemSpacing.sm),
            const EniRemStatusChip(
              label: 'Archived',
              tone: EniRemStatusTone.neutral,
            ),
          ] else
            const Icon(
              Icons.chevron_right_rounded,
              color: EniRemColors.inkMuted,
            ),
        ],
      ),
    );
  }
}
