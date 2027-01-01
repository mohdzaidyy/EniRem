import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'order_item_editor_screen.dart';

/// Creates a new multi-item order or edits an existing [OrderAggregate].
class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({
    required this.ordersRepository,
    required this.customersRepository,
    required this.measurementsRepository,
    required this.actorId,
    this.schedulingRepository,
    this.photosRepository,
    this.photoPicker,
    this.existing,
    this.initialCustomer,
    super.key,
  });

  final OrdersRepository ordersRepository;
  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final SchedulingRepository? schedulingRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final OrderAggregate? existing;
  final Customer? initialCustomer;

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  late final String _orderId =
      widget.existing?.order.id ??
      'ord-${DateTime.now().toUtc().microsecondsSinceEpoch}';
  late final String _orderNumber =
      widget.existing?.order.number ??
      widget.ordersRepository.nextOrderNumber(actorId: widget.actorId);

  List<Customer> _customers = const <Customer>[];
  List<Garment> _garments = const <Garment>[];
  List<CustomerProfile> _profiles = const <CustomerProfile>[];
  Customer? _selectedCustomer;

  final List<OrderItemDraft> _drafts = <OrderItemDraft>[];
  final List<ExtraCharge> _extraCharges = <ExtraCharge>[];
  late final TextEditingController _discountController = TextEditingController(
    text: (widget.existing?.order.discount ?? 0) > 0
        ? widget.existing!.order.discount.toString()
        : '',
  );

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _extraCharges.addAll(widget.existing!.order.extraCharges);
      for (final OrderItem item in widget.existing!.items) {
        _drafts.add(
          OrderItemDraft(
            item: item,
            purchases: widget.existing!.purchasesForItem(item.id),
          ),
        );
      }
    }
    _loadData();
  }

  @override
  void dispose() {
    _discountController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final List<Customer> customers = await widget.customersRepository.search('');
    final List<Garment> garments = await widget.ordersRepository.listGarments();
    Customer? initial = widget.initialCustomer;
    if (initial == null && widget.existing != null) {
      for (final Customer c in customers) {
        if (c.id == widget.existing!.order.customerId) {
          initial = c;
          break;
        }
      }
    }
    initial ??= customers.isNotEmpty ? customers.first : null;

    List<CustomerProfile> profiles = const <CustomerProfile>[];
    if (initial != null) {
      profiles = await widget.customersRepository.listProfiles(initial.id);
    }

    if (!mounted) return;
    setState(() {
      _customers = customers;
      _garments = garments;
      _selectedCustomer = initial;
      _profiles = profiles;
      _loading = false;
    });
  }

  Future<void> _selectCustomer(Customer customer) async {
    final List<CustomerProfile> profiles = await widget.customersRepository
        .listProfiles(customer.id);
    if (!mounted) return;
    setState(() {
      _selectedCustomer = customer;
      _profiles = profiles;
    });
  }

  int get _discount => int.tryParse(_discountController.text.trim()) ?? 0;

  int get _estimatedTotal {
    int sum = 0;
    for (final OrderItemDraft draft in _drafts) {
      if (draft.item.status == OrderItemStatus.cancelled) continue;
      sum += draft.item.price;
      for (final Purchase p in draft.purchases) {
        sum += p.amountCharged;
      }
    }
    for (final ExtraCharge charge in _extraCharges) {
      sum += charge.amount;
    }
    return sum - _discount;
  }

  Future<void> _openItemEditor({int? editIndex}) async {
    if (_selectedCustomer == null) {
      setState(() => _error = 'Choose a customer before adding items.');
      return;
    }
    if (_profiles.isEmpty) {
      setState(() => _error = 'This customer has no profiles yet.');
      return;
    }

    final OrderItemDraft? result = await Navigator.of(context)
        .push<OrderItemDraft>(
          MaterialPageRoute<OrderItemDraft>(
            builder: (BuildContext context) => OrderItemEditorScreen(
              orderId: _orderId,
              garments: _garments,
              profiles: _profiles,
              measurementsRepository: widget.measurementsRepository,
              actorId: widget.actorId,
              schedulingRepository: widget.schedulingRepository,
              photosRepository: widget.photosRepository,
              photoPicker: widget.photoPicker,
              existing: editIndex == null ? null : _drafts[editIndex],
            ),
          ),
        );
    if (result == null || !mounted) return;
    setState(() {
      _error = null;
      if (editIndex == null) {
        _drafts.add(result);
      } else {
        _drafts[editIndex] = result;
      }
    });
  }

  Future<void> _addExtraCharge() async {
    final ExtraCharge? charge = await showDialog<ExtraCharge>(
      context: context,
      builder: (BuildContext context) => const _ExtraChargeDialog(),
    );
    if (charge == null || !mounted) return;
    setState(() => _extraCharges.add(charge));
  }

  Future<void> _saveOrder() async {
    if (_saving) return;
    final Customer? customer = _selectedCustomer;
    if (customer == null) {
      setState(() => _error = 'Select a customer.');
      return;
    }
    if (_drafts.isEmpty) {
      setState(() => _error = 'Add at least one item.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final DateTime now = DateTime.now().toUtc();
    final Order order = Order(
      id: _orderId,
      number: _orderNumber,
      customerId: customer.id,
      orderDate: widget.existing?.order.orderDate ?? now,
      discount: _discount,
      extraCharges: List<ExtraCharge>.unmodifiable(_extraCharges),
      createdAt: widget.existing?.order.createdAt ?? now,
      createdBy: widget.existing?.order.createdBy ?? widget.actorId,
      updatedAt: now,
    );

    final List<OrderItem> items = _drafts
        .map((OrderItemDraft d) => d.item)
        .toList();
    final List<Purchase> purchases = _drafts
        .expand((OrderItemDraft d) => d.purchases)
        .toList();

    try {
      final OrderAggregate saved = await widget.ordersRepository.saveOrder(
        order: order,
        items: items,
        purchases: purchases,
        actorId: widget.actorId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on OrderValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: Text(
          widget.existing == null
              ? 'New order · $_orderNumber'
              : 'Edit $_orderNumber',
        ),
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: EniRemColors.primary),
                )
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          EniRemSpacing.screenPadding,
                          EniRemSpacing.xs,
                          EniRemSpacing.screenPadding,
                          EniRemSpacing.lg,
                        ),
                        children: <Widget>[
                          // Customer selector
                          EniRemCard(
                            padding: const EdgeInsets.all(EniRemSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                const Text(
                                  'Customer',
                                  style: EniRemTypography.sectionTitle,
                                ),
                                const SizedBox(height: EniRemSpacing.sm),
                                if (_customers.isEmpty)
                                  const Text(
                                    'No customers yet. Add one in the Customers tab first.',
                                    style: EniRemTypography.secondary,
                                  )
                                else
                                  Wrap(
                                    spacing: EniRemSpacing.sm,
                                    runSpacing: EniRemSpacing.xs,
                                    children: _customers.map((Customer c) {
                                      return EniRemFilterChip(
                                        label: c.name,
                                        selected: _selectedCustomer?.id == c.id,
                                        onTap: () => _selectCustomer(c),
                                      );
                                    }).toList(),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          // Items section
                          Row(
                            children: <Widget>[
                              const Expanded(
                                child: Text(
                                  'Items',
                                  style: EniRemTypography.sectionTitle,
                                ),
                              ),
                              EniRemSecondaryButton(
                                label: 'Add item',
                                icon: Icons.add_rounded,
                                expand: false,
                                onPressed: () => _openItemEditor(),
                              ),
                            ],
                          ),
                          const SizedBox(height: EniRemSpacing.sm),
                          if (_drafts.isEmpty)
                            const EniRemCard(
                              child: Text(
                                'No items added yet. Tap Add item to add garments with separate delivery dates.',
                                style: EniRemTypography.secondary,
                              ),
                            )
                          else
                            ...List<Widget>.generate(_drafts.length, (int i) {
                              final OrderItemDraft draft = _drafts[i];
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: EniRemSpacing.sm,
                                ),
                                child: EniRemCard(
                                  onTap: () => _openItemEditor(editIndex: i),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              '${draft.item.garmentName} · ${draft.item.workType.label}',
                                              style:
                                                  EniRemTypography.bodyStrong,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Due ${_formatDate(draft.item.deliveryDate)}'
                                              '${draft.purchases.isNotEmpty ? ' · ${draft.purchases.length} purchase(s)' : ''}',
                                              style: EniRemTypography.secondary,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '₹${draft.item.price}',
                                        style: EniRemTypography.money,
                                      ),
                                      IconButton(
                                        tooltip: 'Remove item',
                                        icon: const Icon(Icons.close_rounded),
                                        onPressed: () =>
                                            setState(() => _drafts.removeAt(i)),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          const SizedBox(height: EniRemSpacing.md),
                          // Bill summary
                          EniRemCard(
                            padding: const EdgeInsets.all(EniRemSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const Expanded(
                                      child: Text(
                                        'Bill',
                                        style: EniRemTypography.sectionTitle,
                                      ),
                                    ),
                                    EniRemSecondaryButton(
                                      label: 'Extra charge',
                                      icon: Icons.add_rounded,
                                      expand: false,
                                      onPressed: _addExtraCharge,
                                    ),
                                  ],
                                ),
                                if (_extraCharges.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: EniRemSpacing.sm),
                                  ..._extraCharges.map(
                                    (ExtraCharge c) => Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Text(
                                            c.label,
                                            style: EniRemTypography.body,
                                          ),
                                        ),
                                        Text(
                                          '₹${c.amount}',
                                          style:
                                              EniRemTypography.secondaryStrong,
                                        ),
                                        IconButton(
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                          ),
                                          onPressed: () => setState(
                                            () => _extraCharges.remove(c),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: EniRemSpacing.md),
                                TextField(
                                  controller: _discountController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: <TextInputFormatter>[
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  onChanged: (_) => setState(() {}),
                                  style: EniRemTypography.money,
                                  decoration: InputDecoration(
                                    labelText: 'Discount (₹)',
                                    prefixText: '₹ ',
                                    filled: true,
                                    fillColor: EniRemColors.surface,
                                    border: OutlineInputBorder(
                                      borderRadius: EniRemRadii.inputBorder,
                                      borderSide: const BorderSide(
                                        color: EniRemColors.control,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: EniRemSpacing.md),
                                const Divider(),
                                const SizedBox(height: EniRemSpacing.sm),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    const Text(
                                      'Total',
                                      style: EniRemTypography.sectionTitle,
                                    ),
                                    Text(
                                      '₹$_estimatedTotal',
                                      style: EniRemTypography.money,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (_error != null) ...<Widget>[
                            const SizedBox(height: EniRemSpacing.md),
                            EniRemToastBanner(
                              message: 'Could not save order',
                              subtitle: _error,
                              isError: true,
                              onDismiss: () => setState(() => _error = null),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      decoration: const BoxDecoration(
                        color: EniRemColors.surface,
                        border: Border(
                          top: BorderSide(color: EniRemColors.line),
                        ),
                      ),
                      padding: const EdgeInsets.all(EniRemSpacing.md),
                      child: EniRemPrimaryButton(
                        label: widget.existing == null
                            ? 'Confirm order'
                            : 'Save changes',
                        isLoading: _saving,
                        onPressed: _saveOrder,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ExtraChargeDialog extends StatefulWidget {
  const _ExtraChargeDialog();

  @override
  State<_ExtraChargeDialog> createState() => _ExtraChargeDialogState();
}

class _ExtraChargeDialogState extends State<_ExtraChargeDialog> {
  final TextEditingController _labelController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  @override
  void dispose() {
    _labelController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EniRemColors.surface,
      shape: RoundedRectangleBorder(borderRadius: EniRemRadii.cardBorder),
      title: const Text('Extra charge', style: EniRemTypography.sectionTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          EniRemTextField(
            label: 'Label *',
            controller: _labelController,
            hintText: 'Rush fee, cancellation...',
          ),
          const SizedBox(height: EniRemSpacing.md),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            style: EniRemTypography.money,
            decoration: InputDecoration(
              labelText: 'Amount (₹)',
              prefixText: '₹ ',
              border: OutlineInputBorder(
                borderRadius: EniRemRadii.inputBorder,
                borderSide: const BorderSide(color: EniRemColors.control),
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final String label = _labelController.text.trim();
            final int amount = int.tryParse(_amountController.text.trim()) ?? 0;
            if (label.isEmpty) return;
            Navigator.of(context).pop(
              ExtraCharge(label: label, amount: amount),
            );
          },
          child: const Text('Add'),
        ),
      ],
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
