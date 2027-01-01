import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'customer_models.dart';
import 'customer_rules.dart';
import 'phone_utils.dart';

/// Callback invoked when a queued offline Firestore write later fails
/// (for example, `permission-denied` after reconnecting).
typedef FirestoreWriteErrorHandler = void Function(
  Object error,
  StackTrace stackTrace,
);

/// Minimal seam over Cloud Firestore operations so [FirestoreCustomersRepository]
/// can be unit tested with never-completing Futures that simulate offline writes.
abstract interface class CustomersFirestoreAdapter {
  Stream<List<Map<String, Object?>>> watchCustomerDocs();
  Future<List<Map<String, Object?>>> getCustomerDocs();
  Future<Map<String, Object?>?> getCustomerDoc(String id);
  Future<List<Map<String, Object?>>> queryCustomersByPhoneNormalized(
    String phoneNormalized,
  );
  String newCustomerId();
  String newProfileId(String customerId);
  Future<void> setCustomerDoc(String id, Map<String, Object?> data);
  Future<void> createCustomerWithDefaultProfile({
    required String customerId,
    required Map<String, Object?> customerData,
    required String profileId,
    required Map<String, Object?> profileData,
  });

  Stream<List<Map<String, Object?>>> watchProfileDocs(String customerId);
  Future<List<Map<String, Object?>>> getProfileDocs(String customerId);
  Future<Map<String, Object?>?> getProfileDoc(
    String customerId,
    String profileId,
  );
  Future<void> setProfileDoc(
    String customerId,
    String profileId,
    Map<String, Object?> data,
  );
}

class _RealCustomersFirestoreAdapter implements CustomersFirestoreAdapter {
  _RealCustomersFirestoreAdapter(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _customersCol =>
      _firestore.collection('customers');

  CollectionReference<Map<String, dynamic>> _profilesCol(String customerId) =>
      _customersCol.doc(customerId).collection('profiles');

  Map<String, Object?> _docToMap(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return <String, Object?>{
      ...data,
      'id': (data['id'] as String?) ?? doc.id,
    };
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> _getOfflineSafe(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get(const GetOptions(source: Source.cache));
    } on FirebaseException {
      return ref.get(const GetOptions(source: Source.serverAndCache));
    }
  }

  @override
  Stream<List<Map<String, Object?>>> watchCustomerDocs() {
    return _customersCol.snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getCustomerDocs() async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _customersCol.get();
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<Map<String, Object?>?> getCustomerDoc(String id) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _getOfflineSafe(_customersCol.doc(id));
    if (!doc.exists) return null;
    return _docToMap(doc);
  }

  @override
  Future<List<Map<String, Object?>>> queryCustomersByPhoneNormalized(
    String phoneNormalized,
  ) async {
    final Query<Map<String, dynamic>> query = _customersCol.where(
      'phoneNormalized',
      isEqualTo: phoneNormalized,
    );
    try {
      final QuerySnapshot<Map<String, dynamic>> cached =
          await query.get(const GetOptions(source: Source.cache));
      if (cached.docs.isNotEmpty) {
        return cached.docs.map(_docToMap).toList();
      }
    } on FirebaseException {
      // Fall through to serverAndCache if cache lookup fails.
    }
    final QuerySnapshot<Map<String, dynamic>> snap =
        await query.get(const GetOptions(source: Source.serverAndCache));
    return snap.docs.map(_docToMap).toList();
  }

  @override
  String newCustomerId() => _customersCol.doc().id;

  @override
  String newProfileId(String customerId) => _profilesCol(customerId).doc().id;

  @override
  Future<void> setCustomerDoc(String id, Map<String, Object?> data) {
    return _customersCol.doc(id).set(data);
  }

  @override
  Future<void> createCustomerWithDefaultProfile({
    required String customerId,
    required Map<String, Object?> customerData,
    required String profileId,
    required Map<String, Object?> profileData,
  }) {
    final WriteBatch batch = _firestore.batch()
      ..set(_customersCol.doc(customerId), customerData)
      ..set(_profilesCol(customerId).doc(profileId), profileData);
    return batch.commit();
  }

  @override
  Stream<List<Map<String, Object?>>> watchProfileDocs(String customerId) {
    return _profilesCol(customerId).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> snap) =>
              snap.docs.map(_docToMap).toList(),
        );
  }

  @override
  Future<List<Map<String, Object?>>> getProfileDocs(String customerId) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _profilesCol(customerId).get();
    return snap.docs.map(_docToMap).toList();
  }

  @override
  Future<Map<String, Object?>?> getProfileDoc(
    String customerId,
    String profileId,
  ) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _getOfflineSafe(_profilesCol(customerId).doc(profileId));
    if (!doc.exists) return null;
    return _docToMap(doc);
  }

  @override
  Future<void> setProfileDoc(
    String customerId,
    String profileId,
    Map<String, Object?> data,
  ) {
    return _profilesCol(customerId).doc(profileId).set(data);
  }
}

