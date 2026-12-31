import 'customer_models.dart';
import 'phone_utils.dart';

/// Validates and trims [CustomerSaveInput].
CustomerSaveInput validateCustomerInput(CustomerSaveInput input) {
  final String name = input.name.trim();
  if (name.isEmpty) {
    throw const CustomerValidationException('Customer name is required.');
  }
  final String phone = input.phone.trim();
  if (normalizePhone(phone).isEmpty) {
    throw const CustomerValidationException('Phone number is required.');
  }
  return CustomerSaveInput(
    name: name,
    phone: phone,
    whatsapp: _trimOrNull(input.whatsapp),
    address: _trimOrNull(input.address),
    notes: _trimOrNull(input.notes),
  );
}

/// Validates and trims a profile name.
String validateProfileName(String raw) {
  final String trimmed = raw.trim();
  if (trimmed.isEmpty) {
    throw const CustomerValidationException('Profile name is required.');
  }
  return trimmed;
}

/// Filters customers by archive state and query (name or phone), sorted A–Z.
List<Customer> filterAndSortCustomers(
  Iterable<Customer> customers, {
  String query = '',
  bool includeArchived = false,
}) {
  final String trimmed = query.trim().toLowerCase();
  final String queryDigits = normalizePhone(query);

  final List<Customer> matches = customers.where((Customer customer) {
    if (!includeArchived && customer.archived) return false;
    if (trimmed.isEmpty) return true;

    final bool nameHit = customer.name.toLowerCase().contains(trimmed);
    final bool rawPhoneHit = customer.phone.toLowerCase().contains(trimmed);
    final bool normPhoneHit = queryDigits.isNotEmpty &&
        customer.phoneNormalized.contains(queryDigits);
    return nameHit || rawPhoneHit || normPhoneHit;
  }).toList();

  matches.sort((Customer a, Customer b) {
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  });
  return matches;
}

/// Sorts profiles with default profile first, then alphabetically.
List<CustomerProfile> sortProfiles(Iterable<CustomerProfile> profiles) {
  final List<CustomerProfile> list = profiles.toList();
  list.sort((CustomerProfile a, CustomerProfile b) {
    if (a.isDefault != b.isDefault) {
      return a.isDefault ? -1 : 1;
    }
    final int byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  });
  return list;
}

/// Finds the first customer matching [phone] (including archived customers).
Customer? findDuplicateCustomerByPhone(
  Iterable<Customer> customers,
  String phone, {
  String? excludeCustomerId,
}) {
  final String target = normalizePhone(phone);
  if (target.isEmpty) return null;
  for (final Customer customer in customers) {
    if (excludeCustomerId != null && customer.id == excludeCustomerId) {
      continue;
    }
    if (customer.phoneNormalized == target) {
      return customer;
    }
  }
  return null;
}

String? _trimOrNull(String? value) {
  if (value == null) return null;
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}
