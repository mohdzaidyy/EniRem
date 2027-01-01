import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/photos/photos.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';

/// Measurement entry form with template fields, quick fraction buttons
/// (`1/4`, `1/2`, `3/4`), sample-garment toggle, notebook photos, and note.
///
/// Saving always creates a **new dated version**; old versions remain untouched.
class MeasurementFormScreen extends StatefulWidget {
  const MeasurementFormScreen({
    required this.repository,
    required this.profile,
    required this.actorId,
    this.photosRepository,
    this.photoPicker,
    this.initialTemplateId,
    this.initialMeasurement,
    super.key,
  });

  final MeasurementsRepository repository;
  final CustomerProfile profile;
  final String actorId;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final String? initialTemplateId;
  final Measurement? initialMeasurement;

  @override
  State<MeasurementFormScreen> createState() => _MeasurementFormScreenState();
}

class _MeasurementFormScreenState extends State<MeasurementFormScreen> {
  List<MeasurementTemplate> _templates = const <MeasurementTemplate>[];
  MeasurementTemplate? _selectedTemplate;
  Measurement? _previousMeasurement;
  bool _loading = true;
  bool _saving = false;
  bool _sampleGiven = false;

  final Map<String, TextEditingController> _fieldControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _fieldFocusNodes = <String, FocusNode>{};
  final TextEditingController _noteController = TextEditingController();
  final List<PhotoRecord> _attachedPhotos = <PhotoRecord>[];
  late final PhotoPicker _photoPicker =
      widget.photoPicker ?? ImagePickerPhotoPicker();
  String? _activeField;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    for (final TextEditingController c in _fieldControllers.values) {
      c.dispose();
    }
    for (final FocusNode f in _fieldFocusNodes.values) {
      f.dispose();
    }
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    await widget.repository.seedDefaultTemplatesIfEmpty(
      actorId: widget.actorId,
    );
    final List<MeasurementTemplate> templates = await widget.repository
        .listTemplates();
    if (!mounted) return;

    MeasurementTemplate? chosen;
    final String? desiredId =
        widget.initialTemplateId ?? widget.initialMeasurement?.templateId;
    if (desiredId != null) {
      for (final MeasurementTemplate t in templates) {
        if (t.id == desiredId) {
          chosen = t;
          break;
        }
      }
    }
    chosen ??= templates.isNotEmpty ? templates.first : null;

    setState(() {
      _templates = templates;
      _selectedTemplate = chosen;
    });

