import 'dart:async';
import 'dart:typed_data';

import 'photo_models.dart';

/// Offline-first photo repository with local storage and a persistent retry queue.
class PhotoUploadService implements PhotosRepository {
  PhotoUploadService({
    required this.fileStorage,
    required this.queueStore,
    required this.objectStore,
    this.maxRetries = 5,
    DateTime Function()? clock,
    this.autoFlushOnAdd = true,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final PhotoFileStorage fileStorage;
  final PhotoQueueStore queueStore;
  final PhotoObjectStore objectStore;
  final int maxRetries;
  final DateTime Function() _clock;
  final bool autoFlushOnAdd;

  final StreamController<List<PhotoRecord>> _controller =
      StreamController<List<PhotoRecord>>.broadcast();
  List<PhotoRecord>? _cache;
  bool _flushing = false;
  int _idSeq = 0;

  Future<List<PhotoRecord>> _ensureLoaded() async {
    return _cache ??= await queueStore.loadAll();
  }

  Future<void> _persistAndEmit(List<PhotoRecord> records) async {
    _cache = records;
    await queueStore.saveAll(records);
    if (!_controller.isClosed) {
      _controller.add(List<PhotoRecord>.unmodifiable(records));
    }
  }

  @override
  Future<PhotoRecord> add({
    required String ownerId,
    required PhotoType type,
    required Uint8List bytes,
    required String actorId,
    String fileExtension = 'jpg',
    String contentType = 'image/jpeg',
  }) async {
    final DateTime now = _clock().toUtc();
    final String ext = fileExtension.replaceAll('.', '').trim().toLowerCase();
    final String id = 'photo-${now.microsecondsSinceEpoch}-${++_idSeq}';
    final String fileName = '$id.$ext';
    final String remoteKey = '$ownerId/${type.name}/$fileName';

    // Save locally first so photos always work 100% offline.
    final String localPath = await fileStorage.saveLocalBytes(
      fileName: fileName,
      bytes: bytes,
    );

    final PhotoRecord record = PhotoRecord(
      id: id,
      ownerId: ownerId,
      type: type,
      localPath: localPath,
      remoteKey: remoteKey,
      contentType: contentType,
      uploadStatus: PhotoUploadStatus.pending,
      attempts: 0,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );

    final List<PhotoRecord> records = List<PhotoRecord>.from(
      await _ensureLoaded(),
    )..add(record);
    await _persistAndEmit(records);

    if (autoFlushOnAdd) {
      unawaited(flushQueue());
    }
    return record;
  }

  @override
  String urlFor(PhotoRecord record) {
    if (record.isUploaded) {
      return record.remoteUrl!;
    }
    return record.localPath;
  }

  @override
  Future<List<PhotoRecord>> listFor(String ownerId) async {
    final List<PhotoRecord> all = await _ensureLoaded();
    return all.where((PhotoRecord r) => r.ownerId == ownerId).toList();
  }

  @override
  Stream<List<PhotoRecord>> watchFor(String ownerId) async* {
    yield await listFor(ownerId);
    await for (final List<PhotoRecord> all in _controller.stream) {
      yield all.where((PhotoRecord r) => r.ownerId == ownerId).toList();
    }
  }

  @override
  Stream<List<PhotoRecord>> watchQueue() async* {
    yield List<PhotoRecord>.unmodifiable(await _ensureLoaded());
    await for (final List<PhotoRecord> all in _controller.stream) {
      yield all;
    }
  }

  @override
  Future<void> flushQueue() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final List<PhotoRecord> current = List<PhotoRecord>.from(
        await _ensureLoaded(),
      );

      for (int i = 0; i < current.length; i++) {
        final PhotoRecord record = current[i];
        final bool shouldUpload =
            record.uploadStatus == PhotoUploadStatus.pending ||
            (record.uploadStatus == PhotoUploadStatus.failed &&
                record.attempts < maxRetries);
        if (!shouldUpload) continue;

        current[i] = record.copyWith(
          uploadStatus: PhotoUploadStatus.uploading,
          updatedAt: _clock().toUtc(),
        );
        await _persistAndEmit(List<PhotoRecord>.from(current));

        try {
          final Uint8List? bytes = await fileStorage.readLocalBytes(
            record.localPath,
          );
          if (bytes == null) {
            throw StateError('Local photo file missing: ${record.localPath}');
          }

          final String remoteUrl = await objectStore.upload(
            key: record.remoteKey,
            bytes: bytes,
            contentType: record.contentType,
          );
          current[i] = current[i].copyWith(
            uploadStatus: PhotoUploadStatus.uploaded,
            remoteUrl: remoteUrl,
            attempts: record.attempts + 1,
            clearError: true,
            updatedAt: _clock().toUtc(),
          );
        } catch (error) {
          current[i] = current[i].copyWith(
            uploadStatus: PhotoUploadStatus.failed,
            attempts: record.attempts + 1,
            lastError: error.toString(),
            updatedAt: _clock().toUtc(),
          );
        }
        await _persistAndEmit(List<PhotoRecord>.from(current));
      }
    } finally {
      _flushing = false;
    }
  }

  @override
  Future<void> retryFailed() async {
    final List<PhotoRecord> current = List<PhotoRecord>.from(
      await _ensureLoaded(),
    );
    bool changed = false;
    for (int i = 0; i < current.length; i++) {
      if (current[i].uploadStatus == PhotoUploadStatus.failed) {
        current[i] = current[i].copyWith(
          uploadStatus: PhotoUploadStatus.pending,
          attempts: 0,
          clearError: true,
          updatedAt: _clock().toUtc(),
        );
        changed = true;
      }
    }
    if (changed) {
      await _persistAndEmit(current);
    }
    await flushQueue();
  }

  Future<void> dispose() => _controller.close();
}
