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
  Future<List<PhotoRecord>>? _loadingFuture;
  bool _flushing = false;
  bool _flushRequested = false;
  int _idSeq = 0;

  Future<List<PhotoRecord>> _ensureLoaded() {
    if (_cache != null) return Future<List<PhotoRecord>>.value(_cache);
    return _loadingFuture ??= () async {
      final List<PhotoRecord> loaded = await queueStore.loadAll();
      // Recover any records left in `uploading` state from an interrupted run.
      final DateTime now = _clock().toUtc();
      final List<PhotoRecord> normalized = loaded
          .map(
            (PhotoRecord r) => r.uploadStatus == PhotoUploadStatus.uploading
                ? r.copyWith(
                    uploadStatus: PhotoUploadStatus.pending,
                    updatedAt: now,
                  )
                : r,
          )
          .toList();
      _cache = normalized;
      if (normalized.any(
        (PhotoRecord r) =>
            loaded.any((PhotoRecord orig) => orig.id == r.id && orig != r),
      )) {
        await queueStore.saveAll(normalized);
      }
      return normalized;
    }();
  }

  Future<void> _persistAndEmit(List<PhotoRecord> records) async {
    _cache = records;
    await queueStore.saveAll(records);
    if (!_controller.isClosed) {
      _controller.add(List<PhotoRecord>.unmodifiable(records));
    }
  }

  Future<void> _updateRecord(
    String id,
    PhotoRecord Function(PhotoRecord current) transform,
  ) async {
    final List<PhotoRecord> latest = List<PhotoRecord>.from(
      await _ensureLoaded(),
    );
    final int idx = latest.indexWhere((PhotoRecord r) => r.id == id);
    if (idx == -1) return;
    latest[idx] = transform(latest[idx]);
    await _persistAndEmit(latest);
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
    final String rawExt = fileExtension.replaceAll('.', '').trim().toLowerCase();
    final String ext = rawExt.isEmpty ? 'jpg' : rawExt;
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
  Future<Uint8List?> readLocalBytes(PhotoRecord record) =>
      fileStorage.readLocalBytes(record.localPath);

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
    if (_flushing) {
      _flushRequested = true;
      return;
    }
    _flushing = true;
    try {
      do {
        _flushRequested = false;
        final List<PhotoRecord> snapshot = List<PhotoRecord>.from(
          await _ensureLoaded(),
        );

        for (final PhotoRecord candidate in snapshot) {
          final List<PhotoRecord> latest = await _ensureLoaded();
          final int idx = latest.indexWhere(
            (PhotoRecord r) => r.id == candidate.id,
          );
          if (idx == -1) continue;
          final PhotoRecord record = latest[idx];

          final bool shouldUpload =
              record.uploadStatus == PhotoUploadStatus.pending ||
              (record.uploadStatus == PhotoUploadStatus.failed &&
                  record.attempts < maxRetries);
          if (!shouldUpload) continue;

          await _updateRecord(
            record.id,
            (PhotoRecord r) => r.copyWith(
              uploadStatus: PhotoUploadStatus.uploading,
              updatedAt: _clock().toUtc(),
            ),
          );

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
            await _updateRecord(
              record.id,
              (PhotoRecord r) => r.copyWith(
                uploadStatus: PhotoUploadStatus.uploaded,
                remoteUrl: remoteUrl,
                attempts: r.attempts + 1,
                clearError: true,
                updatedAt: _clock().toUtc(),
              ),
            );
          } catch (error) {
            await _updateRecord(
              record.id,
              (PhotoRecord r) => r.copyWith(
                uploadStatus: PhotoUploadStatus.failed,
                attempts: r.attempts + 1,
                lastError: error.toString(),
                updatedAt: _clock().toUtc(),
              ),
            );
          }
        }
      } while (_flushRequested);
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