/// Cloud Firestore implementation of [CustomersRepository].
///
/// Stores customers in `customers/{customerId}` and profiles in
/// `customers/{customerId}/profiles/{profileId}` so creating a customer and its
/// default profile queues atomically offline in a single [WriteBatch].
///
/// Writes are queued **without awaiting server confirmation** because in Cloud
/// Firestore, `set()` and `batch.commit()` Futures do not resolve while offline.
/// Errors from queued writes are forwarded to [onWriteError].
class FirestoreCustomersRepository implements CustomersRepository {
  FirestoreCustomersRepository({
    FirebaseFirestore? firestore,
    CustomersFirestoreAdapter? adapter,
    DateTime Function()? clock,
    FirestoreWriteErrorHandler? onWriteError,
  }) : _adapter = adapter ??
           _RealCustomersFirestoreAdapter(
             firestore ?? FirebaseFirestore.instance,
           ),
       _clock = clock ?? (() => DateTime.now().toUtc()),
       _onWriteError = onWriteError ?? _defaultWriteErrorHandler;

  final CustomersFirestoreAdapter _adapter;
  final DateTime Function() _clock;
  final FirestoreWriteErrorHandler _onWriteError;

  static void _defaultWriteErrorHandler(Object error, StackTrace stackTrace) {
    debugPrint('FirestoreCustomersRepository write failed: $error');
  }

  /// Queues a Firestore write future without blocking offline callers.
  void _queueWrite(Future<void> write) {
    unawaited(
      write.catchError((Object error, StackTrace stackTrace) {
        _onWriteError(error, stackTrace);
      }),
    );
  }

  Customer _customerFromMap(Map<String, Object?> data) {
    return Customer.fromMap(data, fallbackId: data['id'] as String?);
  }

  CustomerProfile _profileFromMap(
    Map<String, Object?> data,
    String customerId,
  ) {
    return CustomerProfile.fromMap(
      data,
      fallbackId: data['id'] as String?,
      fallbackCustomerId: customerId,
    );
  }

  @override
  Stream<List<Customer>> watchCustomers({bool includeArchived = false}) {
    return _adapter.watchCustomerDocs().map(
          (List<Map<String, Object?>> docs) => filterAndSortCustomers(
            docs.map(_customerFromMap),
            includeArchived: includeArchived,
          ),
        );
  }

  @override
  Future<List<Customer>> search(
    String query, {
    bool includeArchived = false,
  }) async {
    final List<Map<String, Object?>> docs = await _adapter.getCustomerDocs();
    return filterAndSortCustomers(
      docs.map(_customerFromMap),
      query: query,
      includeArchived: includeArchived,
    );
  }

  @override
  Future<Customer?> getById(String id) async {
    final Map<String, Object?>? doc = await _adapter.getCustomerDoc(id);
    if (doc == null) return null;
    return _customerFromMap(doc);
  }

  @override
  Future<Customer?> findByPhone(
    String phone, {
    String? excludeCustomerId,
  }) async {
    final String normalized = normalizePhone(phone);
    if (normalized.isEmpty) return null;

    final List<Map<String, Object?>> docs =
        await _adapter.queryCustomersByPhoneNormalized(normalized);
    return findDuplicateCustomerByPhone(
      docs.map(_customerFromMap),
      phone,
      excludeCustomerId: excludeCustomerId,
    );
  }

