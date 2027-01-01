import 'measurement_models.dart';

/// Validates and normalizes a measurement template's name and ordered fields.
({String name, List<String> fields}) validateTemplateInput(
  String rawName,
  List<String> rawFields,
) {
  final String name = rawName.trim();
  if (name.isEmpty) {
    throw const MeasurementValidationException('Template name is required.');
  }

  final Set<String> seenLower = <String>{};
  final List<String> fields = <String>[];
  for (final String field in rawFields) {
    final String trimmed = field.trim();
    if (trimmed.isEmpty) continue;
    if (seenLower.add(trimmed.toLowerCase())) {
      fields.add(trimmed);
    }
  }

  if (fields.isEmpty) {
    throw const MeasurementValidationException(
      'Add at least one measurement field.',
    );
  }

  return (name: name, fields: fields);
}

/// Normalizes free-text measurement values without parsing or calculating them.
/// Values such as `"36 1/2"` and `"16/9"` are preserved verbatim.
Map<String, String> normalizeMeasurementValues(Map<String, String> raw) {
  final Map<String, String> cleaned = <String, String>{};
  for (final MapEntry<String, String> entry in raw.entries) {
    final String key = entry.key.trim();
    final String value = entry.value.trim();
    if (key.isEmpty || value.isEmpty) continue;
    cleaned[key] = value;
  }
  return cleaned;
}

/// Validates required IDs on [MeasurementSaveInput].
void validateMeasurementInput(MeasurementSaveInput input) {
  if (input.profileId.trim().isEmpty) {
    throw const MeasurementValidationException('Profile is required.');
  }
  if (input.templateId.trim().isEmpty) {
    throw const MeasurementValidationException('Template is required.');
  }
}

/// Sorts templates alphabetically by name (stable tie-breaker by id).
List<MeasurementTemplate> sortTemplates(
  Iterable<MeasurementTemplate> templates,
) {
  final List<MeasurementTemplate> list = templates.toList();
  list.sort((MeasurementTemplate a, MeasurementTemplate b) {
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  });
  return list;
}

/// Sorts measurement versions newest first (`date`, then `createdAt`, then `id`).
List<Measurement> sortMeasurementsNewestFirst(
  Iterable<Measurement> measurements, {
  String? templateId,
}) {
  final List<Measurement> list = measurements.where((Measurement m) {
    if (templateId != null && m.templateId != templateId) return false;
    return true;
  }).toList();

  list.sort((Measurement a, Measurement b) {
    final int byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final int byCreated = b.createdAt.compareTo(a.createdAt);
    if (byCreated != 0) return byCreated;
    return b.id.compareTo(a.id);
  });
  return list;
}
