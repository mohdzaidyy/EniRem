import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/orders/orders.dart';
import '../shared/shared.dart';

/// Settings screen to add, edit, and deactivate garments and default prices.
///
/// Price-list changes never alter existing orders.
class GarmentsSettingsScreen extends StatefulWidget {
  const GarmentsSettingsScreen({
    required this.ordersRepository,
    required this.measurementsRepository,
    required this.actorId,
    super.key,
  });

  final OrdersRepository ordersRepository;
  final MeasurementsRepository measurementsRepository;
  final String actorId;

  @override
  State<GarmentsSettingsScreen> createState() => _GarmentsSettingsScreenState();
}

class _GarmentsSettingsScreenState extends State<GarmentsSettingsScreen> {
  bool _includeInactive = false;
  List<MeasurementTemplate> _templates = const <MeasurementTemplate>[];

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    await widget.measurementsRepository.seedDefaultTemplatesIfEmpty(
      actorId: widget.actorId,
    );
    final List<MeasurementTemplate> list =
        await widget.measurementsRepository.listTemplates();
    if (!mounted) return;
    setState(() => _templates = list);
  }

  Future<void> _openEditor({Garment? existing}) async {
    final Garment? saved = await showDialog<Garment>(
      context: context,
      builder: (BuildContext context) => _GarmentEditorDialog(
        ordersRepository: widget.ordersRepository,
        templates: _templates,
        actorId: widget.actorId,
        existing: existing,
      ),
    );
    if (!mounted || saved == null) return;
    showEniRemToast(
      context,
      message: existing == null ? 'Garment added' : 'Garment updated',
      subtitle: saved.active
          ? 'Applies to new orders only.'
          : '${saved.name} deactivated.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: const Text('Garments & prices'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Add garment',
            icon: const Icon(Icons.add_rounded),
            onPressed: _openEditor,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  EniRemSpacing.screenPadding,
                  EniRemSpacing.xs,
                  EniRemSpacing.screenPadding,
                  EniRemSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Changes apply to new orders only. Existing orders keep their saved prices.',
                      style: EniRemTypography.secondary,
                    ),
                    const SizedBox(height: EniRemSpacing.sm),
                    Wrap(
                      spacing: EniRemSpacing.sm,
                      children: <Widget>[
                        EniRemFilterChip(
                          label: 'Active',
                          selected: !_includeInactive,
                          onTap: () => setState(() => _includeInactive = false),
                        ),
                        EniRemFilterChip(
                          label: 'Include inactive',
                          selected: _includeInactive,
                          onTap: () => setState(() => _includeInactive = true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Garment>>(
                  stream: widget.ordersRepository.watchGarments(
                    includeInactive: _includeInactive,
                  ),
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<List<Garment>> snapshot,
                  ) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: EniRemColors.primary,
                        ),
                      );
                    }
                    final List<Garment> garments = snapshot.data!;
                    if (garments.isEmpty) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(
                          EniRemSpacing.screenPadding,
                        ),
                        child: EniRemEmptyState(
                          icon: Icons.checkroom_rounded,
                          title: 'No garments yet',
                          message:
                              'Add garments like Suit, Blouse, or Kurti with default prices.',
                          actionLabel: 'Add garment',
                          onAction: _openEditor,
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
                      itemCount: garments.length + 1,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: EniRemSpacing.sm),
                      itemBuilder: (BuildContext context, int index) {
                        if (index == garments.length) {
                          return EniRemSecondaryButton(
                            label: 'Add garment',
                            icon: Icons.add_rounded,
                            onPressed: _openEditor,
                          );
                        }
                        final Garment garment = garments[index];
                        return _GarmentCard(
                          garment: garment,
                          onTap: () => _openEditor(existing: garment),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GarmentCard extends StatelessWidget {
  const _GarmentCard({required this.garment, required this.onTap});

  final Garment garment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return EniRemCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(garment.name, style: EniRemTypography.sectionTitle),
              ),
              const Icon(
                Icons.edit_outlined,
                size: 20,
                color: EniRemColors.inkMuted,
              ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.sm),
          Wrap(
            spacing: EniRemSpacing.sm,
            runSpacing: EniRemSpacing.xs,
            children: <Widget>[
              if (garment.countsAsSuit)
                const EniRemStatusChip(
                  label: 'Counts as suit',
                  tone: EniRemStatusTone.primary,
                ),
              if (!garment.active)
                const EniRemStatusChip(
                  label: 'Inactive',
                  tone: EniRemStatusTone.neutral,
                ),
            ],
          ),
          const SizedBox(height: EniRemSpacing.md),
          const Divider(),
          const SizedBox(height: EniRemSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('Fresh', style: EniRemTypography.secondary),
                    Text(
                      '₹${garment.defaultFreshPrice}',
                      style: EniRemTypography.money,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('Alteration', style: EniRemTypography.secondary),
                    Text(
                      '₹${garment.defaultAlterationPrice}',
                      style: EniRemTypography.money,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GarmentEditorDialog extends StatefulWidget {
  const _GarmentEditorDialog({
    required this.ordersRepository,
    required this.templates,
    required this.actorId,
    this.existing,
  });

  final OrdersRepository ordersRepository;
  final List<MeasurementTemplate> templates;
  final String actorId;
  final Garment? existing;

  @override
  State<_GarmentEditorDialog> createState() => _GarmentEditorDialogState();
}

class _GarmentEditorDialogState extends State<_GarmentEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _freshPriceController =
      TextEditingController(
        text: widget.existing?.defaultFreshPrice.toString() ?? '',
      );
  late final TextEditingController _altPriceController = TextEditingController(
    text: widget.existing?.defaultAlterationPrice.toString() ?? '',
  );
  late bool _countsAsSuit = widget.existing?.countsAsSuit ?? false;
  late bool _active = widget.existing?.active ?? true;
  late final Set<String> _selectedTemplateIds = Set<String>.from(
    widget.existing?.templateIds ?? const <String>[],
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _freshPriceController.dispose();
    _altPriceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final String name = _nameController.text.trim();
    final int? fresh = int.tryParse(_freshPriceController.text.trim());
    final int? alt = int.tryParse(_altPriceController.text.trim());

    if (name.isEmpty) {
      setState(() => _error = 'Enter a garment name.');
      return;
    }
    if (fresh == null || fresh < 0) {
      setState(() => _error = 'Enter a valid fresh price in whole rupees.');
      return;
    }
    if (alt == null || alt < 0) {
      setState(
        () => _error = 'Enter a valid alteration price in whole rupees.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final Garment saved = await widget.ordersRepository.saveGarment(
        id: widget.existing?.id,
        name: name,
        defaultFreshPrice: fresh,
        defaultAlterationPrice: alt,
        templateIds: _selectedTemplateIds.toList(),
        countsAsSuit: _countsAsSuit,
        active: _active,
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
    return AlertDialog(
      backgroundColor: EniRemColors.surface,
      shape: RoundedRectangleBorder(borderRadius: EniRemRadii.cardBorder),
      title: Text(
        widget.existing == null ? 'Add garment' : 'Edit garment',
        style: EniRemTypography.sectionTitle,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EniRemTextField(
              label: 'Garment name *',
              controller: _nameController,
              hintText: 'Salwar suit, Blouse...',
            ),
            const SizedBox(height: EniRemSpacing.md),
            _PriceField(
              label: 'Fresh price (₹) *',
              controller: _freshPriceController,
              hintText: '1500',
            ),
            const SizedBox(height: EniRemSpacing.md),
            _PriceField(
              label: 'Alteration price (₹) *',
              controller: _altPriceController,
              hintText: '300',
            ),
            if (widget.templates.isNotEmpty) ...<Widget>[
              const SizedBox(height: EniRemSpacing.md),
              const Text(
                'Measurement templates',
                style: EniRemTypography.label,
              ),
              const SizedBox(height: EniRemSpacing.sm),
              Wrap(
                spacing: EniRemSpacing.sm,
                runSpacing: EniRemSpacing.xs,
                children: widget.templates.map((MeasurementTemplate tpl) {
                  final bool selected = _selectedTemplateIds.contains(tpl.id);
                  return EniRemFilterChip(
                    label: tpl.name,
                    selected: selected,
                    onTap: () {
                      setState(() {
                        if (selected) {
                          _selectedTemplateIds.remove(tpl.id);
                        } else {
                          _selectedTemplateIds.add(tpl.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: EniRemSpacing.sm),
            EniRemToggleRow(
              title: 'Counts as suit',
              subtitle: 'Included in daily suit limit',
              value: _countsAsSuit,
              onChanged: (bool value) => setState(() => _countsAsSuit = value),
            ),
            if (widget.existing != null)
              EniRemToggleRow(
                title: 'Active',
                subtitle: 'Show in new order picker',
                value: _active,
                onChanged: (bool value) => setState(() => _active = value),
              ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: EniRemSpacing.sm),
              Text(
                _error!,
                style: EniRemTypography.chip.copyWith(
                  color: EniRemColors.danger,
                ),
              ),
            ],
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
          onPressed: _saving ? null : _save,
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

class _PriceField extends StatelessWidget {
  const _PriceField({
    required this.label,
    required this.controller,
    required this.hintText,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: EniRemTypography.label),
        const SizedBox(height: EniRemSpacing.sm),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
          ],
          style: EniRemTypography.money,
          cursorColor: EniRemColors.primary,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: EniRemTypography.money.copyWith(
              color: EniRemColors.control,
            ),
            prefixText: '₹ ',
            prefixStyle: EniRemTypography.money,
            filled: true,
            fillColor: EniRemColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: EniRemSpacing.md,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(color: EniRemColors.control),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(color: EniRemColors.control),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(
                color: EniRemColors.primary,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