  @override
  Future<Customer> saveCustomer({
    String? id,
    required CustomerSaveInput input,
    required String actorId,
  }) async {
    final CustomerSaveInput clean = validateCustomerInput(input);
    final DateTime now = _clock().toUtc();
    final String phoneNormalized = normalizePhone(clean.phone);

    if (id != null) {
      final Map<String, Object?>? existing = await _adapter.getCustomerDoc(id);
      if (existing != null) {
        final Customer updated = _customerFromMap(existing).copyWith(
          name: clean.name,
          phone: clean.phone,
          phoneNormalized: phoneNormalized,
          whatsapp: clean.whatsapp,
          clearWhatsapp: clean.whatsapp == null,
          address: clean.address,
          clearAddress: clean.address == null,
          notes: clean.notes,
          clearNotes: clean.notes == null,
          updatedAt: now,
        );
        _queueWrite(_adapter.setCustomerDoc(id, updated.toMap()));
        return updated;
      }
    }

    final String customerId = id ?? _adapter.newCustomerId();
    final Customer created = Customer(
      id: customerId,
      name: clean.name,
      phone: clean.phone,
      phoneNormalized: phoneNormalized,
      whatsapp: clean.whatsapp,
      address: clean.address,
      notes: clean.notes,
      archived: false,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );

    final String profileId = _adapter.newProfileId(customerId);
    final CustomerProfile defaultProfile = CustomerProfile(
      id: profileId,
      customerId: customerId,
      name: kDefaultProfileName,
      isDefault: true,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );

    _queueWrite(
      _adapter.createCustomerWithDefaultProfile(
        customerId: customerId,
        customerData: created.toMap(),
        profileId: profileId,
        profileData: defaultProfile.toMap(),
      ),
    );

    return created;
  }

  @override
  Future<Customer> setArchived(
    String customerId, {
    required bool archived,
    required String actorId,
  }) async {
    final Map<String, Object?>? doc = await _adapter.getCustomerDoc(customerId);
    if (doc == null) {
      throw CustomerValidationException('Customer $customerId not found.');
    }
    final Customer updated = _customerFromMap(doc).copyWith(
      archived: archived,
      updatedAt: _clock().toUtc(),
    );
    _queueWrite(_adapter.setCustomerDoc(customerId, updated.toMap()));
    return updated;
  }

  @override
  Stream<List<CustomerProfile>> watchProfiles(String customerId) {
    return _adapter.watchProfileDocs(customerId).map(
          (List<Map<String, Object?>> docs) => sortProfiles(
            docs.map(
              (Map<String, Object?> data) => _profileFromMap(data, customerId),
            ),
          ),
        );
  }

  @override
  Future<List<CustomerProfile>> listProfiles(String customerId) async {
    final List<Map<String, Object?>> docs =
        await _adapter.getProfileDocs(customerId);
    return sortProfiles(
      docs.map(
        (Map<String, Object?> data) => _profileFromMap(data, customerId),
      ),
    );
  }

  @override
  Future<CustomerProfile> saveProfile({
    String? id,
    required String customerId,
    required String name,
    bool isDefault = false,
    required String actorId,
  }) async {
    final String cleanName = validateProfileName(name);
    final DateTime now = _clock().toUtc();

    if (id != null) {
      final Map<String, Object?>? existing =
          await _adapter.getProfileDoc(customerId, id);
      if (existing != null) {
        final CustomerProfile updated = _profileFromMap(existing, customerId)
            .copyWith(
          name: cleanName,
          isDefault: isDefault,
          updatedAt: now,
        );
        _queueWrite(
          _adapter.setProfileDoc(customerId, id, updated.toMap()),
        );
        return updated;
      }
    }

    final String profileId = id ?? _adapter.newProfileId(customerId);
    final CustomerProfile created = CustomerProfile(
      id: profileId,
      customerId: customerId,
      name: cleanName,
      isDefault: isDefault,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _queueWrite(
      _adapter.setProfileDoc(customerId, profileId, created.toMap()),
    );
    return created;
  }
}
