import 'dart:async';

import 'package:enirem/modules/customers/customers.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeMeasurementsAdapter implements MeasurementsFirestoreAdapter {
  final Map<String, Map<String, Object?>> templates =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Object?>> measurements =
      <String, Map<String, Object?>>{};
  final List<Completer<void>> pendingWrites = <Completer<void>>[];
  int _seq = 0;

  Future<void> _track() {
    final Completer<void> completer = Completer<void>();
    pendingWrites.add(completer);
    return completer.future;
  }

  @override
  Future<List<Map<String, Object?>>> getMeasurementDocs(
    String profileId,
  ) async {
    return measurements.values
        .where((Map<String, Object?> d) => d['profileId'] == profileId)
        .toList();
  }

  @override
  Future<Map<String, Object?>?> getTemplateDoc(String id) async =>
      templates[id];

  @override
  Future<List<Map<String, Object?>>> getTemplateDocs() async =>
      templates.values.toList();

  @override
  String newMeasurementId() => 'm-${++_seq}';

  @override
  String newTemplateId() => 't-${++_seq}';

  @override
  Future<void> setMeasurementDoc(String id, Map<String, Object?> data) {
    measurements[id] = data;
    return _track();
  }

  @override
  Future<void> setTemplateDoc(String id, Map<String, Object?> data) {
    templates[id] = data;
    return _track();
  }

  @override
  Stream<List<Map<String, Object?>>> watchMeasurementDocs(String profileId) =>
      Stream<List<Map<String, Object?>>>.value(
        measurements.values
            .where((Map<String, Object?> d) => d['profileId'] == profileId)
            .toList(),
      );

  @override
  Stream<List<Map<String, Object?>>> watchTemplateDocs() =>
      Stream<List<Map<String, Object?>>>.value(templates.values.toList());
}