    if (chosen != null) {
      await _prepareTemplate(
        chosen,
        seedFrom: widget.initialMeasurement?.templateId == chosen.id
            ? widget.initialMeasurement
            : null,
      );
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _prepareTemplate(
    MeasurementTemplate template, {
    Measurement? seedFrom,
  }) async {
    final Measurement? prev =
        seedFrom ??
        await widget.repository.latest(
          profileId: widget.profile.id,
          templateId: template.id,
        );
    if (!mounted) return;

    for (final TextEditingController c in _fieldControllers.values) {
      c.dispose();
    }
    for (final FocusNode f in _fieldFocusNodes.values) {
      f.dispose();
    }
    _fieldControllers.clear();
    _fieldFocusNodes.clear();

    for (final String field in template.fields) {
      final TextEditingController controller = TextEditingController(
        text: prev?.values[field] ?? '',
      );
      final FocusNode focusNode = FocusNode();
      focusNode.addListener(() {
        if (focusNode.hasFocus && mounted) {
          setState(() => _activeField = field);
        }
      });
      _fieldControllers[field] = controller;
      _fieldFocusNodes[field] = focusNode;
    }

    _noteController.text = prev?.note ?? '';
    setState(() {
      _selectedTemplate = template;
      _previousMeasurement = prev;
      _sampleGiven = prev?.sampleGarmentGiven ?? false;
      _activeField = template.fields.isNotEmpty ? template.fields.first : null;
    });
  }

  void _insertFraction(String fraction) {
    final String? field = _activeField;
    if (field == null) return;
    final TextEditingController? controller = _fieldControllers[field];
    if (controller == null) return;

    final String current = controller.text.trimRight();
    final String next = current.isEmpty ? fraction : '$current $fraction';
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _fieldFocusNodes[field]?.requestFocus();
  }

  Future<void> _addPhoto(PhotoCaptureSource source) async {
    final PhotosRepository? photosRepo = widget.photosRepository;
    if (photosRepo == null) return;

    final PickedPhoto? picked = await _photoPicker.pick(source);
    if (picked == null || !mounted) return;

    try {
      final PhotoRecord record = await photosRepo.add(
        ownerId: widget.profile.id,
        type: PhotoType.notebook,
        bytes: picked.bytes,
        actorId: widget.actorId,
        fileExtension: picked.fileExtension,
        contentType: picked.contentType,
      );
      if (!mounted) return;
      setState(() => _attachedPhotos.add(record));
      showEniRemToast(
        context,
        message: 'Photo added',
        subtitle: record.statusLabel,
      );
    } catch (_) {
      if (!mounted) return;
      showEniRemToast(
        context,
        message: 'Could not save photo',
        subtitle: 'Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _save() async {
    final MeasurementTemplate? template = _selectedTemplate;
    if (_saving || template == null) return;

    final Map<String, String> values = <String, String>{};
    for (final String field in template.fields) {
      final String text = _fieldControllers[field]?.text.trim() ?? '';
      if (text.isNotEmpty) {
        values[field] = text;
      }
    }

    setState(() => _saving = true);
    try {
      final Measurement saved = await widget.repository.saveMeasurement(
        input: MeasurementSaveInput(
          profileId: widget.profile.id,
          templateId: template.id,
          values: values,
          note: _noteController.text,
          photos: _attachedPhotos.map((PhotoRecord p) => p.id).toList(),
          sampleGarmentGiven: _sampleGiven,
        ),
        actorId: widget.actorId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on MeasurementValidationException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showEniRemToast(
        context,
        message: 'Could not save',
        subtitle: error.message,
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showEniRemToast(
        context,
        message: 'Could not save measurement',
        subtitle: 'Please try again.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final MeasurementTemplate? template = _selectedTemplate;

    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(title: Text('Measure · ${widget.profile.name}')),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: EniRemColors.primary),
                )
              : template == null
              ? const Padding(
                  padding: EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: Center(
                    child: EniRemEmptyState(
                      icon: Icons.straighten_rounded,
                      title: 'No templates found',
                      message:
                          'Add a measurement template in More > Measurement templates.',
                    ),
                  ),
                )
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          EniRemSpacing.screenPadding,
                          EniRemSpacing.sm,
                          EniRemSpacing.screenPadding,
                          EniRemSpacing.lg,
                        ),
                        children: <Widget>[
                          Wrap(
                            spacing: EniRemSpacing.sm,
                            runSpacing: EniRemSpacing.sm,
                            children: _templates
                                .map(
                                  (MeasurementTemplate t) => EniRemFilterChip(
                                    label: t.name,
                                    selected: t.id == template.id,
                                    onTap: () {
                                      if (t.id != template.id) {
                                        _prepareTemplate(t);
                                      }
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          if (_previousMeasurement != null) ...<Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: EniRemSpacing.md,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: EniRemColors.primarySoft,
                                borderRadius: EniRemRadii.inputBorder,
                              ),
                              child: Text(
                                'Pre-filled from ${_formatShortDate(_previousMeasurement!.date)}. Saving creates a new version.',
                                style: EniRemTypography.secondary.copyWith(
                                  color: EniRemColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: EniRemSpacing.md),
                          ],
                          EniRemCard(
                            padding: const EdgeInsets.all(EniRemSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  '${template.name} (inches)',
                                  style: EniRemTypography.sectionTitle,
                                ),
                                const SizedBox(height: EniRemSpacing.xs),
                                const Text(
                                  'Free text allowed, e.g. 36 1/2 or 16/9.',
                                  style: EniRemTypography.secondary,
                                ),
                                const SizedBox(height: EniRemSpacing.md),
                                ...template.fields.map((String field) {
                                  final bool isActive = _activeField == field;
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: EniRemSpacing.md,
                                    ),
                                    child: _MeasurementFieldRow(
                                      label: field,
                                      controller: _fieldControllers[field]!,
                                      focusNode: _fieldFocusNodes[field]!,
                                      isActive: isActive,
                                    ),
                                  );
                                }),
                                EniRemToggleRow(
                                  title: 'Sample garment given',
                                  subtitle:
                                      'Customer left a garment for reference',
                                  value: _sampleGiven,
                                  onChanged: (bool value) =>
                                      setState(() => _sampleGiven = value),
                                ),
                                const SizedBox(height: EniRemSpacing.sm),
                                EniRemTextField(
                                  label: 'Note',
                                  controller: _noteController,
                                  hintText: 'Fit preference, notebook page...',
                                  maxLines: 2,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: EniRemSpacing.md),
                          if (widget.photosRepository != null)
                            StreamBuilder<List<PhotoRecord>>(
                              stream: widget.photosRepository!.watchFor(
                                widget.profile.id,
                              ),
                              builder: (
                                BuildContext context,
                                AsyncSnapshot<List<PhotoRecord>> snapshot,
                              ) {
                                final Set<String> ids = _attachedPhotos
                                    .map((PhotoRecord p) => p.id)
                                    .toSet();
                                final List<PhotoRecord> current =
                                    snapshot.hasData
                                    ? snapshot.data!
                                          .where(
                                            (PhotoRecord p) =>
                                                ids.contains(p.id),
                                          )
                                          .toList()
                                    : _attachedPhotos;
                                return PhotoAttachmentsSection(
                                  title: 'Notebook & reference photos',
                                  subtitle:
                                      'Photos save on this phone first and sync when online.',
                                  photosRepository: widget.photosRepository!,
                                  photos: current,
                                  photoPicker: _photoPicker,
                                  onAddFromSource: _addPhoto,
                                  onRetryUpload:
                                      widget.photosRepository!.retryFailed,
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                    // Quick fraction bar + Save button pinned cleanly at bottom.
                    Container(
                      decoration: const BoxDecoration(
                        color: EniRemColors.surface,
                        border: Border(
                          top: BorderSide(color: EniRemColors.line),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(
                        EniRemSpacing.screenPadding,
                        EniRemSpacing.sm,
                        EniRemSpacing.screenPadding,
                        EniRemSpacing.md,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text(
                                _activeField ?? 'Field',
                                style: EniRemTypography.chip.copyWith(
                                  color: EniRemColors.inkMuted,
                                ),
                              ),
                              const SizedBox(width: EniRemSpacing.sm),
                              for (final String frac in const <String>[
                                '1/4',
                                '1/2',
                                '3/4',
                              ]) ...<Widget>[
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: OutlinedButton(
                                      onPressed: () => _insertFraction(frac),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 48),
                                        backgroundColor: EniRemColors.bg,
                                        foregroundColor: EniRemColors.ink,
                                        side: const BorderSide(
                                          color: EniRemColors.control,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: EniRemRadii.pillBorder,
                                        ),
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: Text(
                                        frac,
                                        style: EniRemTypography.bodyStrong,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: EniRemSpacing.sm),
                          EniRemPrimaryButton(
                            label: 'Save measurement',
                            isLoading: _saving,
                            onPressed: _save,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _MeasurementFieldRow extends StatelessWidget {
  const _MeasurementFieldRow({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.isActive,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: EniRemTypography.label.copyWith(
            color: isActive ? EniRemColors.primary : EniRemColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          style: EniRemTypography.measurement,
          cursorColor: EniRemColors.primary,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: '—',
            hintStyle: EniRemTypography.measurement.copyWith(
              color: EniRemColors.control,
            ),
            suffixText: 'in',
            suffixStyle: EniRemTypography.secondary,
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
