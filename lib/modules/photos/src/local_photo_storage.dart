import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'photo_models.dart';

/// Stores captured photo bytes on the local device filesystem.
class LocalFilePhotoStorage implements PhotoFileStorage {
  LocalFilePhotoStorage({required this.directory});

  final Directory directory;

  @override
  Future<String> saveLocalBytes({
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final String safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final File file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  @override
  Future<Uint8List?> readLocalBytes(String path) async {
    final File file = File(path);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }
}

/// Persists photo metadata & upload queue as a JSON file so pending uploads
/// survive app restarts.
class JsonFilePhotoQueueStore implements PhotoQueueStore {
  JsonFilePhotoQueueStore({required this.file});

  final File file;

  @override
  Future<List<PhotoRecord>> loadAll() async {
    if (!await file.exists()) return <PhotoRecord>[];
    final String content = await file.readAsString();
    if (content.trim().isEmpty) return <PhotoRecord>[];
    final Object? decoded = jsonDecode(content);
    if (decoded is! List<Object?>) return <PhotoRecord>[];
    return decoded
        .whereType<Map<Object?, Object?>>()
        .map(
          (Map<Object?, Object?> item) =>
              PhotoRecord.fromMap(item.cast<String, Object?>()),
        )
        .toList();
  }

  @override
  Future<void> saveAll(List<PhotoRecord> records) async {
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    final String encoded = jsonEncode(
      records.map((PhotoRecord r) => r.toMap()).toList(),
    );
    await file.writeAsString(encoded, flush: true);
  }
}

/// In-memory file storage for unit/widget tests.
class InMemoryPhotoFileStorage implements PhotoFileStorage {
  final Map<String, Uint8List> _files = <String, Uint8List>{};

  @override
  Future<String> saveLocalBytes({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final String path = 'memory://photos/$fileName';
    _files[path] = Uint8List.fromList(bytes);
    return path;
  }

  @override
  Future<Uint8List?> readLocalBytes(String path) async => _files[path];
}

/// In-memory queue metadata store for unit/widget tests.
class InMemoryPhotoQueueStore implements PhotoQueueStore {
  List<PhotoRecord> _records = <PhotoRecord>[];

  @override
  Future<List<PhotoRecord>> loadAll() async =>
      List<PhotoRecord>.from(_records);

  @override
  Future<void> saveAll(List<PhotoRecord> records) async {
    _records = List<PhotoRecord>.from(records);
  }
}
