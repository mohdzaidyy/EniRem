import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'photo_models.dart';

/// Thrown when remote object storage upload fails.
class PhotoUploadException implements Exception {
  const PhotoUploadException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => statusCode != null
      ? 'PhotoUploadException($statusCode): $message'
      : 'PhotoUploadException: $message';
}

/// Uploads and addresses photos via a **Cloudflare Worker backed by Cloudflare R2**.
///
/// Using a Worker proxy keeps R2 secret keys out of the Android APK and public repo.
/// Pass the deployed Worker base URL via `--dart-define=R2_WORKER_URL=...`.
class R2WorkerPhotoObjectStore implements PhotoObjectStore {
  R2WorkerPhotoObjectStore({
    required this.baseUrl,
    required this.getAuthToken,
    http.Client? client,
  }) : _client = client ?? http.Client();

  /// Base URL of the Cloudflare Worker (no trailing slash needed).
  final String baseUrl;

  /// Returns a verified Firebase ID token for the signed-in owner.
  final Future<String?> Function() getAuthToken;

  final http.Client _client;

  Uri _objectUri(String key) {
    final String normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final String normalizedKey = key.startsWith('/') ? key.substring(1) : key;
    return Uri.parse('$normalizedBase/photos/$normalizedKey');
  }

  @override
  String? remoteUrlForKey(String key) {
    if (baseUrl.trim().isEmpty) return null;
    return _objectUri(key).toString();
  }

  @override
  Future<String> upload({
    required String key,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (baseUrl.trim().isEmpty) {
      throw const PhotoUploadException(
        'Cloudflare R2 Worker URL is not configured yet.',
      );
    }

    final String? token = await getAuthToken();
    if (token == null || token.isEmpty) {
      throw const PhotoUploadException('Sign in required to upload photos.');
    }

    final Uri uri = _objectUri(key);
    final http.Response response = await _client.put(
      uri,
      headers: <String, String>{
        'Authorization': 'Bearer $token',
        'Content-Type': contentType,
      },
      body: bytes,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PhotoUploadException(
        'Upload failed for $key',
        statusCode: response.statusCode,
      );
    }

    return uri.toString();
  }
}
