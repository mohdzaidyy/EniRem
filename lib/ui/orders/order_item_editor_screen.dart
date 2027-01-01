import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../../modules/photos/photos.dart';
import '../../modules/scheduling/scheduling.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';

/// Editable bundle returned by [OrderItemEditorScreen].
class OrderItemDraft {
  const OrderItemDraft({required this.item, required this.purchases});

  final OrderItem item;
  final List<Purchase> purchases;
}

/// Full editor for one order item: garment, work type, profile, delivery date,
/// design notes, measurement snapshot, photos, and item-level purchases.
class OrderItemEditorScreen extends StatefulWidget {
  const OrderItemEditorScreen({
    required this.orderId,
    required this.garments,
    required this.profiles,
    required this.measurementsRepository,
    required this.actorId,
    this.schedulingRepository,
    this.photosRepository,
    this.photoPicker,
    this.existing,
    this.today,
    super.key,
  });

  final String orderId;
  final List<Garment> garments;
  final List<CustomerProfile> profiles;
  final MeasurementsRepository measurementsRepository;
  final String actorId;
  final SchedulingRepository? schedulingRepository;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final OrderItemDraft? existing;
  final DateTime? today;

  @override
  State<OrderItemEditorScreen> createState() => _OrderItemEditorScreenState();
}

class _OrderItemEditorScreenState extends State<OrderItemEditorScreen> {
  late final String _itemId =
      widget.existing?.item.id ??
      'item-${DateTime.now().toUtc().microsecondsSinceEpoch}';

  Garment? _selectedGarment;
  CustomerProfile? _selectedProfile;
  late WorkType _workType = widget.existing?.item.workType ?? WorkType.fresh;
  late DateTime _deliveryDate;
  late final TextEditingController _priceController;
  late final TextEditingController _fabricController;
  late final TextEditingController _defectsController;
  late final TextEditingController _trimsController;
  late final TextEditingController _embellishmentsController;
  late final TextEditingController _styleController;

  MeasurementSnapshot? _snapshot;
  DateCheckResult? _dateCheck;
  bool _checkingDate = false;
  final List<ItemPhotoRef> _photoRefs = <ItemPhotoRef>[];
  final List<Purchase> _purchases = <Purchase>[];
  late final PhotoPicker _photoPicker =
      widget.photoPicker ?? ImagePickerPhotoPicker();

  String? _error;

  DateTime get _todayDateOnly {
    final DateTime base = (widget.today ?? DateTime.now()).toLocal();
    return DateTime(base.year, base.month, base.day);
  }

  @override
  void initState() {
    super.initState();
    final OrderItem? item = widget.existing?.item;

    if (item != null) {
      for (final Garment g in widget.garments) {
        if (g.id == item.garmentId) {
          _selectedGarment = g;
          break;
        }
      }
      for (final CustomerProfile p in widget.profiles) {
        if (p.id == item.profileId) {
          _selectedProfile = p;
          break;
        }
      }
      _snapshot = item.measurementSnapshot;
      _photoRefs.addAll(item.photos);
      _purchases.addAll(widget.existing!.purchases);
      _deliveryDate = item.deliveryDate.toLocal();
    } else {
      _selectedGarment = widget.garments.isNotEmpty
          ? widget.garments.first
          : null;
      _selectedProfile = widget.profiles.isNotEmpty
          ? widget.profiles.first
          : null;
      _deliveryDate = _todayDateOnly.add(const Duration(days: 3));
    }

    final int initialPrice =
        item?.price ?? (_selectedGarment?.defaultPriceFor(_workType) ?? 0);
    _priceController = TextEditingController(
      text: initialPrice > 0 ? initialPrice.toString() : '',
    );
    _fabricController = TextEditingController(text: item?.fabricNotes ?? '');
    _defectsController = TextEditingController(text: item?.defects ?? '');
    _trimsController = TextEditingController(text: item?.trims ?? '');
    _embellishmentsController = TextEditingController(
      text: item?.embellishments ?? '',
    );
    _styleController = TextEditingController(text: item?.styleNotes ?? '');

    if (item == null) {
      _refreshSnapshot();
    }
    unawaited(_refreshDateCheck());
  }

