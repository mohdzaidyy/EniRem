import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'firestore_customers_repository.dart' show FirestoreWriteErrorHandler;
import 'measurement_models.dart';
import 'measurement_rules.dart';

/// Minimal seam over Cloud Firestore operations for [FirestoreMeasurementsRepository]
/// so unit tests can verify offline writes never block on server confirmation.
abstract interface class MeasurementsFirestoreAdapter {
  Stream<List<Map<String, Object?>>> watchTemplateDocs();
  Future<List<Map<String, Object?>>> getTemplateDocs();
  Future<Map<String, Object?>?> getTemplateDoc(String id);
  String newTemplateId();
  Future<void> setTemplateDoc(String id, Map<String, Object?> data);

  Stream<List<Map<String, Object?>>> watchMeasurementDocs(String profileId);
  Future<List<Map<String, Object?>>> getMeasurementDocs(String profileId);
  String newMeasurementId();
  Future<void> setMeasurementDoc(String id, Map<String, Object?> data);
}

class _RealMeasurementsFirestoreAdapter implements MeasurementsFirestoreAdapter {
  _RealMeasurementsFirestoreAdapter(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _templatesCol =>
      _firestore.collection('measurementTemplates');

  CollectionReference<Map<String, dynamic>> get _measurementsCol =>
      _firestore.collection('measurements');

  Map<String, Object?> _docToMap(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return <String, Object?>{
      ...data,
      'id': (data['id'] as String?) ?? doc.id,
    };
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getOfflineSafe(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get(const GetOptions(source: Source.cache));
    } on FirebaseException {
      return ref.get(const GetOptions(source: Source.serverAndCache));
    }
  }

  @override
  Stream<List<Map<String, Object?>>> watchTemplateDocs() {
    return _templatesCol.snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getTemplateDocs() async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _templatesCol.get(
      const GetOptions(source: Source.serverAndCache),
    );
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<Map<String, Object?>?> getTemplateDoc(String id) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _getOfflineSafe(_templatesCol.doc(id));
    if (!doc.exists) return null;
    return _docToMap(doc);
  }

  @override
  String newTemplateId() => _templatesCol.doc().id;

  @override
  Future<void> setTemplateDoc(String id, Map<String, Object?> data) {
    return _templatesCol.doc(id).set(data);
  }

  @override
  Stream<List<Map<String, Object?>>> watchMeasurementDocs(String profileId) {
    return _measurementsCol
        .where('profileId', isEqualTo: profileId)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getMeasurementDocs(
    String profileId,
  ) async {
    final Query<Map<String, dynamic>> query = _measurementsCol.where(
      'profileId',
      isEqualTo: profileId,
    );
    try {
      final QuerySnapshot<Map<String, dynamic>> cached = await query.get(
        const GetOptions(source: Source.cache),
      );
      if (cached.docs.isNotEmpty) {
        return cached.docs.map(_docToMap).toList();
      }
    } on FirebaseException {
      // Fall through to serverAndCache if cache lookup fails.
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await query.get(
      const GetOptions(source: Source.serverAndCache),
    );
    return snap.docs.map(_docToMap).toList();
  }

  @override
  String newMeasurementId() => _measurementsCol.doc().id;

  @override
  Future<void> setMeasurementDoc(String id, Map<String, Object?> data) {
    return _measurementsCol.doc(id).set(data);
  }
}

/// Cloud Firestore implementation of [MeasurementsRepository].
///
/// Writes are queued **without awaiting server confirmation** so offline saves
/// return immediately; late write errors are forwarded to [onWriteError].
class FirestoreMeasurementsRepository implements MeasurementsRepository {
  FirestoreMeasurementsRepository({
    FirebaseFirestore? firestore,
    MeasurementsFirestoreAdapter? adapter,
    DateTime Function()? clock,
    FirestoreWriteErrorHandler? onWriteError,
  }) : _adapter =
           adapter ??
           _RealMeasurementsFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? (() => DateTime.now().toUtc()),
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  final MeasurementsFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final FirestoreWriteErrorHandler _onWriteError;

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreMeasurementsRepository write failed: $error');
  }

  void _queueWrite(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  MeasurementTemplate _templateFromMap(Map<String, Object?> data) {
    return MeasurementTemplate.fromMap(data, fallbackId: data['id'] as String?);
  }

  Measurement _measurementFromMap(Map<String, Object?> data) {
    return Measurement.fromMap(data, fallbackId: data['id'] as String?);
  }

  @override
  Stream<List<MeasurementTemplate>> watchTemplates() {
    return _adapter.watchTemplateDocs().map(
          (List<Map<String, Object?>> docs) =>
              sortTemplates(docs.map(_templateFromMap)),
        );
  }

  @override
  Future<List<MeasurementTemplate>> listTemplates() async {
    final List<Map<String, Object?>> docs = await _adapter.getTemplateDocs();
    return sortTemplates(docs.map(_templateFromMap));
  }

  @override
  Future<void> seedDefaultTemplatesIfEmpty({required String actorId}) async {
    final List<Map<String, Object?>> existing =
        await _adapter.getTemplateDocs();
    if (existing.isNotEmpty) return;

    final DateTime now = _clock().toUtc();
    for (final MeasurementTemplate tpl in buildDefaultMeasurementTemplates(
      now: now,
      actorId: actorId,
    )) {
      _queueWrite(_adapter.setTemplateDoc(tpl.id, tpl.toMap()));
    }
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

    if (id != null) {
      final Map<String, Object?>? existing = await _adapter.getTemplateDoc(id);
      if (existing != null) {
        final MeasurementTemplate updated = _templateFromMap(existing).copyWith(
          name: clean.name,
          fields: clean.fields,
          updatedAt: now,
        );
        _queueWrite(_adapter.setTemplateDoc(id, updated.toMap()));
        return updated;
      }
    }

    final String templateId = id ?? _adapter.newTemplateId();
    final MeasurementTemplate created = MeasurementTemplate(
      id: templateId,
      name: clean.name,
      fields: clean.fields,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _queueWrite(_adapter.setTemplateDoc(templateId, created.toMap()));
    return created;
  }

  @override
  Stream<List<Measurement>> watchHistory({
    required String profileId,
    String? templateId,
  }) {
    return _adapter.watchMeasurementDocs(profileId).map(
          (List<Map<String, Object?>> docs) => sortMeasurementsNewestFirst(
            docs.map(_measurementFromMap),
            templateId: templateId,
          ),
        );
  }

  @override
  Future<List<Measurement>> history({
    required String profileId,
    String? templateId,
  }) async {
    final List<Map<String, Object?>> docs = await _adapter.getMeasurementDocs(
      profileId,
    );
    return sortMeasurementsNewestFirst(
      docs.map(_measurementFromMap),
      templateId: templateId,
    );
  }

  @override
  Future<Measurement?> latest({
    required String profileId,
    required String templateId,
  }) async {
    final List<Measurement> versions = await history(
      profileId: profileId,
      templateId: templateId,
    );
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

    // Always creates a new version document ID; old versions are never overwritten.
    final String id = _adapter.newMeasurementId();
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
    _queueWrite(_adapter.setMeasurementDoc(id, created.toMap()));
    return created;
  }
}