void main() {
  group('Measurement templates', () {
    test('seeds Kameez and Bottom defaults with exact spec fields', () async {
      final InMemoryMeasurementsRepository repo =
          InMemoryMeasurementsRepository(
            clock: () => DateTime.utc(2027, 1, 1, 9, 0),
          );
      addTearDown(repo.dispose);

      final List<MeasurementTemplate> templates = await repo.listTemplates();
      expect(templates, hasLength(2));

      final MeasurementTemplate kameez = templates.firstWhere(
        (MeasurementTemplate t) => t.id == kKameezTemplateId,
      );
      expect(kameez.name, 'Kameez');
      expect(kameez.fields, <String>[
        'Length',
        'Chest',
        'Waist',
        'Hip',
        'Chak',
        'Sleeve',
        'Daman',
        'Neck',
      ]);

      final MeasurementTemplate bottom = templates.firstWhere(
        (MeasurementTemplate t) => t.id == kBottomTemplateId,
      );
      expect(bottom.name, 'Bottom (pant/salwar)');
      expect(bottom.fields, <String>['Length', 'Thigh', 'Mori', 'Elastic']);
    });

    test('owner can add custom Blouse template with deduplicated fields', () async {
      final InMemoryMeasurementsRepository repo =
          InMemoryMeasurementsRepository();
      addTearDown(repo.dispose);

      final MeasurementTemplate blouse = await repo.saveTemplate(
        name: '  Blouse  ',
        fields: <String>['Length', 'Chest', 'chest', '  ', 'Neck'],
        actorId: 'enirem.reema@gmail.com',
      );

      expect(blouse.name, 'Blouse');
      expect(blouse.fields, <String>['Length', 'Chest', 'Neck']);

      await expectLater(
        repo.saveTemplate(name: '  ', fields: <String>['Length'], actorId: 'a'),
        throwsA(isA<MeasurementValidationException>()),
      );
      await expectLater(
        repo.saveTemplate(name: 'Lehenga', fields: <String>['  '], actorId: 'a'),
        throwsA(isA<MeasurementValidationException>()),
      );
    });
  });

  group('Versioned measurements', () {
    test('re-measuring keeps old version intact and updates latest', () async {
      DateTime now = DateTime.utc(2027, 1, 1, 10, 0);
      final InMemoryMeasurementsRepository repo =
          InMemoryMeasurementsRepository(clock: () => now);
      addTearDown(repo.dispose);

      final Measurement v1 = await repo.saveMeasurement(
        input: MeasurementSaveInput(
          profileId: 'prof-1',
          templateId: kKameezTemplateId,
          values: const <String, String>{
            'Length': '42',
            'Chest': '36 1/2',
            'Neck': '16/9',
            'Blank': '   ',
          },
          note: 'Slightly loose',
          date: now,
          sampleGarmentGiven: true,
        ),
        actorId: 'enirem.reema@gmail.com',
      );

      // Free text like "16/9" and "36 1/2" is stored verbatim; blank dropped.
      expect(v1.values['Chest'], '36 1/2');
      expect(v1.values['Neck'], '16/9');
      expect(v1.values.containsKey('Blank'), isFalse);
      expect(v1.sampleGarmentGiven, isTrue);

      now = DateTime.utc(2027, 1, 15, 11, 0);
      final Measurement v2 = await repo.saveMeasurement(
        input: MeasurementSaveInput(
          profileId: 'prof-1',
          templateId: kKameezTemplateId,
          values: const <String, String>{
            'Length': '43',
            'Chest': '37 1/4',
            'Neck': '16/9',
          },
          note: 'Updated after fitting',
          date: now,
        ),
        actorId: 'enirem.uzair@gmail.com',
      );

      expect(v2.id, isNot(equals(v1.id)));

      final List<Measurement> versions = await repo.history(
        profileId: 'prof-1',
        templateId: kKameezTemplateId,
      );
      expect(versions, hasLength(2));
      expect(versions.first, equals(v2));
      expect(versions.last, equals(v1));
      expect(versions.last.values['Chest'], '36 1/2');
      expect(versions.last.values['Length'], '42');

      final Measurement? latest = await repo.latest(
        profileId: 'prof-1',
        templateId: kKameezTemplateId,
      );
      expect(latest, equals(v2));
    });

    test('serialization round-trips cleanly via toMap and fromMap', () async {
      final InMemoryMeasurementsRepository repo =
          InMemoryMeasurementsRepository(
            clock: () => DateTime.utc(2027, 1, 1, 9, 0),
          );
      addTearDown(repo.dispose);

      final MeasurementTemplate tpl = (await repo.listTemplates()).first;
      expect(MeasurementTemplate.fromMap(tpl.toMap()), equals(tpl));

      final Measurement saved = await repo.saveMeasurement(
        input: const MeasurementSaveInput(
          profileId: 'prof-1',
          templateId: kKameezTemplateId,
          values: <String, String>{'Neck': '16/9', 'Chest': '36 1/2'},
          note: 'Notebook p.14',
          photos: <String>['photo-1'],
          sampleGarmentGiven: true,
        ),
        actorId: 'reema',
      );
      expect(Measurement.fromMap(saved.toMap()), equals(saved));
    });
  });

  group('FirestoreMeasurementsRepository offline safety', () {
    test('seed, saveTemplate, and saveMeasurement return immediately offline', () async {
      final _FakeMeasurementsAdapter adapter = _FakeMeasurementsAdapter();
      final List<Object> errors = <Object>[];
      final FirestoreMeasurementsRepository repo =
          FirestoreMeasurementsRepository(
            adapter: adapter,
            clock: () => DateTime.utc(2027, 1, 1, 9, 0),
            onWriteError: (Object error, StackTrace _) => errors.add(error),
          );

      await repo
          .seedDefaultTemplatesIfEmpty(actorId: 'reema')
          .timeout(const Duration(milliseconds: 200));
      expect(adapter.pendingWrites, hasLength(2));

      final MeasurementTemplate blouse = await repo
          .saveTemplate(
            name: 'Blouse',
            fields: const <String>['Length', 'Chest'],
            actorId: 'reema',
          )
          .timeout(const Duration(milliseconds: 200));
      expect(blouse.name, 'Blouse');

      final Measurement saved = await repo
          .saveMeasurement(
            input: const MeasurementSaveInput(
              profileId: 'prof-1',
              templateId: kKameezTemplateId,
              values: <String, String>{'Neck': '16/9'},
            ),
            actorId: 'reema',
          )
          .timeout(const Duration(milliseconds: 200));
      expect(saved.values['Neck'], '16/9');
      expect(adapter.pendingWrites, hasLength(4));
      expect(
        adapter.pendingWrites.every((Completer<void> c) => !c.isCompleted),
        isTrue,
      );

      // Late server failure is forwarded to onWriteError.
      adapter.pendingWrites.last.completeError(StateError('permission-denied'));
      await Future<void>.delayed(Duration.zero);
      expect(errors, hasLength(1));
      expect(errors.single.toString(), contains('permission-denied'));
    });
  });
}
