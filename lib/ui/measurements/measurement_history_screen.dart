import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../modules/customers/customers.dart';
import '../../modules/photos/photos.dart';
import '../photos/photos_ui.dart';
import '../shared/shared.dart';
import 'measurement_form_screen.dart';

/// Displays all dated measurement versions for a customer profile (newest first).
class MeasurementHistoryScreen extends StatefulWidget {
  const MeasurementHistoryScreen({
    required this.repository,
    required this.profile,
    required this.actorId,
    this.photosRepository,
    this.photoPicker,
    this.initialTemplateId,
    super.key,
  });

  final MeasurementsRepository repository;
  final CustomerProfile profile;
  final String actorId;
  final PhotosRepository? photosRepository;
  final PhotoPicker? photoPicker;
  final String? initialTemplateId;

  @override
  State<MeasurementHistoryScreen> createState() =>
      _MeasurementHistoryScreenState();
}

class _MeasurementHistoryScreenState extends State<MeasurementHistoryScreen> {
  String? _selectedTemplateId;
  List<MeasurementTemplate> _templates = const <MeasurementTemplate>[];

  @override
  void initState() {
    super.initState();
    _selectedTemplateId = widget.initialTemplateId;
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    await widget.repository.seedDefaultTemplatesIfEmpty(
      actorId: widget.actorId,
    );
    final List<MeasurementTemplate> list = await widget.repository
        .listTemplates();
    if (!mounted) return;
    setState(() => _templates = list);
  }

  String _templateName(String id) {
    for (final MeasurementTemplate t in _templates) {
      if (t.id == id) return t.name;
    }
    return 'Measurement';
  }

  Future<void> _openNewMeasurement({
    String? templateId,
    Measurement? seedFrom,
  }) async {
    final Measurement? saved = await Navigator.of(context).push<Measurement>(
      MaterialPageRoute<Measurement>(
        builder: (BuildContext context) => MeasurementFormScreen(
          repository: widget.repository,
          profile: widget.profile,
          actorId: widget.actorId,
          photosRepository: widget.photosRepository,
          photoPicker: widget.photoPicker,
          initialTemplateId: templateId ?? _selectedTemplateId,
          initialMeasurement: seedFrom,
        ),
      ),
    );
    if (!mounted || saved == null) return;
    showEniRemToast(
      context,
      message: 'Measurement saved',
      subtitle: 'New version added to history.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EniRemColors.bg,
      appBar: AppBar(
        title: Text('${widget.profile.name} · History'),
        actions: <Widget>[
          IconButton(
            tooltip: 'New measurement',
            icon: const Icon(Icons.add_rounded),
            onPressed: _openNewMeasurement,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: EniRemContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (_templates.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.xs,
                    EniRemSpacing.screenPadding,
                    EniRemSpacing.sm,
                  ),
                  child: Row(
                    children: <Widget>[
                      EniRemFilterChip(
                        label: 'All',
                        selected: _selectedTemplateId == null,
                        onTap: () => setState(() => _selectedTemplateId = null),
                      ),
                      for (final MeasurementTemplate t in _templates) ...<Widget>[
                        const SizedBox(width: EniRemSpacing.sm),
                        EniRemFilterChip(
                          label: t.name,
                          selected: _selectedTemplateId == t.id,
                          onTap: () =>
                              setState(() => _selectedTemplateId = t.id),
                        ),
                      ],
                    ],
                  ),
                ),
              Expanded(
                child: StreamBuilder<List<Measurement>>(
                  stream: widget.repository.watchHistory(
                    profileId: widget.profile.id,
                    templateId: _selectedTemplateId,
                  ),
                  builder: (
                    BuildContext context,
                    AsyncSnapshot<List<Measurement>> snapshot,
                  ) {
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(
                          color: EniRemColors.primary,
                        ),
                      );
                    }
                    final List<Measurement> versions = snapshot.data!;
                    if (versions.isEmpty) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(
                          EniRemSpacing.screenPadding,
                        ),
                        child: EniRemEmptyState(
                          icon: Icons.straighten_rounded,
                          title: 'No measurements yet',
                          message:
                              'Add the first measurement to keep a dated history.',
                          actionLabel: 'Add measurement',
                          onAction: _openNewMeasurement,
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
                      itemCount: versions.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: EniRemSpacing.sm),
                      itemBuilder: (BuildContext context, int index) {
                        final Measurement item = versions[index];
                        final bool isLatest = index == 0;
                        return _HistoryCard(
                          measurement: item,
                          templateName: _templateName(item.templateId),
                          isLatest: isLatest,
                          photosRepository: widget.photosRepository,
                          profileId: widget.profile.id,
                          onReMeasure: () => _openNewMeasurement(
                            templateId: item.templateId,
                            seedFrom: item,
                          ),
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

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.measurement,
    required this.templateName,
    required this.isLatest,
    required this.profileId,
    required this.onReMeasure,
    this.photosRepository,
  });

  final Measurement measurement;
  final String templateName;
  final bool isLatest;
  final String profileId;
  final PhotosRepository? photosRepository;
  final VoidCallback onReMeasure;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, String>> entries =
        measurement.values.entries.toList();

    return EniRemCard(
      padding: const EdgeInsets.all(EniRemSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(templateName, style: EniRemTypography.sectionTitle),
                    Text(
                      _formatDate(measurement.date),
                      style: EniRemTypography.secondary,
                    ),
                  ],
                ),
              ),
              if (isLatest)
                const EniRemStatusChip(
                  label: 'Latest',
                  tone: EniRemStatusTone.success,
                ),
            ],
          ),
          if (measurement.sampleGarmentGiven) ...<Widget>[
            const SizedBox(height: EniRemSpacing.sm),
            const EniRemStatusChip(
              label: 'Sample garment given',
              tone: EniRemStatusTone.primary,
            ),
          ],
          if (entries.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            Wrap(
              spacing: EniRemSpacing.lg,
              runSpacing: EniRemSpacing.sm,
              children: entries.map((MapEntry<String, String> entry) {
                return SizedBox(
                  width: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(entry.key, style: EniRemTypography.secondary),
                      Text(
                        '${entry.value} in',
                        style: EniRemTypography.measurement,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          if (measurement.note != null) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            const Divider(),
            const SizedBox(height: EniRemSpacing.sm),
            Text(measurement.note!, style: EniRemTypography.body),
          ],
          if (photosRepository != null &&
              measurement.photos.isNotEmpty) ...<Widget>[
            const SizedBox(height: EniRemSpacing.md),
            StreamBuilder<List<PhotoRecord>>(
              stream: photosRepository!.watchFor(profileId),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<PhotoRecord>> snapshot,
              ) {
                final Set<String> idSet = measurement.photos.toSet();
                final List<PhotoRecord> attached = (snapshot.data ??
                        const <PhotoRecord>[])
                    .where((PhotoRecord p) => idSet.contains(p.id))
                    .toList();
                if (attached.isEmpty) return const SizedBox.shrink();
                return PhotoAttachmentsSection(
                  title: 'Photos',
                  subtitle: 'Tap any photo to view full screen.',
                  photosRepository: photosRepository!,
                  photos: attached,
                  canAdd: false,
                  onRetryUpload: photosRepository!.retryFailed,
                );
              },
            ),
          ],
          const SizedBox(height: EniRemSpacing.md),
          EniRemSecondaryButton(
            label: 'New version from this',
            icon: Icons.copy_outlined,
            expand: false,
            onPressed: onReMeasure,
          ),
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
