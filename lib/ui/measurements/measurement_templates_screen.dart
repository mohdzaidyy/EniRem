import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../shared/shared.dart';

/// Settings screen to view, add, and edit measurement templates (e.g., Blouse, Lehenga).
class MeasurementTemplatesScreen extends StatefulWidget {
  const MeasurementTemplatesScreen({
    required this.repository,
    required this.actorId,
    super.key,
  });

  final MeasurementsRepository repository;
  final String actorId;

  @override
  State<MeasurementTemplatesScreen> createState() =>
      _MeasurementTemplatesScreenState();
}

class _MeasurementTemplatesScreenState
    extends State<MeasurementTemplatesScreen> {
  @override
  void initState() {
    super.initState();
    widget.repository.seedDefaultTemplatesIfEmpty(actorId: widget.actorId);
  }

  Future<void> _openEditor({MeasurementTemplate? existing}) async {
    final MeasurementTemplate? saved =
        await showDialog<MeasurementTemplate>(
          context: context,
          builder: (BuildContext context) => _TemplateEditorDialog(
            repository: widget.repository,
            actorId: widget.actorId,
            existing: existing,
          ),
        );
    if (!mounted || saved == null) return;
    showEniRemToast(
      context,
      message: existing == null ? 'Template added' : 'Template updated',
      subtitle: saved.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: const Text('Measurement templates'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Add template',
            icon: const Icon(Icons.add_rounded),
            onPressed: _openEditor,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: StreamBuilder<List<MeasurementTemplate>>(
            stream: widget.repository.watchTemplates(),
            builder: (
              BuildContext context,
              AsyncSnapshot<List<MeasurementTemplate>> snapshot,
            ) {
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: EniRemColors.primary),
                );
              }
              final List<MeasurementTemplate> templates = snapshot.data!;
              if (templates.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(EniRemSpacing.screenPadding),
                  child: Center(
                    child: EniRemEmptyState(
                      icon: Icons.straighten_rounded,
                      title: 'No templates yet',
                      message:
                          'Add templates like Blouse or Lehenga with their measurement fields.',
                      actionLabel: 'Add template',
                      onAction: _openEditor,
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  EniRemSpacing.screenPadding,
                  EniRemSpacing.sm,
                  EniRemSpacing.screenPadding,
                  EniRemSpacing.xl,
                ),
                itemCount: templates.length + 1,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: EniRemSpacing.sm),
                itemBuilder: (BuildContext context, int index) {
                  if (index == templates.length) {
                    return EniRemSecondaryButton(
                      label: 'Add template',
                      icon: Icons.add_rounded,
                      onPressed: _openEditor,
                    );
                  }
                  final MeasurementTemplate tpl = templates[index];
                  return EniRemCard(
                    onTap: () => _openEditor(existing: tpl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                tpl.name,
                                style: EniRemTypography.sectionTitle,
                              ),
                            ),
                            const Icon(
                              Icons.edit_outlined,
                              size: 20,
                              color: EniRemColors.inkMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: EniRemSpacing.sm),
                        Text(
                          tpl.fields.join(' · '),
                          style: EniRemTypography.secondary,
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TemplateEditorDialog extends StatefulWidget {
  const _TemplateEditorDialog({
    required this.repository,
    required this.actorId,
    this.existing,
  });

  final MeasurementsRepository repository;
  final String actorId;
  final MeasurementTemplate? existing;

  @override
  State<_TemplateEditorDialog> createState() => _TemplateEditorDialogState();
}

class _TemplateEditorDialogState extends State<_TemplateEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _fieldsController = TextEditingController(
    text: widget.existing?.fields.join(', ') ?? '',
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _fieldsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final String name = _nameController.text.trim();
    final List<String> fields = _fieldsController.text
        .split(RegExp(r'[,\n]'))
        .map((String f) => f.trim())
        .where((String f) => f.isNotEmpty)
        .toList();

    if (name.isEmpty) {
      setState(() => _error = 'Enter a template name.');
      return;
    }
    if (fields.isEmpty) {
      setState(() => _error = 'Add at least one field (comma-separated).');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final MeasurementTemplate saved = await widget.repository.saveTemplate(
        id: widget.existing?.id,
        name: name,
        fields: fields,
        actorId: widget.actorId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(saved);
    } on MeasurementValidationException catch (error) {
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
        widget.existing == null ? 'Add template' : 'Edit template',
        style: EniRemTypography.sectionTitle,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EniRemTextField(
              label: 'Template name *',
              controller: _nameController,
              hintText: 'Blouse, Lehenga...',
            ),
            const SizedBox(height: EniRemSpacing.md),
            EniRemTextField(
              label: 'Fields in order *',
              controller: _fieldsController,
              hintText: 'Length, Chest, Waist, Neck',
              helperText: 'Separate field names with commas',
              errorText: _error,
              maxLines: 3,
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