  @override
  void dispose() {
    _priceController.dispose();
    _fabricController.dispose();
    _defectsController.dispose();
    _trimsController.dispose();
    _embellishmentsController.dispose();
    _styleController.dispose();
    super.dispose();
  }

  Future<void> _refreshSnapshot() async {
    final CustomerProfile? profile = _selectedProfile;
    final Garment? garment = _selectedGarment;
    if (profile == null || garment == null) return;

    final String? templateId = garment.templateIds.isNotEmpty
        ? garment.templateIds.first
        : null;
    if (templateId == null) {
      if (mounted) setState(() => _snapshot = null);
      return;
    }

    final Measurement? latest = await widget.measurementsRepository.latest(
      profileId: profile.id,
      templateId: templateId,
    );
    if (!mounted) return;
    setState(() {
      _snapshot = latest == null
          ? null
          : buildMeasurementSnapshot(
              values: latest.values,
              sourceMeasurementId: latest.id,
              templateId: latest.templateId,
              date: latest.date,
              note: latest.note,
              sampleGarmentGiven: latest.sampleGarmentGiven,
            );
    });
  }

  int get _additionalSuits {
    final Garment? g = _selectedGarment;
    if (g == null || !g.countsAsSuit || _workType != WorkType.fresh) {
      return 0;
    }
    final OrderItem? existing = widget.existing?.item;
    if (existing != null &&
        formatDateKey(existing.deliveryDate) == formatDateKey(_deliveryDate) &&
        countsTowardSuitLimit(existing)) {
      return 0;
    }
    return 1;
  }

  Future<void> _refreshDateCheck() async {
    final SchedulingRepository? repo = widget.schedulingRepository;
    if (repo == null) return;
    setState(() => _checkingDate = true);
    final DateCheckResult result = await repo.checkDeliveryDate(
      date: _deliveryDate,
      additionalSuits: _additionalSuits,
      isNewItem: widget.existing == null,
      today: _todayDateOnly,
    );
    if (!mounted) return;
    setState(() {
      _dateCheck = result;
      _checkingDate = false;
    });
  }

  void _onGarmentSelected(Garment garment) {
    setState(() {
      _selectedGarment = garment;
      _priceController.text = garment.defaultPriceFor(_workType).toString();
    });
    _refreshSnapshot();
    unawaited(_refreshDateCheck());
  }

  void _onWorkTypeChanged(WorkType type) {
    setState(() {
      _workType = type;
      if (_selectedGarment != null) {
        _priceController.text = _selectedGarment!
            .defaultPriceFor(type)
            .toString();
      }
    });
    unawaited(_refreshDateCheck());
  }

