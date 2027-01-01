import 'dart:typed_data';

/// Photo categories from `specs/01-data-model.md`.
enum PhotoType { fabric, defect, inspo, drawing, notebook }

/// Upload lifecycle for a locally stored photo.
enum PhotoUploadStatus { pending, uploading, uploaded, failed }

/// Metadata record for a captured photo (local + optional cloud copy).
class PhotoRecord {
  const PhotoRecord({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.localPath,
    required this.remoteKey,
    required this.contentType,
    required this.uploadStatus,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.remoteUrl,
    this.attempts = 0,
    this.lastError,
  });

  final String id;

  /// ID of the measurement or order item this photo belongs to.
  final String ownerId;
  final PhotoType type;
  final String localPath;
  final String remoteKey;
  final String contentType;
  final PhotoUploadStatus uploadStatus;
  final String? remoteUrl;
  final int attempts;
  final String? lastError;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  bool get isUploaded =>
      uploadStatus == PhotoUploadStatus.uploaded &&
      remoteUrl != null &&
      remoteUrl!.isNotEmpty;

  /// Human-readable status shown in UI (`02-business-rules.md`).
  String get statusLabel => switch (uploadStatus) {
    PhotoUploadStatus.uploaded => 'Uploaded',
    PhotoUploadStatus.uploading => 'Uploading...',
    PhotoUploadStatus.pending || PhotoUploadStatus.failed => 'Not yet uploaded',
  };

  PhotoRecord copyWith({
    String? localPath,
    PhotoUploadStatus? uploadStatus,
    String? remoteUrl,
    int? attempts,
    String? lastError,
    bool clearError = false,
    DateTime? updatedAt,
  }) {
    return PhotoRecord(
      id: id,
      ownerId: ownerId,
      type: type,
      localPath: localPath ?? this.localPath,
      remoteKey: remoteKey,
      contentType: contentType,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      remoteUrl: remoteUrl ?? this.remoteUrl,
      attempts: attempts ?? this.attempts,
      lastError: clearError ? null : (lastError ?? this.lastError),
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'ownerId': ownerId,
      'type': type.name,
      'localPath': localPath,
      'remoteKey': remoteKey,
      'contentType': contentType,
      'uploadStatus': uploadStatus.name,
      'remoteUrl': remoteUrl,
      'attempts': attempts,
      'lastError': lastError,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory PhotoRecord.fromMap(Map<String, Object?> map) {
    final String rawType = (map['type'] as String?) ?? PhotoType.fabric.name;
    final PhotoType type = PhotoType.values.firstWhere(
      (PhotoType t) => t.name == rawType,
      orElse: () => PhotoType.fabric,
    );

    final String rawStatus =
        (map['uploadStatus'] as String?) ?? PhotoUploadStatus.pending.name;
    final PhotoUploadStatus status = PhotoUploadStatus.values.firstWhere(
      (PhotoUploadStatus s) => s.name == rawStatus,
      orElse: () => PhotoUploadStatus.pending,
    );

    return PhotoRecord(
      id: (map['id'] as String?) ?? '',
      ownerId: (map['ownerId'] as String?) ?? '',
      type: type,
      localPath: (map['localPath'] as String?) ?? '',
      remoteKey: (map['remoteKey'] as String?) ?? '',
      contentType: (map['contentType'] as String?) ?? 'image/jpeg',
      uploadStatus: status,
      remoteUrl: map['remoteUrl'] as String?,
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      lastError: map['lastError'] as String?,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}

/// Local file storage seam (device disk in production, in-memory in tests).
abstract interface class PhotoFileStorage {
  Future<String> saveLocalBytes({
    required String fileName,
    required Uint8List bytes,
  });

  Future<Uint8List?> readLocalBytes(String path);
}

/// Persistent metadata queue store so pending uploads survive app restarts.
abstract interface class PhotoQueueStore {
  Future<List<PhotoRecord>> loadAll();
  Future<void> saveAll(List<PhotoRecord> records);
}

/// Remote object store adapter (Cloudflare R2 via Worker proxy, or future Firebase Storage).
abstract interface class PhotoObjectStore {
  Future<String> upload({
    required String key,
    required Uint8List bytes,
    required String contentType,
  });

  String? remoteUrlForKey(String key);
}

/// Public interface consumed by UI screens (matches `06-architecture.md`).
abstract interface class PhotosRepository {
  /// Saves bytes locally immediately, queues cloud upload without blocking,
  /// and returns the new [PhotoRecord].
  Future<PhotoRecord> add({
    required String ownerId,
    required PhotoType type,
    required Uint8List bytes,
    required String actorId,
    String fileExtension = 'jpg',
    String contentType = 'image/jpeg',
  });

  /// Returns the remote URL if uploaded, otherwise the local file path.
  String urlFor(PhotoRecord record);

  /// Reads the local bytes for [record], or null if unavailable.
  Future<Uint8List?> readLocalBytes(PhotoRecord record);

  Future<List<PhotoRecord>> listFor(String ownerId);
  Stream<List<PhotoRecord>> watchFor(String ownerId);
  Stream<List<PhotoRecord>> watchQueue();

  /// Uploads pending/retryable photos. Safe to call on app start and reconnect.
  Future<void> flushQueue();

  /// Resets failed records (including those at max retries) and flushes.
  Future<void> retryFailed();
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) {
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}
