/// Work type performed on an order item (`specs/01-data-model.md`).
enum WorkType { fresh, alteration }

/// Lifecycle statuses for an order item (`specs/02-business-rules.md`).
/// Staff may move status forward or back to fix mistakes.
enum OrderItemStatus {
  booked,
  cutting,
  stitching,
  trial,
  ready,
  delivered,
  cancelled,
}

extension OrderItemStatusLabel on OrderItemStatus {
  String get label => switch (this) {
    OrderItemStatus.booked => 'Booked',
    OrderItemStatus.cutting => 'Cutting',
    OrderItemStatus.stitching => 'Stitching',
    OrderItemStatus.trial => 'Trial',
    OrderItemStatus.ready => 'Ready',
    OrderItemStatus.delivered => 'Delivered',
    OrderItemStatus.cancelled => 'Cancelled',
  };

  /// Closed statuses mean the item no longer keeps its order in Pending.
  bool get isClosed =>
      this == OrderItemStatus.delivered || this == OrderItemStatus.cancelled;
}

extension WorkTypeLabel on WorkType {
  String get label => switch (this) {
    WorkType.fresh => 'Fresh',
    WorkType.alteration => 'Alteration',
  };
}

/// Thrown when garment, order, item, or purchase input violates domain rules.
class OrderValidationException implements Exception {
  const OrderValidationException(this.message);
  final String message;

  @override
  String toString() => 'OrderValidationException: $message';
}

/// Additional charge attached to an order (e.g., cancellation fee, rush fee).
class ExtraCharge {
  const ExtraCharge({required this.label, required this.amount});

  final String label;

  /// Whole rupees.
  final int amount;

  Map<String, Object?> toMap() => <String, Object?>{
    'label': label,
    'amount': amount,
  };

  factory ExtraCharge.fromMap(Map<String, Object?> map) => ExtraCharge(
    label: (map['label'] as String? ?? '').trim(),
    amount: (map['amount'] as num?)?.toInt() ?? 0,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExtraCharge &&
        other.label == label &&
        other.amount == amount;
  }

  @override
  int get hashCode => Object.hash(label, amount);
}

/// Reference to a photo attached to an order item (`01-data-model.md`).
class ItemPhotoRef {
  const ItemPhotoRef({required this.photoId, required this.type});

  final String photoId;

  /// One of `fabric`, `defect`, `inspo`, `drawing`, `notebook`.
  final String type;

  Map<String, Object?> toMap() => <String, Object?>{
    'photoId': photoId,
    'type': type,
  };

  factory ItemPhotoRef.fromMap(Map<String, Object?> map) => ItemPhotoRef(
    photoId: (map['photoId'] as String? ?? '').trim(),
    type: (map['type'] as String? ?? 'fabric').trim(),
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ItemPhotoRef &&
        other.photoId == photoId &&
        other.type == type;
  }

  @override
  int get hashCode => Object.hash(photoId, type);
}

/// Immutable measurement copy stored directly on an [OrderItem].
/// Later re-measuring never mutates this snapshot unless explicitly edited on the item.
class MeasurementSnapshot {
  const MeasurementSnapshot({
    required this.values,
    this.sourceMeasurementId,
    this.templateId,
    this.date,
    this.note,
    this.sampleGarmentGiven = false,
  });

  final Map<String, String> values;
  final String? sourceMeasurementId;
  final String? templateId;
  final DateTime? date;
  final String? note;
  final bool sampleGarmentGiven;

