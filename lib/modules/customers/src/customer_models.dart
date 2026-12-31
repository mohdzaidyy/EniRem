import 'phone_utils.dart';

/// Default profile name auto-created with every new customer.
const String kDefaultProfileName = 'Self';

/// Thrown when customer or profile input violates required-field rules.
class CustomerValidationException implements Exception {
  const CustomerValidationException(this.message);
  final String message;

  @override
  String toString() => 'CustomerValidationException: $message';
}

/// Customer record matching `specs/01-data-model.md`.
class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.phoneNormalized,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.whatsapp,
    this.address,
    this.notes,
    this.archived = false,
  });

  final String id;
  final String name;
  final String phone;
  final String phoneNormalized;
  final String? whatsapp;
  final String? address;
  final String? notes;
  final bool archived;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  Customer copyWith({
    String? name,
    String? phone,
    String? phoneNormalized,
    String? whatsapp,
    bool clearWhatsapp = false,
    String? address,
    bool clearAddress = false,
    String? notes,
    bool clearNotes = false,
    bool? archived,
    DateTime? updatedAt,
  }) {
    return Customer(
      id: id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      phoneNormalized: phoneNormalized ?? this.phoneNormalized,
      whatsapp: clearWhatsapp ? null : (whatsapp ?? this.whatsapp),
      address: clearAddress ? null : (address ?? this.address),
      notes: clearNotes ? null : (notes ?? this.notes),
      archived: archived ?? this.archived,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'phone': phone,
      'phoneNormalized': phoneNormalized,
      'whatsapp': whatsapp,
      'address': address,
      'notes': notes,
      'archived': archived,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Customer.fromMap(Map<String, Object?> map, {String? fallbackId}) {
    final String phone = (map['phone'] as String? ?? '').trim();
    final String storedNorm = (map['phoneNormalized'] as String? ?? '').trim();
    return Customer(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      name: (map['name'] as String? ?? '').trim(),
      phone: phone,
      phoneNormalized: storedNorm.isNotEmpty ? storedNorm : normalizePhone(phone),
      whatsapp: _optionalString(map['whatsapp']),
      address: _optionalString(map['address']),
      notes: _optionalString(map['notes']),
      archived: (map['archived'] as bool?) ?? false,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Customer &&
        other.id == id &&
        other.name == name &&
        other.phone == phone &&
        other.phoneNormalized == phoneNormalized &&
        other.whatsapp == whatsapp &&
        other.address == address &&
        other.notes == notes &&
        other.archived == archived &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        phone,
        phoneNormalized,
        whatsapp,
        address,
        notes,
        archived,
        createdAt,
        createdBy,
        updatedAt,
      );
}

/// Measurement/order profile belonging to a customer (e.g. Self, Daughter).
class CustomerProfile {
  const CustomerProfile({
    required this.id,
    required this.customerId,
    required this.name,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.isDefault = false,
  });

  final String id;
  final String customerId;
  final String name;
  final bool isDefault;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  CustomerProfile copyWith({
    String? name,
    bool? isDefault,
    DateTime? updatedAt,
  }) {
    return CustomerProfile(
      id: id,
      customerId: customerId,
      name: name ?? this.name,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'customerId': customerId,
      'name': name,
      'isDefault': isDefault,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'createdBy': createdBy,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory CustomerProfile.fromMap(
    Map<String, Object?> map, {
    String? fallbackId,
    String? fallbackCustomerId,
  }) {
    return CustomerProfile(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      customerId: (map['customerId'] as String?) ?? fallbackCustomerId ?? '',
      name: (map['name'] as String? ?? '').trim(),
      isDefault: (map['isDefault'] as bool?) ?? false,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CustomerProfile &&
        other.id == id &&
        other.customerId == customerId &&
        other.name == name &&
        other.isDefault == isDefault &&
        other.createdAt == createdAt &&
        other.createdBy == createdBy &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        customerId,
        name,
        isDefault,
        createdAt,
        createdBy,
        updatedAt,
      );
}

/// Editable fields when creating or updating a customer.
class CustomerSaveInput {
  const CustomerSaveInput({
    required this.name,
    required this.phone,
    this.whatsapp,
    this.address,
    this.notes,
  });

  final String name;
  final String phone;
  final String? whatsapp;
  final String? address;
  final String? notes;
}

/// Public data interface consumed by UI screens (never exposes Firestore).
abstract interface class CustomersRepository {
  Stream<List<Customer>> watchCustomers({bool includeArchived = false});

  Future<List<Customer>> search(String query, {bool includeArchived = false});

  Future<Customer?> getById(String id);

  /// Finds an existing customer (active or archived) matching [phone].
  /// Returns null when no duplicate exists.
  Future<Customer?> findByPhone(String phone, {String? excludeCustomerId});

  /// Creates or updates a customer. Creating a new customer automatically
  /// creates its default [kDefaultProfileName] profile.
  Future<Customer> saveCustomer({
    String? id,
    required CustomerSaveInput input,
    required String actorId,
  });

  /// Archives or restores a customer. Customers with orders are archived, never deleted.
  Future<Customer> setArchived(
    String customerId, {
    required bool archived,
    required String actorId,
  });

  Stream<List<CustomerProfile>> watchProfiles(String customerId);

  Future<List<CustomerProfile>> listProfiles(String customerId);

  Future<CustomerProfile> saveProfile({
    String? id,
    required String customerId,
    required String name,
    bool isDefault = false,
    required String actorId,
  });
}

String? _optionalString(Object? value) {
  if (value is! String) return null;
  final String trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime _parseDate(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) {
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed.toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}
