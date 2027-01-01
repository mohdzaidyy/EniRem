import 'dart:async';

import 'measurement_models.dart';
import 'measurement_rules.dart';

/// Deterministic in-memory [MeasurementsRepository] for tests and previews.
class InMemoryMeasurementsRepository implements MeasurementsRepository {
  InMemoryMeasurementsRepository({
    DateTime Function()? clock,
    bool seedDefaults = true,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()) {
    if (seedDefaults) {
      final DateTime now = _clock().toUtc();
      for (final MeasurementTemplate tpl in buildDefaultMeasurementTemplates(
        now: now,
        actorId: 'system',
      )) {
        _templates[tpl.id] = tpl;
      }
    }
  }

  final DateTime Function() _clock;
  final Map<String, MeasurementTemplate> _templates =
      <String, MeasurementTemplate>{};
  final Map<String, Measurement> _measurements = <String, Measurement>{};
  final StreamController<void> _templateChanges =
      StreamController<void>.broadcast();
  final StreamController<String> _measurementChanges =
      StreamController<String>.broadcast();
  int _counter = 0;

  String _nextId(String prefix) {
    _counter += 1;
    return '$prefix-$_counter';
  }

  @override
  Stream<List<MeasurementTemplate>> watchTemplates() async* {
    yield sortTemplates(_templates.values);
    await for (final void _ in _templateChanges.stream) {
      yield sortTemplates(_templates.values);
    }
  }

  @override
  Future<List<MeasurementTemplate>> listTemplates() async {
    return sortTemplates(_templates.values);
  }

  @override
  Future<void> seedDefaultTemplatesIfEmpty({required String actorId}) async {
    if (_templates.isNotEmpty) return;
    final DateTime now = _clock().toUtc();
    for (final MeasurementTemplate tpl in buildDefaultMeasurementTemplates(
      now: now,
      actorId: actorId,
    )) {
      _templates[tpl.id] = tpl;
    }
    _templateChanges.add(null);
  }

  @override
  Future<MeasurementTemplate> saveTemplate({
    String? id,
    required String name,
    required List<String> fields,
    required String actorId,
  }) async {
    final ({String name, List<String> fields}) clean = validateTemplateInput(
      name,
      fields,
    );
    final DateTime now = _clock().toUtc();

    if (id != null && _templates.containsKey(id)) {
      final MeasurementTemplate updated = _templates[id]!.copyWith(
        name: clean.name,
        fields: clean.fields,
        updatedAt: now,
      );
      _templates[id] = updated;
      _templateChanges.add(null);
      return updated;
    }

    final String templateId = id ?? _nextId('tpl');
    final MeasurementTemplate created = MeasurementTemplate(
      id: templateId,
      name: clean.name,
      fields: clean.fields,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _templates[templateId] = created;
    _templateChanges.add(null);
    return created;
  }

  List<Measurement> _historyFor(String profileId, String? templateId) {
    return sortMeasurementsNewestFirst(
      _measurements.values.where((Measurement m) => m.profileId == profileId),
      templateId: templateId,
    );
  }

  @override
  Stream<List<Measurement>> watchHistory({
    required String profileId,
    String? templateId,
  }) async* {
    yield _historyFor(profileId, templateId);
    await for (final String changedProfileId in _measurementChanges.stream) {
      if (changedProfileId == profileId) {
        yield _historyFor(profileId, templateId);
      }
    }
  }

  @override
  Future<List<Measurement>> history({
    required String profileId,
    String? templateId,
  }) async {
    return _historyFor(profileId, templateId);
  }

  @override
  Future<Measurement?> latest({
    required String profileId,
    required String templateId,
  }) async {
    final List<Measurement> versions = _historyFor(profileId, templateId);
    return versions.isEmpty ? null : versions.first;
  }

  @override
  Future<Measurement> saveMeasurement({
    required MeasurementSaveInput input,
    required String actorId,
  }) async {
    validateMeasurementInput(input);
    final DateTime now = _clock().toUtc();
    final DateTime date = (input.date ?? now).toUtc();
    final String? trimmedNote =
        (input.note != null && input.note!.trim().isNotEmpty)
        ? input.note!.trim()
        : null;

    // Always creates a new version ID — old versions are never overwritten.
    final String id = _nextId('meas');
    final Measurement created = Measurement(
      id: id,
      profileId: input.profileId.trim(),
      templateId: input.templateId.trim(),
      values: normalizeMeasurementValues(input.values),
      note: trimmedNote,
      photos: List<String>.unmodifiable(input.photos),
      date: date,
      sampleGarmentGiven: input.sampleGarmentGiven,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _measurements[id] = created;
    _measurementChanges.add(created.profileId);
    return created;
  }

  Future<void> dispose() async {
    await _templateChanges.close();
    await _measurementChanges.close();
  }
}
