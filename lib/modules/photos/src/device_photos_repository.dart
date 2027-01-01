import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'local_photo_storage.dart';
import 'photo_models.dart';
import 'photo_upload_service.dart';
import 'r2_photo_object_store.dart';

/// Optional Cloudflare R2 Worker base URL passed at build/run time via
/// `--dart-define=R2_WORKER_URL=https://...`.
const String kR2WorkerUrl = String.fromEnvironment('R2_WORKER_URL');

/// Creates the production on-device [PhotosRepository] backed by:
/// - App documents directory for local image files
/// - Persistent JSON queue file so pending uploads survive restarts
/// - [R2WorkerPhotoObjectStore] for authenticated Cloudflare R2 uploads
Future<PhotosRepository> createDevicePhotosRepository({
  required Future<String?> Function() getAuthToken,
  String r2WorkerUrl = kR2WorkerUrl,
}) async {
  final Directory docsDir = await getApplicationDocumentsDirectory();
  final Directory photosDir = Directory(
    '${docsDir.path}${Platform.pathSeparator}enirem_photos',
  );
  final File queueFile = File(
    '${docsDir.path}${Platform.pathSeparator}enirem_photos_queue.json',
  );

  return PhotoUploadService(
    fileStorage: LocalFilePhotoStorage(directory: photosDir),
    queueStore: JsonFilePhotoQueueStore(file: queueFile),
    objectStore: R2WorkerPhotoObjectStore(
      baseUrl: r2WorkerUrl,
      getAuthToken: getAuthToken,
    ),
  );
}
