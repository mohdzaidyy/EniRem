import 'dart:typed_data';

import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/photos/photos.dart';
import 'package:enirem/ui/measurements/measurements_ui.dart';
import 'package:enirem/ui/photos/photos_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePhotoPicker implements PhotoPicker {
  _FakePhotoPicker(this.nextPhoto);

  PickedPhoto? nextPhoto;
  final List<PhotoCaptureSource> calls = <PhotoCaptureSource>[];

  @override
  Future<PickedPhoto?> pick(PhotoCaptureSource source) async {
    calls.add(source);
    return nextPhoto;
  }
}

class _SwitchableObjectStore implements PhotoObjectStore {
  bool online = false;

  @override
  String? remoteUrlForKey(String key) => 'https://r2.enirem.test/photos/$key';

  @override
  Future<String> upload({
    required String key,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (!online) {
      throw const PhotoUploadException('No internet connection');
    }
    return 'https://r2.enirem.test/photos/$key';
  }
}

void main() {
  late DateTime now;
  late CustomerProfile profile;
  late InMemoryMeasurementsRepository measurementsRepo;
  late PhotoUploadService photosRepo;
  late _SwitchableObjectStore objectStore;
  late _FakePhotoPicker picker;

  setUp(() {
    now = DateTime.utc(2027, 1, 1, 10, 0);
    profile = CustomerProfile(
      id: 'prof-1',
      customerId: 'cust-1',
      name: 'Self',
      isDefault: true,
      createdAt: now,
      createdBy: 'enirem.reema@gmail.com',
      updatedAt: now,
    );
    measurementsRepo = InMemoryMeasurementsRepository(clock: () => now);
    objectStore = _SwitchableObjectStore();
    photosRepo = PhotoUploadService(
      fileStorage: InMemoryPhotoFileStorage(),
      queueStore: InMemoryPhotoQueueStore(),
      objectStore: objectStore,
      autoFlushOnAdd: false,
      clock: () => now,
    );
    picker = _FakePhotoPicker(
      PickedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3, 4])),
    );
  });

  tearDown(() async {
    await measurementsRepo.dispose();
    await photosRepo.dispose();
  });

  testWidgets('adds notebook photo from Camera and views it in history & viewer', (
    WidgetTester tester,
  ) async {
    Measurement? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  saved = await Navigator.of(context).push<Measurement>(
                    MaterialPageRoute<Measurement>(
                      builder: (BuildContext context) => MeasurementFormScreen(
                        repository: measurementsRepo,
                        profile: profile,
                        actorId: 'enirem.reema@gmail.com',
                        photosRepository: photosRepo,
                        photoPicker: picker,
                        initialTemplateId: kKameezTemplateId,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Scroll to the Notebook & reference photos card and tap Camera.
    await tester.scrollUntilVisible(
      find.text('Camera'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();

    expect(picker.calls, <PhotoCaptureSource>[PhotoCaptureSource.camera]);
    expect(
      find.descendant(
        of: find.byType(PhotoAttachmentsSection),
        matching: find.text('Not yet uploaded'),
      ),
      findsOneWidget,
    );

    // Also add from Gallery.
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(
      picker.calls,
      <PhotoCaptureSource>[PhotoCaptureSource.camera, PhotoCaptureSource.gallery],
    );
    expect(
      find.descendant(
        of: find.byType(PhotoAttachmentsSection),
        matching: find.text('Not yet uploaded'),
      ),
      findsNWidgets(2),
    );

    // Dismiss the photo-added toast if visible, then save measurement.
    if (find.byTooltip('Dismiss').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Save measurement'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.photos, hasLength(2));

    // Open MeasurementHistoryScreen and verify photos appear with status chip.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: MeasurementHistoryScreen(
          repository: measurementsRepo,
          profile: profile,
          actorId: 'enirem.reema@gmail.com',
          photosRepository: photosRepo,
          photoPicker: picker,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not yet uploaded'), findsNWidgets(2));

    // Tap thumbnail to open full-screen PhotoViewerScreen.
    await tester.tap(find.text('Not yet uploaded').first);
    await tester.pumpAndSettle();

    expect(find.text('Notebook page'), findsOneWidget);
    expect(find.text('Retry upload'), findsOneWidget);
    expect(
      find.text(
        'Saved safely on this phone. Will upload automatically when online.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('retry upload updates status chip to Uploaded when online', (
    WidgetTester tester,
  ) async {
    final PhotoRecord record = await photosRepo.add(
      ownerId: profile.id,
      type: PhotoType.notebook,
      bytes: Uint8List.fromList(<int>[9, 8, 7]),
      actorId: 'reema',
    );
    await photosRepo.flushQueue(); // fails offline

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: StreamBuilder<List<PhotoRecord>>(
              stream: photosRepo.watchFor(profile.id),
              initialData: <PhotoRecord>[record],
              builder: (
                BuildContext context,
                AsyncSnapshot<List<PhotoRecord>> snapshot,
              ) {
                return PhotoAttachmentsSection(
                  photosRepository: photosRepo,
                  photos: snapshot.data ?? const <PhotoRecord>[],
                  onRetryUpload: photosRepo.retryFailed,
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Not yet uploaded'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    objectStore.online = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Uploaded'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });
}
