import 'package:enirem/modules/customers/customers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late InMemoryCustomersRepository repo;

  setUp(() {
    now = DateTime.utc(2027, 1, 1, 9, 0);
    repo = InMemoryCustomersRepository(clock: () => now);
  });

  tearDown(() => repo.dispose());

  group('Phone normalization', () {
    test('normalizes spaces, dashes, +91, and leading 0', () {
      expect(normalizePhone('98765 43210'), '9876543210');
      expect(normalizePhone('+91 98765-43210'), '9876543210');
      expect(normalizePhone('09876543210'), '9876543210');
      expect(phonesMatch('+91 98765 43210', '9876543210'), isTrue);
      expect(phonesMatch('9876543210', '9876543211'), isFalse);
      expect(phonesMatch('', ''), isFalse);
    });
  });

  group('Customers and default profile', () {
    test('creating a customer automatically creates default Self profile', () async {
      final Customer customer = await repo.saveCustomer(
        input: const CustomerSaveInput(
          name: 'Meera Patel',
          phone: '+91 98765 43210',
          address: 'Bandra West',
          notes: 'Prefers loose sleeves',
        ),
        actorId: 'reema',
      );

      expect(customer.name, 'Meera Patel');
      expect(customer.phoneNormalized, '9876543210');
      expect(customer.archived, isFalse);
      expect(customer.createdBy, 'reema');
      expect(customer.createdAt, now);

      final List<CustomerProfile> profiles = await repo.listProfiles(customer.id);
      expect(profiles, hasLength(1));
      expect(profiles.first.name, kDefaultProfileName);
      expect(profiles.first.isDefault, isTrue);
      expect(profiles.first.customerId, customer.id);
    });

    test('updating a customer preserves createdAt and keeps profiles sorted', () async {
      final Customer created = await repo.saveCustomer(
        input: const CustomerSaveInput(
          name: 'Ananya',
          phone: '9000011111',
        ),
        actorId: 'reema',
      );

      now = now.add(const Duration(hours: 2));
      final CustomerProfile daughter = await repo.saveProfile(
        customerId: created.id,
        name: 'Daughter',
        actorId: 'uzair',
      );
      final CustomerProfile mother = await repo.saveProfile(
        customerId: created.id,
        name: 'Mother',
        actorId: 'uzair',
      );
      expect(daughter.isDefault, isFalse);
      expect(mother.name, 'Mother');

      final Customer updated = await repo.saveCustomer(
        id: created.id,
        input: const CustomerSaveInput(
          name: 'Ananya Sharma',
          phone: '90000 11111',
          whatsapp: '9000011111',
        ),
        actorId: 'uzair',
      );

      expect(updated.createdAt, DateTime.utc(2027, 1, 1, 9, 0));
      expect(updated.updatedAt, now);
      expect(updated.name, 'Ananya Sharma');
      expect(updated.whatsapp, '9000011111');

      final List<CustomerProfile> profiles = await repo.listProfiles(created.id);
      expect(
        profiles.map((CustomerProfile p) => p.name).toList(),
        <String>['Self', 'Daughter', 'Mother'],
      );
    });

    test('validates required name and phone', () async {
      await expectLater(
        repo.saveCustomer(
          input: const CustomerSaveInput(name: '   ', phone: '9876543210'),
          actorId: 'reema',
        ),
        throwsA(isA<CustomerValidationException>()),
      );
      await expectLater(
        repo.saveCustomer(
          input: const CustomerSaveInput(name: 'Meera', phone: '---'),
          actorId: 'reema',
        ),
        throwsA(isA<CustomerValidationException>()),
      );
    });
  });

  group('Duplicate phone check', () {
    test('detects duplicate phone across formatting and archived status', () async {
      final Customer existing = await repo.saveCustomer(
        input: const CustomerSaveInput(
          name: 'Meera Patel',
          phone: '98765 43210',
        ),
        actorId: 'reema',
      );

      final Customer? hit = await repo.findByPhone('+91 98765-43210');
      expect(hit, isNotNull);
      expect(hit!.id, existing.id);

      // Editing the same customer excludes itself.
      final Customer? selfExcluded = await repo.findByPhone(
        '9876543210',
        excludeCustomerId: existing.id,
      );
      expect(selfExcluded, isNull);

      // Archiving still keeps duplicate warning active.
      await repo.setArchived(existing.id, archived: true, actorId: 'reema');
      final Customer? archivedHit = await repo.findByPhone('09876543210');
      expect(archivedHit, isNotNull);
      expect(archivedHit!.archived, isTrue);
    });
  });

  group('Search and archiving', () {
    test('searches by name or phone and hides archived unless requested', () async {
      final Customer a = await repo.saveCustomer(
        input: const CustomerSaveInput(name: 'Zoya Khan', phone: '91111 22222'),
        actorId: 'reema',
      );
      final Customer b = await repo.saveCustomer(
        input: const CustomerSaveInput(name: 'Asha Verma', phone: '93333 44444'),
        actorId: 'reema',
      );
      await repo.setArchived(a.id, archived: true, actorId: 'reema');

      final List<Customer> activeOnly = await repo.search('');
      expect(activeOnly.map((Customer c) => c.id), <String>[b.id]);

      final List<Customer> all = await repo.search('', includeArchived: true);
      expect(
        all.map((Customer c) => c.name).toList(),
        <String>['Asha Verma', 'Zoya Khan'],
      );

      final List<Customer> byPhone = await repo.search('9333344444');
      expect(byPhone.single.id, b.id);

      final List<Customer> byArchivedName = await repo.search('zoya');
      expect(byArchivedName, isEmpty);

      final List<Customer> byArchivedNameIncluded =
          await repo.search('zoya', includeArchived: true);
      expect(byArchivedNameIncluded.single.id, a.id);

      // Archived customer record still exists on getById.
      final Customer? stillExists = await repo.getById(a.id);
      expect(stillExists, isNotNull);
      expect(stillExists!.archived, isTrue);
    });

    test('serialization round-trips cleanly via toMap and fromMap', () async {
      final Customer original = await repo.saveCustomer(
        input: const CustomerSaveInput(
          name: 'Priya Nair',
          phone: '+91 98200 12345',
          whatsapp: '9820012345',
          address: 'Andheri',
          notes: 'VIP',
        ),
        actorId: 'reema',
      );
      final Customer restored = Customer.fromMap(original.toMap());
      expect(restored, equals(original));

      final CustomerProfile profile =
          (await repo.listProfiles(original.id)).single;
      expect(CustomerProfile.fromMap(profile.toMap()), equals(profile));
    });
  });
}
