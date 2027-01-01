/// Thrown when template or measurement input violates required-field rules.
class MeasurementValidationException implements Exception {
  const MeasurementValidationException(this.message);
  final String message;

  @override
  String toString() => 'MeasurementValidationException: $message';
}

/// Editable measurement template (e.g., Kameez, Bottom, Blouse, Lehenga).
class MeasurementTemplate {
  const MeasurementTemplate({
    required this.id,
    required this.name,
    required this.fields,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
  });

  final String id;
  final String name;

  /// Ordered field names (in inches). Editable by owners in Settings.
  final List<String> fields;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  MeasurementTemplate copyWith({
    String? name,
    List<String>? fields,
    DateTime? updatedAt,
  }) {
    return MeasurementTemplate(
      id: id,
      name: name ?? this.name,
      fields: fields ?? this.fields,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'fields': fields,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory MeasurementTemplate.fromMap(
    Map<String, Object?> map, {
    String? fallbackId,
  }) {
    final Object? rawFields = map['fields'];
    final List<String> fields = rawFields is List<Object?>
        ? rawFields
              .whereType<String>()
              .map((String f) => f.trim())
              .where((String f) => f.isNotEmpty)
              .toList()
        : const <String>[];
    return MeasurementTemplate(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      name: (map['name'] as String? ?? '').trim(),
      fields: fields,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MeasurementTemplate &&
        other.id == id &&
        other.name == name &&
        _listEquals(other.fields, fields) &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    Object.hashAll(fields),
    createdAt,
    createdBy,
    updatedAt,
  );
}

/// Default template IDs from `specs/01-data-model.md`.
const String kKameezTemplateId = 'tpl_kameez';
const String kBottomTemplateId = 'tpl_bottom';

/// Builds the default measurement templates seeded on first run.
List<MeasurementTemplate> buildDefaultMeasurementTemplates({
  required DateTime now,
  required String actorId,
}) {
  final DateTime utcNow = now.toUtc();
  return <MeasurementTemplate>[
    MeasurementTemplate(
      id: kKameezTemplateId,
      name: 'Kameez',
      fields: const <String>[
        'Length',
        'Chest',
        'Waist',
        'Hip',
        'Chak',
        'Sleeve',
        'Daman',
        'Neck',
      ],
      createdAt: utcNow,
      createdBy: actorId,
      updatedAt: utcNow,
    ),
    MeasurementTemplate(
      id: kBottomTemplateId,
      name: 'Bottom (pant/salwar)',
      fields: const <String>['Length', 'Thigh', 'Mori', 'Elastic'],
      createdAt: utcNow,
      createdBy: actorId,
      updatedAt: utcNow,
    ),
  ];
}

/// Versioned measurement snapshot for a customer profile and template.
///
/// Saving a changed measurement always creates a **new** record with a new ID;
/// old versions are never overwritten.
class Measurement {
  const Measurement({
    required this.id,
    required this.profileId,
    required this.templateId,
    required this.values,
    required this.date,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.note,
    this.photos = const <String>[],
    this.sampleGarmentGiven = false,
  });

  final String id;
  final String profileId;
  final String templateId;

  /// Free-text measurements in inches (e.g., `"36 1/2"`, `"16/9"`).
  final Map<String, String> values;
  final String? note;

  /// Photo IDs or references attached to this measurement (e.g., notebook page).
  final List<String> photos;
  final DateTime date;
  final bool sampleGarmentGiven;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'profileId': profileId,
      'templateId': templateId,
      'values': values,
      'note': note,
      'photos': photos,
      'date': date.toUtc().toIso8601String(),
      'sampleGarmentGiven': sampleGarmentGiven,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Measurement.fromMap(
    Map<String, Object?> map, {
    String? fallbackId,
  }) {
    final Object? rawValues = map['values'];
    final Map<String, String> values = <String, String>{};
    if (rawValues is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> entry in rawValues.entries) {
        final Object? key = entry.key;
        final Object? value = entry.value;
        if (key is String && value is String) {
          values[key] = value;
        }
      }
    }

    final Object? rawPhotos = map['photos'];
    final List<String> photos = rawPhotos is List<Object?>
        ? rawPhotos.whereType<String>().toList()
        : const <String>[];

    final String? rawNote = map['note'] as String?;
    final String? note =
        (rawNote != null && rawNote.trim().isNotEmpty) ? rawNote.trim() : null;

    return Measurement(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      profileId: (map['profileId'] as String?) ?? '',
      templateId: (map['templateId'] as String?) ?? '',
      values: values,
      note: note,
      photos: photos,
      date: _parseDate(map['date']),
      sampleGarmentGiven: (map['sampleGarmentGiven'] as bool?) ?? false,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Measurement &&
        other.id == id &&
        other.profileId == profileId &&
        other.templateId == templateId &&
        _mapEquals(other.values, values) &&
        other.note == note &&
        _listEquals(other.photos, photos) &&
        other.date == date &&
        other.sampleGarmentGiven == sampleGarmentGiven &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    templateId,
    Object.hashAll(
      values.entries.map((MapEntry<String, String> e) => Object.hash(e.key, e.value)),
    ),
    note,
    Object.hashAll(photos),
    date,
    sampleGarmentGiven,
    createdAt,
    createdBy,
    updatedAt,
  );
}

/// Input used when creating a new versioned measurement.
class MeasurementSaveInput {
  const MeasurementSaveInput({
    required this.profileId,
    required this.templateId,
    required this.values,
    this.note,
    this.photos = const <String>[],
    this.date,
    this.sampleGarmentGiven = false,
  });

  final String profileId;
  final String templateId;
  final Map<String, String> values;
  final String? note;
  final List<String> photos;
  final DateTime? date;
  final bool sampleGarmentGiven;
}

/// Public interface for measurement templates and versioned measurements.
abstract interface class MeasurementsRepository {
  Stream<List<MeasurementTemplate>> watchTemplates();
  Future<List<MeasurementTemplate>> listTemplates();
  Future<void> seedDefaultTemplatesIfEmpty({required String actorId});
  Future<MeasurementTemplate> saveTemplate({
    String? id,
    required String name,
    required List<String> fields,
    required String actorId,
  });

  Stream<List<Measurement>> watchHistory({
    required String profileId,
    String? templateId,
  });
  Future<List<Measurement>> history({
    required String profileId,
    String? templateId,
  });
  Future<Measurement?> latest({
    required String profileId,
    required String templateId,
  });

  /// Always saves a **new dated version**; never overwrites older records.
  Future<Measurement> saveMeasurement({
    required MeasurementSaveInput input,
    required String actorId,
  });
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) {
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final MapEntry<String, String> entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}
