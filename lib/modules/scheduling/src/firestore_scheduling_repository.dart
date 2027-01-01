import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../orders/orders.dart';
import 'scheduling_models.dart';
import 'scheduling_rules.dart';

/// Callback invoked when a queued offline Firestore write later fails.
typedef SchedulingWriteErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Minimal seam over Cloud Firestore for [FirestoreSchedulingRepository].
abstract interface class SchedulingFirestoreAdapter {
  Stream<Map<String, Object?>?> watchDoc(String collection, String id);
  Future<Map<String, Object?>?> getDoc(String collection, String id);
  Stream<List<Map<String, Object?>>> watchCollection(String collection);
  Future<void> setDoc(
    String collection,
    String id,
    Map<String, Object?> data,
  );
  Future<void> deleteDoc(String collection, String id);
}

class _RealSchedulingFirestoreAdapter implements SchedulingFirestoreAdapter {
  _RealSchedulingFirestoreAdapter(this._firestore);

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
  Stream<Map<String, Object?>?> watchDoc(String collection, String id) {
    return _firestore.collection(collection).doc(id).snapshots().map((
      DocumentSnapshot<Map<String, dynamic>> doc,
    ) {
      if (!doc.exists) return null;
      return _docToMap(doc);
    });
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

/// Cloud Firestore implementation of [SchedulingRepository].
///
/// Writes are queued **without awaiting server confirmation** so offline saves
/// return immediately.
class FirestoreSchedulingRepository implements SchedulingRepository {
  FirestoreSchedulingRepository({
    required this.ordersRepository,
    FirebaseFirestore? firestore,
    SchedulingFirestoreAdapter? adapter,
    DateTime Function()? clock,
    SchedulingWriteErrorHandler? onWriteError,
  }) : _adapter =
           adapter ??
           _RealSchedulingFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? (() => DateTime.now().toUtc()),
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  final OrdersRepository ordersRepository;
  final SchedulingFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final SchedulingWriteErrorHandler _onWriteError;

  static const String _settingsCollection = 'settings';
  static const String _settingsDocId = 'boutique';
  static const String _calendarCollection = 'calendarDays';

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreSchedulingRepository write failed: $error');
  }

  void _queueWrite(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  @override
  Stream<SchedulingSettings> watchSettings() {
    return _adapter.watchDoc(_settingsCollection, _settingsDocId).map((
      Map<String, Object?>? doc,
    ) {
      if (doc == null) return SchedulingSettings.defaults();
      return SchedulingSettings.fromMap(doc);
    });
  }

  @override
  Future<SchedulingSettings> getSettings() async {
    final Map<String, Object?>? doc = await _adapter.getDoc(
      _settingsCollection,
      _settingsDocId,
    );
    if (doc == null) return SchedulingSettings.defaults();
    return SchedulingSettings.fromMap(doc);
  }

  @override
  Future<SchedulingSettings> saveSettings({
    required int dailySuitLimit,
    required String reminderTime,
    required String actorId,
  }) async {
    validateSchedulingSettings(
      dailySuitLimit: dailySuitLimit,
      reminderTime: reminderTime,
    );
    final SchedulingSettings saved = SchedulingSettings(
      dailySuitLimit: dailySuitLimit,
      reminderTime: reminderTime.trim(),
      updatedAt: _clock().toUtc(),
      updatedBy: actorId,
    );
    _queueWrite(
      _adapter.setDoc(_settingsCollection, _settingsDocId, saved.toMap()),
    );
    return saved;
  }

  @override
  Stream<List<CalendarDay>> watchCalendarDays() {
    return _adapter.watchCollection(_calendarCollection).map((
      List<Map<String, Object?>> docs,
    ) {
      final List<CalendarDay> list = docs
          .map((Map<String, Object?> d) => CalendarDay.fromMap(d))
          .toList();
      list.sort(
        (CalendarDay a, CalendarDay b) => a.dateKey.compareTo(b.dateKey),
      );
      return list;
    });
  }

  @override
  Future<CalendarDay?> getDay(DateTime date) async {
    final String key = formatDateKey(date);
    final Map<String, Object?>? doc = await _adapter.getDoc(
      _calendarCollection,
      key,
    );
    if (doc == null) return null;
    return CalendarDay.fromMap(doc, fallbackId: key);
  }

  @override
  Future<CalendarDay> markDay({
    required DateTime date,
    required CalendarDayType type,
    String? note,
    required String actorId,
  }) async {
    final String key = formatDateKey(date);
    final DateTime now = _clock().toUtc();
    final DateTime dateOnly = dateOnlyLocal(date);
    final String? cleanNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : null;

    final CalendarDay? existing = await getDay(date);
    final CalendarDay saved = existing != null
        ? existing.copyWith(
            type: type,
            note: cleanNote,
            clearNote: cleanNote == null,
            updatedAt: now,
          )
        : CalendarDay(
            id: key,
            dateKey: key,
            date: DateTime.utc(dateOnly.year, dateOnly.month, dateOnly.day),
            type: type,
            note: cleanNote,
            createdAt: now,
            createdBy: actorId,
            updatedAt: now,
          );
    _queueWrite(_adapter.setDoc(_calendarCollection, key, saved.toMap()));
    return saved;
  }

  @override
  Future<void> clearDay(DateTime date) async {
    _queueWrite(_adapter.deleteDoc(_calendarCollection, formatDateKey(date)));
  }

  @override
  Future<DayLoad> loadFor(DateTime date) async {
    final List<OrderAggregate> open = await ordersRepository.pending();
    final List<OrderAggregate> closed = await ordersRepository.history();
    final SchedulingSettings settings = await getSettings();
    final CalendarDay? marked = await getDay(date);
    return computeDayLoad(
      date: date,
      orders: <OrderAggregate>[...open, ...closed],
      dailySuitLimit: settings.dailySuitLimit,
      calendarDay: marked,
    );
  }

  @override
  Future<DateCheckResult> checkDeliveryDate({
    required DateTime date,
    int additionalSuits = 0,
    bool isNewItem = true,
    DateTime? today,
  }) async {
    final DayLoad load = await loadFor(date);
    return evaluateDeliveryDate(
      load: load,
      additionalSuits: additionalSuits,
      isNewItem: isNewItem,
      today: today ?? _clock(),
    );
  }
}
