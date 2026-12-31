import 'package:cloud_firestore/cloud_firestore.dart';

import 'customer_models.dart';
import 'customer_rules.dart';
import 'phone_utils.dart';

/// Cloud Firestore implementation of [CustomersRepository].
///
/// Stores customers in `customers/{customerId}` and profiles in
/// `customers/{customerId}/profiles/{profileId}` so creating a customer and its
/// default profile commits atomically offline in a single [WriteBatch].
class FirestoreCustomersRepository implements CustomersRepository {
  FirestoreCustomersRepository({
    FirebaseFirestore? firestore,
    DateTime Function()? clock,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _clock = clock ?? (() => DateTime.now().toUtc());

  final FirebaseFirestore _firestore;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _customersCol =>
      _firestore.collection('customers');

  CollectionReference<Map<String, dynamic>> _profilesCol(String customerId) =>
      _customersCol.doc(customerId).collection('profiles');

  Customer _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return Customer.fromMap(data, fallbackId: doc.id);
  }

  CustomerProfile _profileFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
    String customerId,
  ) {
    final Map<String, Object?> data =
        doc.data()?.cast<String, Object?>() ?? <String, Object?>{};
    return CustomerProfile.fromMap(
      data,
      fallbackId: doc.id,
      fallbackCustomerId: customerId,
    );
  }

  @override
  Stream<List<Customer>> watchCustomers({bool includeArchived = false}) {
    return _customersCol.snapshots().map((
      QuerySnapshot<Map<String, dynamic>> snap,
    ) {
      return filterAndSortCustomers(
        snap.docs.map(_fromDoc),
        includeArchived: includeArchived,
      );
    });
  }

  @override
  Future<List<Customer>> search(
    String query, {
    bool includeArchived = false,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _customersCol.get();
    return filterAndSortCustomers(
      snap.docs.map(_fromDoc),
      query: query,
      includeArchived: includeArchived,
    );
  }

  @override
  Future<Customer?> getById(String id) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _customersCol.doc(id).get();
    if (!doc.exists) return null;
    return _fromDoc(doc);
  }

  @override
  Future<Customer?> findByPhone(
    String phone, {
    String? excludeCustomerId,
  }) async {
    final String normalized = normalizePhone(phone);
    if (normalized.isEmpty) return null;

    final QuerySnapshot<Map<String, dynamic>> snap = await _customersCol
        .where('phoneNormalized', isEqualTo: normalized)
        .get();
    return findDuplicateCustomerByPhone(
      snap.docs.map(_fromDoc),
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
      final DocumentReference<Map<String, dynamic>> ref = _customersCol.doc(id);
      final DocumentSnapshot<Map<String, dynamic>> existing = await ref.get();
      if (existing.exists) {
        final Customer updated = _fromDoc(existing).copyWith(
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
        await ref.set(updated.toMap());
        return updated;
      }
    }

    final DocumentReference<Map<String, dynamic>> customerRef =
        id != null ? _customersCol.doc(id) : _customersCol.doc();
    final Customer created = Customer(
      id: customerRef.id,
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

    final DocumentReference<Map<String, dynamic>> profileRef =
        _profilesCol(customerRef.id).doc();
    final CustomerProfile defaultProfile = CustomerProfile(
      id: profileRef.id,
      customerId: customerRef.id,
      name: kDefaultProfileName,
      isDefault: true,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );

    final WriteBatch batch = _firestore.batch()
      ..set(customerRef, created.toMap())
      ..set(profileRef, defaultProfile.toMap());
    await batch.commit();

    return created;
  }

  @override
  Future<Customer> setArchived(
    String customerId, {
    required bool archived,
    required String actorId,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _customersCol.doc(customerId);
    final DocumentSnapshot<Map<String, dynamic>> doc = await ref.get();
    if (!doc.exists) {
      throw CustomerValidationException('Customer $customerId not found.');
    }
    final Customer updated = _fromDoc(doc).copyWith(
      archived: archived,
      updatedAt: _clock().toUtc(),
    );
    await ref.set(updated.toMap());
    return updated;
  }

  @override
  Stream<List<CustomerProfile>> watchProfiles(String customerId) {
    return _profilesCol(customerId).snapshots().map((
      QuerySnapshot<Map<String, dynamic>> snap,
    ) {
      return sortProfiles(
        snap.docs.map(
          (DocumentSnapshot<Map<String, dynamic>> doc) =>
              _profileFromDoc(doc, customerId),
        ),
      );
    });
  }

  @override
  Future<List<CustomerProfile>> listProfiles(String customerId) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _profilesCol(customerId).get();
    return sortProfiles(
      snap.docs.map(
        (DocumentSnapshot<Map<String, dynamic>> doc) =>
            _profileFromDoc(doc, customerId),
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
    final CollectionReference<Map<String, dynamic>> col =
        _profilesCol(customerId);

    if (id != null) {
      final DocumentReference<Map<String, dynamic>> ref = col.doc(id);
      final DocumentSnapshot<Map<String, dynamic>> existing = await ref.get();
      if (existing.exists) {
        final CustomerProfile updated = _profileFromDoc(existing, customerId)
            .copyWith(
          name: cleanName,
          isDefault: isDefault,
          updatedAt: now,
        );
        await ref.set(updated.toMap());
        return updated;
      }
    }

    final DocumentReference<Map<String, dynamic>> ref =
        id != null ? col.doc(id) : col.doc();
    final CustomerProfile created = CustomerProfile(
      id: ref.id,
      customerId: customerId,
      name: cleanName,
      isDefault: isDefault,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    await ref.set(created.toMap());
    return created;
  }
}
