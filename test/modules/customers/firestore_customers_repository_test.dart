import 'dart:async';

import 'package:enirem/modules/customers/customers.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake adapter that simulates Firestore offline behavior:
/// writes are captured locally, while their server-ack Futures stay pending
/// (or fail later) until the test explicitly resolves them.
class _FakeFirestoreAdapter implements CustomersFirestoreAdapter {
  final Map<String, Map<String, Object?>> customers =
      <String, Map<String, Object?>>{};
  final Map<String, Map<String, Map<String, Object?>>> profiles =
      <String, Map<String, Map<String, Object?>>>{};
  final List<Completer<void>> pendingWrites = <Completer<void>>[];
  int _idSeq = 0;

  bool simulatePendingServerAck = true;

  Future<void> _trackWrite() {
    if (!simulatePendingServerAck) return Future<void>.value();
    final Completer<void> completer = Completer<void>();
    pendingWrites.add(completer);
    return completer.future;
  }

  @override
  Future<void> createCustomerWithDefaultProfile({
    required String customerId,
    required Map<String, Object?> customerData,
    required String profileId,
    required Map<String, Object?> profileData,
  }) {
    customers[customerId] = customerData;
    profiles.putIfAbsent(
      customerId,
      () => <String, Map<String, Object?>>{},
    )[profileId] = profileData;
    return _trackWrite();
  }

  @override
  Future<Map<String, Object?>?> getCustomerDoc(String id) async => customers[id];

  @override
  Future<List<Map<String, Object?>>> getCustomerDocs() async =>
      customers.values.toList();

  @override
  Future<Map<String, Object?>?> getProfileDoc(
    String customerId,
    String profileId,
  ) async =>
      profiles[customerId]?[profileId];

  @override
  Future<List<Map<String, Object?>>> getProfileDocs(String customerId) async =>
      profiles[customerId]?.values.toList() ?? <Map<String, Object?>>[];

  @override
  String newCustomerId() => 'cust-${++_idSeq}';

  @override
  String newProfileId(String customerId) => 'prof-${++_idSeq}';

  @override
  Future<List<Map<String, Object?>>> queryCustomersByPhoneNormalized(
    String phoneNormalized,
  ) async {
    return customers.values
        .where(
          (Map<String, Object?> data) =>
              data['phoneNormalized'] == phoneNormalized,
        )
        .toList();
  }

  @override
  Future<void> setCustomerDoc(String id, Map<String, Object?> data) {
    customers[id] = data;
    return _trackWrite();
  }

  @override
  Future<void> setProfileDoc(
    String customerId,
    String profileId,
    Map<String, Object?> data,
  ) {
    profiles.putIfAbsent(
      customerId,
      () => <String, Map<String, Object?>>{},
    )[profileId] = data;
    return _trackWrite();
  }

  @override
  Stream<List<Map<String, Object?>>> watchCustomerDocs() =>
      Stream<List<Map<String, Object?>>>.value(customers.values.toList());

  @override
  Stream<List<Map<String, Object?>>> watchProfileDocs(String customerId) =>
      Stream<List<Map<String, Object?>>>.value(
        profiles[customerId]?.values.toList() ?? <Map<String, Object?>>[],
      );
}

void main() {
  late _FakeFirestoreAdapter adapter;
  late List<Object> capturedErrors;
  late FirestoreCustomersRepository repo;

  setUp(() {
    adapter = _FakeFirestoreAdapter();
    capturedErrors = <Object>[];
    repo = FirestoreCustomersRepository(
      adapter: adapter,
      clock: () => DateTime.utc(2027, 1, 1, 9, 0),
      onWriteError: (Object error, StackTrace _) => capturedErrors.add(error),
    );
  });

  test('saveCustomer returns immediately offline without awaiting batch commit', () async {
    // Pending server-ack Completer is NEVER completed in this test.
    final Customer created = await repo
        .saveCustomer(
          input: const CustomerSaveInput(
            name: 'Meera Patel',
            phone: '+91 98765 43210',
          ),
          actorId: 'enirem.reema@gmail.com',
        )
        .timeout(const Duration(milliseconds: 200));

    expect(created.name, 'Meera Patel');
    expect(created.phoneNormalized, '9876543210');
    expect(adapter.pendingWrites, hasLength(1));
    expect(adapter.pendingWrites.single.isCompleted, isFalse);

    // Default "Self" profile was queued in the same batch.
    final List<CustomerProfile> profiles = await repo.listProfiles(created.id);
    expect(profiles, hasLength(1));
    expect(profiles.single.name, kDefaultProfileName);
    expect(profiles.single.isDefault, isTrue);
  });

  test('update, setArchived, and saveProfile do not hang offline', () async {
    final Customer created = await repo.saveCustomer(
      input: const CustomerSaveInput(name: 'Ananya', phone: '9000011111'),
      actorId: 'reema',
    );

    final Customer updated = await repo
        .saveCustomer(
          id: created.id,
          input: const CustomerSaveInput(
            name: 'Ananya Sharma',
            phone: '90000 11111',
            notes: 'Updated offline',
          ),
          actorId: 'reema',
        )
        .timeout(const Duration(milliseconds: 200));
    expect(updated.name, 'Ananya Sharma');

    final Customer archived = await repo
        .setArchived(created.id, archived: true, actorId: 'reema')
        .timeout(const Duration(milliseconds: 200));
    expect(archived.archived, isTrue);

    final CustomerProfile daughter = await repo
        .saveProfile(
          customerId: created.id,
          name: 'Daughter',
          actorId: 'reema',
        )
        .timeout(const Duration(milliseconds: 200));
    expect(daughter.name, 'Daughter');

    // All 4 writes are still waiting for server ack, none blocked the caller.
    expect(adapter.pendingWrites, hasLength(4));
    expect(
      adapter.pendingWrites.every((Completer<void> c) => !c.isCompleted),
      isTrue,
    );
  });

  test('queued write failure is forwarded to onWriteError', () async {
    await repo.saveCustomer(
      input: const CustomerSaveInput(name: 'Test', phone: '9111122222'),
      actorId: 'third@gmail.com',
    );

    adapter.pendingWrites.single.completeError(StateError('permission-denied'));
    await Future<void>.delayed(Duration.zero);

    expect(capturedErrors, hasLength(1));
    expect(capturedErrors.single.toString(), contains('permission-denied'));
  });
}
