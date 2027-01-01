import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'notification_models.dart';
import 'notification_rules.dart';

/// Callback invoked when a queued offline Firestore write later fails.
typedef NotificationsWriteErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Minimal seam over Cloud Firestore for [FirestoreMessageTemplatesRepository].
abstract interface class NotificationsFirestoreAdapter {
  Stream<List<Map<String, Object?>>> watchCollection(String collection);
  Future<List<Map<String, Object?>>> getCollection(String collection);
  Future<Map<String, Object?>?> getDoc(String collection, String id);
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  );
  Future<void> deleteDoc(String collection, String id);
}

class _RealNotificationsFirestoreAdapter
    implements NotificationsFirestoreAdapter {
  _RealNotificationsFirestoreAdapter(this._firestore);

  final FirebaseFirestore _firestore;

  Map<String, Object?> _docToMap(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return <String, Object?>{
      ...data,
      'id': (data['id'] as String?) ?? doc.id,
    };
  }

  @override
  Stream<List<Map<String, Object?>>> watchCollection(String collection) {
    return _firestore
        .collection(collection)
        .snapshots()
        .map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getCollection(String collection) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _firestore
        .collection(collection)
        .get(const GetOptions(source: Source.serverAndCache));
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<Map<String, Object?>?> getDoc(String collection, String id) async {
    final DocumentReference<Map<String, dynamic>> ref = _firestore
        .collection(collection)
        .doc(id);
    try {
      final DocumentSnapshot<Map<String, dynamic>> cached = await ref.get(
        const GetOptions(source: Source.cache),
      );
      if (cached.exists) return _docToMap(cached);
    } on FirebaseException {
      // Fall through to serverAndCache.
    }
    final DocumentSnapshot<Map<String, dynamic>> doc = await ref.get(
      const GetOptions(source: Source.serverAndCache),
    );
    if (!doc.exists) return null;
    return _docToMap(doc);
  }

  @override
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  ) {
    return _firestore.collection(collection).doc(id).set(data);
  }

  @override
  Future<void> deleteDoc(String collection, String id) {
    return _firestore.collection(collection).doc(id).delete();
  }
}

/// Firestore implementation of [MessageTemplatesRepository].
class FirestoreMessageTemplatesRepository
    implements MessageTemplatesRepository {
  FirestoreMessageTemplatesRepository({
    NotificationsFirestoreAdapter? adapter,
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
    NotificationsWriteErrorHandler? onWriteError,
  }) : _adapter =
           adapter ??
           _RealNotificationsFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? DateTime.now,
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  static const String templatesCollection = 'message_templates';

  final NotificationsFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final NotificationsWriteErrorHandler _onWriteError;
  int _sequence = 0;

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreMessageTemplatesRepository write failed: $error');
  }

  void _queueWrite(Future<void> future) {
    unawaited(
      future.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  List<MessageTemplate> _parseAndSort(List<Map<String, Object?>> docs) {
    final List<MessageTemplate> list = docs.isEmpty
        ? defaultMessageTemplates(_clock().toUtc())
        : docs.map(MessageTemplate.fromMap).toList();
    list.sort((MessageTemplate a, MessageTemplate b) {
      final int byType = a.type.index.compareTo(b.type.index);
      if (byType != 0) return byType;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  @override
  Stream<List<MessageTemplate>> watchTemplates() {
    return _adapter
        .watchCollection(templatesCollection)
        .map(_parseAndSort);
  }

  @override
  Future<List<MessageTemplate>> listTemplates() async {
    final List<Map<String, Object?>> docs = await _adapter.getCollection(
      templatesCollection,
    );
    return _parseAndSort(docs);
  }

  @override
  Future<MessageTemplate> saveTemplate({
    String? id,
    required MessageTemplateType type,
    required String name,
    required String text,
    required String actorId,
  }) async {
    final DateTime now = _clock().toUtc();
    final Map<String, Object?>? existingMap = id != null
        ? await _adapter.getDoc(templatesCollection, id)
        : null;
    final MessageTemplate? existing =
        existingMap != null ? MessageTemplate.fromMap(existingMap) : null;
    final String resolvedId =
        id ?? 'tpl-${now.microsecondsSinceEpoch}-${++_sequence}';
    final MessageTemplate saved = MessageTemplate(
      id: resolvedId,
      type: type,
      name: name.trim(),
      text: text.trim(),
      createdAt: existing?.createdAt ?? now,
      createdBy: existing?.createdBy ?? actorId,
      updatedAt: now,
    );
    _queueWrite(
      _adapter.setDoc(templatesCollection, resolvedId, saved.toMap()),
    );
    return saved;
  }

  @override
  Future<void> deleteTemplate(String id) async {
    _queueWrite(_adapter.deleteDoc(templatesCollection, id));
  }
}
