import 'dart:async';

import 'customer_models.dart';
import 'customer_rules.dart';
import 'phone_utils.dart';

/// Deterministic in-memory [CustomersRepository] for tests and previews.
class InMemoryCustomersRepository implements CustomersRepository {
  InMemoryCustomersRepository({DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final DateTime Function() _clock;
  final Map<String, Customer> _customers = <String, Customer>{};
  final Map<String, Map<String, CustomerProfile>> _profiles =
      <String, Map<String, CustomerProfile>>{};
  final StreamController<void> _customerChanges =
      StreamController<void>.broadcast();
  final StreamController<String> _profileChanges =
      StreamController<String>.broadcast();
  int _counter = 0;

  String _nextId(String prefix) {
    _counter += 1;
    return '$prefix-$_counter';
  }

  @override
  Stream<List<Customer>> watchCustomers({bool includeArchived = false}) async* {
    yield filterAndSortCustomers(
      _customers.values,
      includeArchived: includeArchived,
    );
    await for (final void _ in _customerChanges.stream) {
      yield filterAndSortCustomers(
        _customers.values,
        includeArchived: includeArchived,
      );
    }
  }

  @override
  Future<List<Customer>> search(
    String query, {
    bool includeArchived = false,
  }) async {
    return filterAndSortCustomers(
      _customers.values,
      query: query,
      includeArchived: includeArchived,
    );
  }

  @override
  Future<Customer?> getById(String id) async => _customers[id];

  @override
  Future<Customer?> findByPhone(
    String phone, {
    String? excludeCustomerId,
  }) async {
    return findDuplicateCustomerByPhone(
      _customers.values,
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

    if (id != null && _customers.containsKey(id)) {
      final Customer updated = _customers[id]!.copyWith(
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
      _customers[id] = updated;
      _customerChanges.add(null);
      return updated;
    }

    final String customerId = id ?? _nextId('cust');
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
    _customers[customerId] = created;

    // Auto-create the default "Self" profile for every new customer.
    final String profileId = _nextId('prof');
    final CustomerProfile defaultProfile = CustomerProfile(
      id: profileId,
      customerId: customerId,
      name: kDefaultProfileName,
      isDefault: true,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    _profiles[customerId] = <String, CustomerProfile>{
      profileId: defaultProfile,
    };

    _customerChanges.add(null);
    _profileChanges.add(customerId);
    return created;
  }

  @override
  Future<Customer> setArchived(
    String customerId, {
    required bool archived,
    required String actorId,
  }) async {
    final Customer? existing = _customers[customerId];
    if (existing == null) {
      throw CustomerValidationException('Customer $customerId not found.');
    }
    final Customer updated = existing.copyWith(
      archived: archived,
      updatedAt: _clock().toUtc(),
    );
    _customers[customerId] = updated;
    _customerChanges.add(null);
    return updated;
  }

  @override
  Stream<List<CustomerProfile>> watchProfiles(String customerId) async* {
    yield sortProfiles(_profiles[customerId]?.values ?? const <CustomerProfile>[]);
    await for (final String changedId in _profileChanges.stream) {
      if (changedId == customerId) {
        yield sortProfiles(
          _profiles[customerId]?.values ?? const <CustomerProfile>[],
        );
      }
    }
  }

  @override
  Future<List<CustomerProfile>> listProfiles(String customerId) async {
    return sortProfiles(
      _profiles[customerId]?.values ?? const <CustomerProfile>[],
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
    if (!_customers.containsKey(customerId)) {
      throw CustomerValidationException('Customer $customerId not found.');
    }
    final String cleanName = validateProfileName(name);
    final DateTime now = _clock().toUtc();
    final Map<String, CustomerProfile> map =
        _profiles.putIfAbsent(customerId, () => <String, CustomerProfile>{});

    if (id != null && map.containsKey(id)) {
      final CustomerProfile updated = map[id]!.copyWith(
        name: cleanName,
        isDefault: isDefault,
        updatedAt: now,
      );
      map[id] = updated;
      _profileChanges.add(customerId);
      return updated;
    }

    final String profileId = id ?? _nextId('prof');
    final CustomerProfile created = CustomerProfile(
      id: profileId,
      customerId: customerId,
      name: cleanName,
      isDefault: isDefault,
      createdAt: now,
      createdBy: actorId,
      updatedAt: now,
    );
    map[profileId] = created;
    _profileChanges.add(customerId);
    return created;
  }

  Future<void> dispose() async {
    await _customerChanges.close();
    await _profileChanges.close();
  }
}