  Future<void> _pickDate() async {
    final DateTime minDate = _todayDateOnly;
    final DateTime initial = _deliveryDate.isBefore(minDate)
        ? minDate
        : _deliveryDate;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: minDate.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() => _deliveryDate = picked);
    unawaited(_refreshDateCheck());
  }

  Future<void> _addPhoto(PhotoCaptureSource source) async {
    final PhotosRepository? photosRepo = widget.photosRepository;
    if (photosRepo == null) return;

    final PickedPhoto? picked = await _photoPicker.pick(source);
    if (picked == null || !mounted) return;

    final PhotoRecord record = await photosRepo.add(
      ownerId: _itemId,
      type: PhotoType.fabric,
      bytes: picked.bytes,
      actorId: widget.actorId,
      fileExtension: picked.fileExtension,
      contentType: picked.contentType,
    );
    if (!mounted) return;
    setState(() {
      _photoRefs.add(ItemPhotoRef(photoId: record.id, type: record.type.name));
    });
  }

  Future<void> _addPurchase() async {
    final Purchase? created = await showDialog<Purchase>(
      context: context,
      builder: (BuildContext context) =>
          _AddPurchaseDialog(itemId: _itemId, actorId: widget.actorId),
    );
    if (created == null || !mounted) return;
    setState(() => _purchases.add(created));
  }

  void _saveItem() {
    final Garment? garment = _selectedGarment;
    final CustomerProfile? profile = _selectedProfile;
    final int? price = int.tryParse(_priceController.text.trim());

    if (garment == null) {
      setState(() => _error = 'Select a garment.');
      return;
    }
    if (profile == null) {
      setState(() => _error = 'Select a profile.');
      return;
    }
    if (price == null || price < 0) {
      setState(() => _error = 'Enter a valid price in whole rupees.');
      return;
    }
    if (_dateCheck != null && !_dateCheck!.canSave) {
      setState(
        () => _error = _dateCheck!.warnings.isNotEmpty
            ? _dateCheck!.warnings.first
            : 'Pick today or a future delivery date.',
      );
      return;
    }

    final DateTime now = DateTime.now().toUtc();
    final OrderItem item = OrderItem(
      id: _itemId,
      orderId: widget.orderId,
      garmentId: garment.id,
      garmentName: garment.name,
      profileId: profile.id,
      workType: _workType,
      price: price,
      deliveryDate: DateTime(
        _deliveryDate.year,
        _deliveryDate.month,
        _deliveryDate.day,
      ).toUtc(),
      status: widget.existing?.item.status ?? OrderItemStatus.booked,
      countsAsSuit: garment.countsAsSuit,
      fabricNotes: _trimOrNull(_fabricController.text),
      defects: _trimOrNull(_defectsController.text),
      trims: _trimOrNull(_trimsController.text),
      embellishments: _trimOrNull(_embellishmentsController.text),
      styleNotes: _trimOrNull(_styleController.text),
      photos: List<ItemPhotoRef>.unmodifiable(_photoRefs),
      measurementSnapshot: _snapshot,
      createdAt: widget.existing?.item.createdAt ?? now,
      createdBy: widget.existing?.item.createdBy ?? widget.actorId,
      updatedAt: now,
    );

    Navigator.of(context).pop(
      OrderItemDraft(
        item: item,
        purchases: List<Purchase>.unmodifiable(_purchases),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Add item' : 'Edit item'),
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: Column(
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
                    // Garment + work type + profile + price + date
                    EniRemCard(
                      padding: const EdgeInsets.all(EniRemSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Text('Garment', style: EniRemTypography.label),
                          const SizedBox(height: EniRemSpacing.sm),
                          if (widget.garments.isEmpty)
                            const Text(
                              'No garments yet. Add one in More > Garments & prices.',
                              style: EniRemTypography.secondary,
                            )
                          else
                            Wrap(
                              spacing: EniRemSpacing.sm,
                              runSpacing: EniRemSpacing.xs,
                              children: widget.garments.map((Garment g) {
                                return EniRemFilterChip(
                                  label: g.name,
                                  selected: _selectedGarment?.id == g.id,
                                  onTap: () => _onGarmentSelected(g),
                                );
                              }).toList(),
                            ),
                          const SizedBox(height: EniRemSpacing.md),
                          const Text(
                            'Work type',
                            style: EniRemTypography.label,
                          ),
                          const SizedBox(height: EniRemSpacing.sm),
                          EniRemSegmentedControl<WorkType>(
                            segments: const <(WorkType, String)>[
                              (WorkType.fresh, 'Fresh'),
                              (WorkType.alteration, 'Alteration'),
                            ],
                            selected: _workType,
                            onChanged: _onWorkTypeChanged,
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          const Text('Profile', style: EniRemTypography.label),
                          const SizedBox(height: EniRemSpacing.sm),
                          Wrap(
                            spacing: EniRemSpacing.sm,
                            runSpacing: EniRemSpacing.xs,
                            children: widget.profiles.map((CustomerProfile p) {
                              return EniRemFilterChip(
                                label: p.name,
                                selected: _selectedProfile?.id == p.id,
                                onTap: () {
                                  setState(() => _selectedProfile = p);
                                  _refreshSnapshot();
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Price (₹) *',
                            controller: _priceController,
                            hintText: '1500',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          const Text(
                            'Delivery date *',
                            style: EniRemTypography.label,
                          ),
                          const SizedBox(height: EniRemSpacing.sm),
                          EniRemSecondaryButton(
                            label: _formatShortDate(_deliveryDate),
                            icon: Icons.event_outlined,
                            onPressed: _pickDate,
                          ),
                          if (_dateCheck != null || _checkingDate) ...<Widget>[
                            const SizedBox(height: EniRemSpacing.sm),
                            _DeliveryDateLoadPanel(
                              check: _dateCheck,
                              loading: _checkingDate,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    // Snapshot preview
                    if (_snapshot != null && _snapshot!.values.isNotEmpty) ...<Widget>[
                      EniRemCard(
                        padding: const EdgeInsets.all(EniRemSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Copied measurements',
                              style: EniRemTypography.sectionTitle,
                            ),
                            const SizedBox(height: EniRemSpacing.xs),
                            const Text(
                              'Saved as a snapshot. Future re-measures will not change this item.',
                              style: EniRemTypography.secondary,
                            ),
                            const SizedBox(height: EniRemSpacing.sm),
                            Wrap(
                              spacing: EniRemSpacing.md,
                              runSpacing: EniRemSpacing.xs,
                              children: _snapshot!.values.entries
                                  .map(
                                    (MapEntry<String, String> e) => Text(
                                      '${e.key}: ${e.value}',
                                      style: EniRemTypography.secondaryStrong,
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: EniRemSpacing.md),
                    ],
                    // Design details
                    EniRemCard(
                      padding: const EdgeInsets.all(EniRemSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Text(
                            'Design details',
                            style: EniRemTypography.sectionTitle,
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Fabric notes',
                            controller: _fabricController,
                            hintText: 'Color, material, length...',
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Defects',
                            controller: _defectsController,
                            hintText: 'Marks, tears, pulls (if any)',
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Trims / lace',
                            controller: _trimsController,
                            hintText: 'Piping, buttons, lace...',
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Embellishments',
                            controller: _embellishmentsController,
                            hintText: 'Embroidery, tassels...',
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          EniRemTextField(
                            label: 'Style notes',
                            controller: _styleController,
                            hintText: 'Neck shape, sleeve style...',
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: EniRemSpacing.md),
                    // Photos
                    if (widget.photosRepository != null) ...<Widget>[
                      StreamBuilder<List<PhotoRecord>>(
                        stream: widget.photosRepository!.watchFor(_itemId),
                        builder: (
                          BuildContext context,
                          AsyncSnapshot<List<PhotoRecord>> snapshot,
                        ) {
                          return PhotoAttachmentsSection(
                            title: 'Item photos',
                            subtitle:
                                'Add fabric, defect, or inspiration photos.',
                            photosRepository: widget.photosRepository!,
                            photos: snapshot.data ?? const <PhotoRecord>[],
                            photoPicker: _photoPicker,
                            onAddFromSource: _addPhoto,
                            onRetryUpload: widget.photosRepository!.retryFailed,
                          );
                        },
                      ),
                      const SizedBox(height: EniRemSpacing.md),
                    ],
                    // Purchases
                    EniRemCard(
                      padding: const EdgeInsets.all(EniRemSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Expanded(
                                child: Text(
                                  'Purchases',
                                  style: EniRemTypography.sectionTitle,
                                ),
                              ),
                              EniRemSecondaryButton(
                                label: 'Add',
                                icon: Icons.add_rounded,
                                expand: false,
                                onPressed: _addPurchase,
                              ),
                            ],
                          ),
                          const SizedBox(height: EniRemSpacing.xs),
                          if (_purchases.isEmpty)
                            const Text(
                              'No lace, lining, or buttons to buy.',
                              style: EniRemTypography.secondary,
                            )
                          else
                            ..._purchases.map(
                              (Purchase p) => Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        p.quantity != null
                                            ? '${p.name} (${p.quantity})'
                                            : p.name,
                                        style: EniRemTypography.body,
                                      ),
                                    ),
                                    Text(
                                      '₹${p.amountCharged}',
                                      style: EniRemTypography.secondaryStrong,
                                    ),
                                    IconButton(
                                      tooltip: 'Remove purchase',
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                      ),
                                      onPressed: () =>
                                          setState(() => _purchases.remove(p)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: EniRemSpacing.md),
                      EniRemToastBanner(
                        message: 'Check details',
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
                  border: Border(top: BorderSide(color: EniRemColors.line)),
                ),
                padding: const EdgeInsets.all(EniRemSpacing.md),
                child: EniRemPrimaryButton(
                  label: widget.existing == null ? 'Add to order' : 'Save item',
                  onPressed: _saveItem,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddPurchaseDialog extends StatefulWidget {
  const _AddPurchaseDialog({required this.itemId, required this.actorId});

  final String itemId;
  final String actorId;

  @override
  State<_AddPurchaseDialog> createState() => _AddPurchaseDialogState();
}

class _AddPurchaseDialogState extends State<_AddPurchaseDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _qtyController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _qtyController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter an item name (e.g. Lace).');
      return;
    }
    final int amount = int.tryParse(_amountController.text.trim()) ?? 0;
    final DateTime now = DateTime.now().toUtc();
    final Purchase purchase = Purchase(
      id: 'pur-${now.microsecondsSinceEpoch}',
      itemId: widget.itemId,
      name: name,
      quantity: _trimOrNull(_qtyController.text),
      amountCharged: amount,
      bought: false,
      createdAt: now,
      createdBy: widget.actorId,
      updatedAt: now,
    );
    Navigator.of(context).pop(purchase);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: EniRemColors.surface,
      shape: RoundedRectangleBorder(borderRadius: EniRemRadii.cardBorder),
      title: const Text('Add purchase', style: EniRemTypography.sectionTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EniRemTextField(
              label: 'Item *',
              controller: _nameController,
              hintText: 'Lace, lining, buttons...',
              errorText: _error,
            ),
            const SizedBox(height: EniRemSpacing.md),
            EniRemTextField(
              label: 'Quantity',
              controller: _qtyController,
              hintText: 'e.g. 2m, 1 packet',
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
                labelText: 'Amount charged (₹)',
                prefixText: '₹ ',
                filled: true,
                fillColor: EniRemColors.surface,
                border: OutlineInputBorder(
                  borderRadius: EniRemRadii.inputBorder,
                  borderSide: const BorderSide(color: EniRemColors.control),
                ),
              ),
            ),
          ],
        ),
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
          onPressed: _save,
          child: Text(
            'Add',
            style: EniRemTypography.secondaryStrong.copyWith(
              color: EniRemColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

String? _trimOrNull(String raw) {
  final String t = raw.trim();
  return t.isEmpty ? null : t;
}

class _DeliveryDateLoadPanel extends StatelessWidget {
  const _DeliveryDateLoadPanel({required this.check, required this.loading});

  final DateCheckResult? check;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final DateCheckResult? result = check;
    if (result == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Text('Checking date load...', style: EniRemTypography.secondary),
      );
    }

    final DayLoad load = result.load;
    final bool hasBlockedError = !result.canSave;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(EniRemSpacing.sm),
      decoration: BoxDecoration(
        color: EniRemColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: EniRemColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${load.orderCount} ${load.orderCount == 1 ? 'order' : 'orders'}'
                  ' · ${load.itemCount} ${load.itemCount == 1 ? 'item' : 'items'}'
                  ' · ${load.suitCount}/${load.dailySuitLimit} suits due',
                  style: EniRemTypography.bodyStrong.copyWith(
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (load.items.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            ...load.items.take(4).map((OrderItem existing) {
              return Text(
                '• ${existing.garmentName} · ${existing.workType.label}'
                '${countsTowardSuitLimit(existing) ? ' (Suit)' : ''}',
                style: EniRemTypography.secondary,
              );
            }),
            if (load.items.length > 4)
              Text(
                '+ ${load.items.length - 4} more item(s)',
                style: EniRemTypography.secondary,
              ),
          ],
          for (final String warning in result.warnings) ...<Widget>[
            const SizedBox(height: EniRemSpacing.xs),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: EniRemSpacing.sm,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: hasBlockedError
                    ? EniRemColors.dangerBg
                    : EniRemColors.warningBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    hasBlockedError
                        ? Icons.error_outline_rounded
                        : Icons.warning_amber_rounded,
                    size: 18,
                    color: hasBlockedError
                        ? EniRemColors.danger
                        : EniRemColors.warning,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warning,
                      style: EniRemTypography.secondary.copyWith(
                        color: hasBlockedError
                            ? EniRemColors.danger
                            : EniRemColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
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
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