  MeasurementSnapshot copyWith({
    Map<String, String>? values,
    String? sourceMeasurementId,
    String? templateId,
    DateTime? date,
    String? note,
    bool? sampleGarmentGiven,
  }) {
    return MeasurementSnapshot(
      values: Map<String, String>.unmodifiable(values ?? this.values),
      sourceMeasurementId: sourceMeasurementId ?? this.sourceMeasurementId,
      templateId: templateId ?? this.templateId,
      date: date ?? this.date,
      note: note ?? this.note,
      sampleGarmentGiven: sampleGarmentGiven ?? this.sampleGarmentGiven,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'values': values,
    'sourceMeasurementId': sourceMeasurementId,
    'templateId': templateId,
    'date': date?.toUtc().toIso8601String(),
    'note': note,
    'sampleGarmentGiven': sampleGarmentGiven,
  };

  factory MeasurementSnapshot.fromMap(Map<String, Object?> map) {
    final Object? rawValues = map['values'];
    final Map<String, String> values = <String, String>{};
    if (rawValues is Map<Object?, Object?>) {
      for (final MapEntry<Object?, Object?> e in rawValues.entries) {
        if (e.key is String && e.value is String) {
          values[e.key! as String] = e.value! as String;
        }
      }
    }
    return MeasurementSnapshot(
      values: Map<String, String>.unmodifiable(values),
      sourceMeasurementId: map['sourceMeasurementId'] as String?,
      templateId: map['templateId'] as String?,
      date: _tryParseDate(map['date']),
      note: _optionalString(map['note']),
      sampleGarmentGiven: (map['sampleGarmentGiven'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MeasurementSnapshot &&
        _mapEquals(other.values, values) &&
        other.sourceMeasurementId == sourceMeasurementId &&
        other.templateId == templateId &&
        other.date == date &&
        other.note == note &&
        other.sampleGarmentGiven == sampleGarmentGiven;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(
      values.entries.map((MapEntry<String, String> e) => Object.hash(e.key, e.value)),
    ),
    sourceMeasurementId,
    templateId,
    date,
    note,
    sampleGarmentGiven,
  );
}

/// Garment price-list entry (`01-data-model.md`).
class Garment {
  const Garment({
    required this.id,
    required this.name,
    required this.defaultFreshPrice,
    required this.defaultAlterationPrice,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.templateIds = const <String>[],
    this.countsAsSuit = false,
    this.active = true,
  });

  final String id;
  final String name;
  final int defaultFreshPrice;
  final int defaultAlterationPrice;
  final List<String> templateIds;
  final bool countsAsSuit;
  final bool active;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  int defaultPriceFor(WorkType type) =>
      type == WorkType.fresh ? defaultFreshPrice : defaultAlterationPrice;

  Garment copyWith({
    String? name,
    int? defaultFreshPrice,
    int? defaultAlterationPrice,
    List<String>? templateIds,
    bool? countsAsSuit,
    bool? active,
    DateTime? updatedAt,
  }) {
    return Garment(
      id: id,
      name: name ?? this.name,
      defaultFreshPrice: defaultFreshPrice ?? this.defaultFreshPrice,
      defaultAlterationPrice:
          defaultAlterationPrice ?? this.defaultAlterationPrice,
      templateIds: templateIds ?? this.templateIds,
      countsAsSuit: countsAsSuit ?? this.countsAsSuit,
      active: active ?? this.active,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'name': name,
    'defaultFreshPrice': defaultFreshPrice,
    'defaultAlterationPrice': defaultAlterationPrice,
    'templateIds': templateIds,
    'countsAsSuit': countsAsSuit,
    'active': active,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Garment.fromMap(Map<String, Object?> map, {String? fallbackId}) {
    final Object? rawTpls = map['templateIds'];
    final List<String> templateIds = rawTpls is List<Object?>
        ? rawTpls.whereType<String>().toList()
        : const <String>[];
    return Garment(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      name: (map['name'] as String? ?? '').trim(),
      defaultFreshPrice: (map['defaultFreshPrice'] as num?)?.toInt() ?? 0,
      defaultAlterationPrice:
          (map['defaultAlterationPrice'] as num?)?.toInt() ?? 0,
      templateIds: templateIds,
      countsAsSuit: (map['countsAsSuit'] as bool?) ?? false,
      active: (map['active'] as bool?) ?? true,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}

/// Customer order header (`01-data-model.md`).
class Order {
  const Order({
    required this.id,
    required this.number,
    required this.customerId,
    required this.orderDate,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.discount = 0,
    this.extraCharges = const <ExtraCharge>[],
  });

  final String id;
  final String number;
  final String customerId;
  final DateTime orderDate;
  final int discount;
  final List<ExtraCharge> extraCharges;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  Order copyWith({
    String? number,
    String? customerId,
    DateTime? orderDate,
    int? discount,
    List<ExtraCharge>? extraCharges,
    DateTime? updatedAt,
  }) {
    return Order(
      id: id,
      number: number ?? this.number,
      customerId: customerId ?? this.customerId,
      orderDate: orderDate ?? this.orderDate,
      discount: discount ?? this.discount,
      extraCharges: extraCharges ?? this.extraCharges,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'number': number,
    'customerId': customerId,
    'orderDate': orderDate.toUtc().toIso8601String(),
    'discount': discount,
    'extraCharges': extraCharges.map((ExtraCharge c) => c.toMap()).toList(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Order.fromMap(Map<String, Object?> map, {String? fallbackId}) {
    final Object? rawCharges = map['extraCharges'];
    final List<ExtraCharge> charges = rawCharges is List<Object?>
        ? rawCharges
              .whereType<Map<Object?, Object?>>()
              .map(
                (Map<Object?, Object?> m) =>
                    ExtraCharge.fromMap(m.cast<String, Object?>()),
              )
              .toList()
        : const <ExtraCharge>[];
    return Order(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      number: (map['number'] as String? ?? '').trim(),
      customerId: (map['customerId'] as String? ?? '').trim(),
      orderDate: _parseDate(map['orderDate']),
      discount: (map['discount'] as num?)?.toInt() ?? 0,
      extraCharges: charges,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}

/// One garment or set inside an [Order].
class OrderItem {
  const OrderItem({
    required this.id,
    required this.orderId,
    required this.garmentId,
    required this.garmentName,
    required this.profileId,
    required this.workType,
    required this.price,
    required this.deliveryDate,
    required this.status,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.countsAsSuit = false,
    this.fabricNotes,
    this.defects,
    this.trims,
    this.embellishments,
    this.styleNotes,
    this.photos = const <ItemPhotoRef>[],
    this.measurementSnapshot,
  });

  final String id;
  final String orderId;
  final String garmentId;
  final String garmentName;
  final String profileId;
  final WorkType workType;
  final int price;
  final DateTime deliveryDate;
  final OrderItemStatus status;
  final bool countsAsSuit;
  final String? fabricNotes;
  final String? defects;
  final String? trims;
  final String? embellishments;
  final String? styleNotes;
  final List<ItemPhotoRef> photos;
  final MeasurementSnapshot? measurementSnapshot;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  OrderItem copyWith({
    String? garmentId,
    String? garmentName,
    String? profileId,
    WorkType? workType,
    int? price,
    DateTime? deliveryDate,
    OrderItemStatus? status,
    bool? countsAsSuit,
    String? fabricNotes,
    String? defects,
    String? trims,
    String? embellishments,
    String? styleNotes,
    List<ItemPhotoRef>? photos,
    MeasurementSnapshot? measurementSnapshot,
    DateTime? updatedAt,
  }) {
    return OrderItem(
      id: id,
      orderId: orderId,
      garmentId: garmentId ?? this.garmentId,
      garmentName: garmentName ?? this.garmentName,
      profileId: profileId ?? this.profileId,
      workType: workType ?? this.workType,
      price: price ?? this.price,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      status: status ?? this.status,
      countsAsSuit: countsAsSuit ?? this.countsAsSuit,
      fabricNotes: fabricNotes ?? this.fabricNotes,
      defects: defects ?? this.defects,
      trims: trims ?? this.trims,
      embellishments: embellishments ?? this.embellishments,
      styleNotes: styleNotes ?? this.styleNotes,
      photos: photos ?? this.photos,
      measurementSnapshot: measurementSnapshot ?? this.measurementSnapshot,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'orderId': orderId,
    'garmentId': garmentId,
    'garmentName': garmentName,
    'profileId': profileId,
    'workType': workType.name,
    'price': price,
    'deliveryDate': deliveryDate.toUtc().toIso8601String(),
    'status': status.name,
    'countsAsSuit': countsAsSuit,
    'fabricNotes': fabricNotes,
    'defects': defects,
    'trims': trims,
    'embellishments': embellishments,
    'styleNotes': styleNotes,
    'photos': photos.map((ItemPhotoRef p) => p.toMap()).toList(),
    'measurementSnapshot': measurementSnapshot?.toMap(),
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory OrderItem.fromMap(Map<String, Object?> map, {String? fallbackId}) {
    final String rawWork = (map['workType'] as String?) ?? WorkType.fresh.name;
    final WorkType workType = WorkType.values.firstWhere(
      (WorkType w) => w.name == rawWork,
      orElse: () => WorkType.fresh,
    );
    final String rawStatus =
        (map['status'] as String?) ?? OrderItemStatus.booked.name;
    final OrderItemStatus status = OrderItemStatus.values.firstWhere(
      (OrderItemStatus s) => s.name == rawStatus,
      orElse: () => OrderItemStatus.booked,
    );
    final Object? rawPhotos = map['photos'];
    final List<ItemPhotoRef> photos = rawPhotos is List<Object?>
        ? rawPhotos
              .whereType<Map<Object?, Object?>>()
              .map(
                (Map<Object?, Object?> m) =>
                    ItemPhotoRef.fromMap(m.cast<String, Object?>()),
              )
              .toList()
        : const <ItemPhotoRef>[];
    final Object? rawSnap = map['measurementSnapshot'];
    final MeasurementSnapshot? snapshot = rawSnap is Map<Object?, Object?>
        ? MeasurementSnapshot.fromMap(rawSnap.cast<String, Object?>())
        : null;

    return OrderItem(
      id: (map['id'] as String?) ?? fallbackId ?? '',
      orderId: (map['orderId'] as String?) ?? '',
      garmentId: (map['garmentId'] as String?) ?? '',
      garmentName: (map['garmentName'] as String? ?? '').trim(),
      profileId: (map['profileId'] as String?) ?? '',
      workType: workType,
      price: (map['price'] as num?)?.toInt() ?? 0,
      deliveryDate: _parseDate(map['deliveryDate']),
      status: status,
      countsAsSuit: (map['countsAsSuit'] as bool?) ?? false,
      fabricNotes: _optionalString(map['fabricNotes']),
      defects: _optionalString(map['defects']),
      trims: _optionalString(map['trims']),
      embellishments: _optionalString(map['embellishments']),
      styleNotes: _optionalString(map['styleNotes']),
      photos: photos,
      measurementSnapshot: snapshot,
      createdAt: _parseDate(map['createdAt']),
      createdBy: (map['createdBy'] as String?) ?? '',
      updatedAt: _parseDate(map['updatedAt']),
    );
  }
}

/// Boutique purchase (lace, lining, buttons, etc.) tracked per [OrderItem].
class Purchase {
  const Purchase({
    required this.id,
    required this.itemId,
    required this.name,
    required this.createdAt,
    required this.createdBy,
    required this.updatedAt,
    this.quantity,
    this.amountCharged = 0,
    this.bought = false,
  });

  final String id;
  final String itemId;
  final String name;
  final String? quantity;
  final int amountCharged;
  final bool bought;
  final DateTime createdAt;
  final String createdBy;
  final DateTime updatedAt;

  Purchase copyWith({
    String? name,
    String? quantity,
    int? amountCharged,
    bool? bought,
    DateTime? updatedAt,
  }) {
    return Purchase(
      id: id,
      itemId: itemId,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      amountCharged: amountCharged ?? this.amountCharged,
      bought: bought ?? this.bought,
      createdAt: createdAt,
      createdBy: createdBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'itemId': itemId,
    'name': name,
    'quantity': quantity,
    'amountCharged': amountCharged,
    'bought': bought,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'createdBy': createdBy,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Purchase.fromMap(Map<String, Object?> map, {String? fallbackId}) =>
      Purchase(
        id: (map['id'] as String?) ?? fallbackId ?? '',
        itemId: (map['itemId'] as String?) ?? '',
        name: (map['name'] as String? ?? '').trim(),
        quantity: _optionalString(map['quantity']),
        amountCharged: (map['amountCharged'] as num?)?.toInt() ?? 0,
        bought: (map['bought'] as bool?) ?? false,
        createdAt: _parseDate(map['createdAt']),
        createdBy: (map['createdBy'] as String?) ?? '',
        updatedAt: _parseDate(map['updatedAt']),
      );
}

/// Convenience aggregate for an order with its items and purchases.
class OrderAggregate {
  const OrderAggregate({
    required this.order,
    required this.items,
    required this.purchases,
  });

  final Order order;
  final List<OrderItem> items;
  final List<Purchase> purchases;

  bool get isPending => items.any((OrderItem item) => !item.status.isClosed);

  List<Purchase> purchasesForItem(String itemId) =>
      purchases.where((Purchase p) => p.itemId == itemId).toList();
}

/// A purchase item paired with its delivery date for the "To buy" list.
class ToBuyEntry {
  const ToBuyEntry({
    required this.purchase,
    required this.item,
    required this.order,
  });

  final Purchase purchase;
  final OrderItem item;
  final Order order;
}

/// Public interface for garments, orders, items, purchases, and statuses.
abstract interface class OrdersRepository {
  // Garments (price list)
  Stream<List<Garment>> watchGarments({bool includeInactive = false});
  Future<List<Garment>> listGarments({bool includeInactive = false});
  Future<Garment> saveGarment({
    String? id,
    required String name,
    required int defaultFreshPrice,
    required int defaultAlterationPrice,
    List<String> templateIds = const <String>[],
    bool countsAsSuit = false,
    bool active = true,
    required String actorId,
  });

  // Orders & items
  String nextOrderNumber({required String actorId});
  Stream<List<OrderAggregate>> watchPendingOrders();
  Stream<List<OrderAggregate>> watchHistoryOrders();
  Stream<OrderAggregate?> watchOrder(String orderId);
  Future<List<OrderAggregate>> pending();
  Future<List<OrderAggregate>> history();
  Future<OrderAggregate?> getOrder(String orderId);
  Future<OrderAggregate> saveOrder({
    required Order order,
    required List<OrderItem> items,
    required List<Purchase> purchases,
    required String actorId,
  });

  Future<OrderItem> setStatus({
    required String itemId,
    required OrderItemStatus status,
    required String actorId,
  });

  Future<Purchase> setPurchaseBought({
    required String purchaseId,
    required bool bought,
    required String actorId,
  });

  Stream<List<ToBuyEntry>> watchToBuy();
  Future<List<ToBuyEntry>> toBuy();
}

String? _optionalString(Object? raw) {
  if (raw is! String) return null;
  final String trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

DateTime? _tryParseDate(Object? raw) {
  if (raw is DateTime) return raw.toUtc();
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}

DateTime _parseDate(Object? raw) =>
    _tryParseDate(raw) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

bool _mapEquals(Map<String, String> a, Map<String, String> b) {
  if (a.length != b.length) return false;
  for (final MapEntry<String, String> entry in a.entries) {
    if (b[entry.key] != entry.value) return false;
  }
  return true;
}
