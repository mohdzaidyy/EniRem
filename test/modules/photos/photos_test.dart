import 'dart:io';
import 'dart:typed_data';

import 'package:enirem/modules/photos/photos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _ToggleableObjectStore implements PhotoObjectStore {
  bool isOnline = false;
  final List<String> uploadedKeys = <String>[];

  @override
  String? remoteUrlForKey(String key) => 'https://r2.enirem.test/photos/$key';

  @override
  Future<String> upload({
    required String key,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (!isOnline) {
      throw const PhotoUploadException('Offline: no connection');
    }
    uploadedKeys.add(key);
    return 'https://r2.enirem.test/photos/$key';
  }
}

void main() {
  final Uint8List sampleBytes = Uint8List.fromList(<int>[1, 2, 3, 4, 5]);

  group('Offline photo queue & reconnect upload', () {
    test('saves locally offline as Not yet uploaded and uploads after reconnect', () async {
      final InMemoryPhotoFileStorage files = InMemoryPhotoFileStorage();
      final InMemoryPhotoQueueStore queue = InMemoryPhotoQueueStore();
      final _ToggleableObjectStore store = _ToggleableObjectStore()
        ..isOnline = false;

      final PhotoUploadService service = PhotoUploadService(
        fileStorage: files,
        queueStore: queue,
        objectStore: store,
        autoFlushOnAdd: false,
        clock: () => DateTime.utc(2027, 1, 1, 9, 0),
      );
      addTearDown(service.dispose);

      // Add while offline: saved locally, pending upload.
      final PhotoRecord added = await service.add(
        ownerId: 'meas-1',
        type: PhotoType.notebook,
        bytes: sampleBytes,
        actorId: 'enirem.reema@gmail.com',
      );

      expect(added.uploadStatus, PhotoUploadStatus.pending);
      expect(added.statusLabel, 'Not yet uploaded');
      expect(service.urlFor(added), added.localPath);

      // Attempt flush while offline: transitions to failed, keeps local path.
      await service.flushQueue();
      final PhotoRecord afterOfflineFlush =
          (await service.listFor('meas-1')).single;
      expect(afterOfflineFlush.uploadStatus, PhotoUploadStatus.failed);
      expect(afterOfflineFlush.attempts, 1);
      expect(afterOfflineFlush.statusLabel, 'Not yet uploaded');
      expect(store.uploadedKeys, isEmpty);

      // Reconnect and flush: uploads queued photo and updates remoteUrl.
      store.isOnline = true;
      await service.flushQueue();

      final PhotoRecord afterOnlineFlush =
          (await service.listFor('meas-1')).single;
      expect(afterOnlineFlush.uploadStatus, PhotoUploadStatus.uploaded);
      expect(afterOnlineFlush.isUploaded, isTrue);
      expect(afterOnlineFlush.statusLabel, 'Uploaded');
      expect(afterOnlineFlush.lastError, isNull);
      expect(
        service.urlFor(afterOnlineFlush),
        'https://r2.enirem.test/photos/${added.remoteKey}',
      );
      expect(store.uploadedKeys, <String>[added.remoteKey]);
    });

    test('persists local bytes and JSON queue across restart', () async {
      final Directory tempDir = await Directory.systemTemp.createTemp(
        'enirem_photos_test_',
      );
      addTearDown(() => tempDir.delete(recursive: true));

      final LocalFilePhotoStorage files = LocalFilePhotoStorage(
        directory: Directory('${tempDir.path}/photos'),
      );
      final JsonFilePhotoQueueStore queue = JsonFilePhotoQueueStore(
        file: File('${tempDir.path}/queue.json'),
      );
      final _ToggleableObjectStore store = _ToggleableObjectStore()
        ..isOnline = false;

      final PhotoUploadService firstSession = PhotoUploadService(
        fileStorage: files,
        queueStore: queue,
        objectStore: store,
        autoFlushOnAdd: false,
      );
      final PhotoRecord saved = await firstSession.add(
        ownerId: 'item-1',
        type: PhotoType.fabric,
        bytes: sampleBytes,
        actorId: 'uzair',
      );
      await firstSession.dispose();

      // Simulate fresh app restart reading from disk.
      store.isOnline = true;
      final PhotoUploadService restartedSession = PhotoUploadService(
        fileStorage: files,
        queueStore: queue,
        objectStore: store,
        autoFlushOnAdd: false,
      );
      addTearDown(restartedSession.dispose);

      final List<PhotoRecord> loaded = await restartedSession.listFor('item-1');
      expect(loaded, hasLength(1));
      expect(loaded.single.id, saved.id);
      expect(loaded.single.uploadStatus, PhotoUploadStatus.pending);

      await restartedSession.flushQueue();
      final PhotoRecord uploaded =
          (await restartedSession.listFor('item-1')).single;
      expect(uploaded.uploadStatus, PhotoUploadStatus.uploaded);
      expect(store.uploadedKeys, hasLength(1));
    });

    test('stops auto-retrying after maxRetries until retryFailed is called', () async {
      final InMemoryPhotoFileStorage files = InMemoryPhotoFileStorage();
      final InMemoryPhotoQueueStore queue = InMemoryPhotoQueueStore();
      final _ToggleableObjectStore store = _ToggleableObjectStore()
        ..isOnline = false;

      final PhotoUploadService service = PhotoUploadService(
        fileStorage: files,
        queueStore: queue,
        objectStore: store,
        maxRetries: 2,
        autoFlushOnAdd: false,
      );
      addTearDown(service.dispose);

      await service.add(
        ownerId: 'meas-2',
        type: PhotoType.defect,
        bytes: sampleBytes,
        actorId: 'reema',
      );

      await service.flushQueue(); // attempt 1
      await service.flushQueue(); // attempt 2 (hits maxRetries)
      await service.flushQueue(); // skipped

      final PhotoRecord stuck = (await service.listFor('meas-2')).single;
      expect(stuck.attempts, 2);

      store.isOnline = true;
      await service.flushQueue(); // still skipped until retryFailed
      expect(store.uploadedKeys, isEmpty);

      await service.retryFailed();
      final PhotoRecord recovered = (await service.listFor('meas-2')).single;
      expect(recovered.uploadStatus, PhotoUploadStatus.uploaded);
      expect(store.uploadedKeys, hasLength(1));
    });
  });

  group('R2WorkerPhotoObjectStore', () {
    test('sends authenticated PUT request with content type', () async {
      late http.Request captured;
      final MockClient client = MockClient((http.Request req) async {
        captured = req;
        return http.Response('ok', 200);
      });

      final R2WorkerPhotoObjectStore store = R2WorkerPhotoObjectStore(
        baseUrl: 'https://enirem-photos.example.workers.dev/',
        getAuthToken: () async => 'firebase-id-token-123',
        client: client,
      );

      final String url = await store.upload(
        key: 'meas-1/notebook/p1.jpg',
        bytes: sampleBytes,
        contentType: 'image/jpeg',
      );

      expect(
        url,
        'https://enirem-photos.example.workers.dev/photos/meas-1/notebook/p1.jpg',
      );
      expect(captured.method, 'PUT');
      expect(
        captured.headers['Authorization'],
        'Bearer firebase-id-token-123',
      );
      expect(captured.headers['Content-Type'], 'image/jpeg');
      expect(captured.bodyBytes, sampleBytes);
    });

    test('throws PhotoUploadException on non-2xx or missing token', () async {
      final MockClient failingClient = MockClient(
        (http.Request _) async => http.Response('forbidden', 403),
      );
      final R2WorkerPhotoObjectStore store = R2WorkerPhotoObjectStore(
        baseUrl: 'https://enirem-photos.example.workers.dev',
        getAuthToken: () async => 'tok',
        client: failingClient,
      );
      await expectLater(
        store.upload(key: 'a.jpg', bytes: sampleBytes, contentType: 'image/jpeg'),
        throwsA(isA<PhotoUploadException>()),
      );

      final R2WorkerPhotoObjectStore unauth = R2WorkerPhotoObjectStore(
        baseUrl: 'https://enirem-photos.example.workers.dev',
        getAuthToken: () async => null,
        client: failingClient,
      );
      await expectLater(
        unauth.upload(key: 'a.jpg', bytes: sampleBytes, contentType: 'image/jpeg'),
        throwsA(isA<PhotoUploadException>()),
      );
    });
  });
}
