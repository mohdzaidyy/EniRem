import 'dart:convert';

import '../billing/billing.dart';
import '../customers/customers.dart';
import '../notifications/notifications.dart';
import '../orders/orders.dart';
import '../scheduling/scheduling.dart';

/// Complete JSON-serializable snapshot of boutique data for backup & restore.
class BoutiqueBackupSnapshot {
  const BoutiqueBackupSnapshot({
    required this.exportedAt,
    required this.customers,
    required this.profiles,
    required this.templates,
    required this.measurements,
    required this.garments,
    required this.orders,
    required this.payments,
    required this.calendarDays,
    required this.schedulingSettings,
    required this.messageTemplates,
  });

  final DateTime exportedAt;
  final List<Customer> customers;
  final List<CustomerProfile> profiles;
  final List<MeasurementTemplate> templates;
  final List<Measurement> measurements;
  final List<Garment> garments;
  final List<OrderAggregate> orders;
  final List<Payment> payments;
  final List<CalendarDay> calendarDays;
  final SchedulingSettings schedulingSettings;
  final List<MessageTemplate> messageTemplates;

  Map<String, Object?> toMap() => <String, Object?>{
    'version': 1,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'customers': customers.map((Customer c) => c.toMap()).toList(),
    'profiles': profiles.map((CustomerProfile p) => p.toMap()).toList(),
    'templates': templates.map((MeasurementTemplate t) => t.toMap()).toList(),
    'measurements': measurements.map((Measurement m) => m.toMap()).toList(),
    'garments': garments.map((Garment g) => g.toMap()).toList(),
    'orders': orders
        .map(
          (OrderAggregate agg) => <String, Object?>{
            'order': agg.order.toMap(),
            'items': agg.items.map((OrderItem i) => i.toMap()).toList(),
            'purchases': agg.purchases.map((Purchase p) => p.toMap()).toList(),
          },
        )
        .toList(),
    'payments': payments.map((Payment p) => p.toMap()).toList(),
    'calendarDays': calendarDays.map((CalendarDay d) => d.toMap()).toList(),
    'schedulingSettings': schedulingSettings.toMap(),
    'messageTemplates': messageTemplates
        .map((MessageTemplate t) => t.toMap())
        .toList(),
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toMap());

  factory BoutiqueBackupSnapshot.fromJsonString(String raw) {
    final Map<String, Object?> map =
        (jsonDecode(raw) as Map<String, dynamic>).cast<String, Object?>();
    return BoutiqueBackupSnapshot.fromMap(map);
  }

  factory BoutiqueBackupSnapshot.fromMap(Map<String, Object?> map) {
    List<Map<String, Object?>> listOf(String key) =>
        (map[key] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map((Map<String, dynamic> m) => m.cast<String, Object?>())
            .toList();

    final List<OrderAggregate> orders = listOf('orders').map((
      Map<String, Object?> entry,
    ) {
      final Order order = Order.fromMap(
        (entry['order'] as Map<String, dynamic>).cast<String, Object?>(),
      );
      final List<OrderItem> items =
          (entry['items'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(
                (Map<String, dynamic> m) =>
                    OrderItem.fromMap(m.cast<String, Object?>()),
              )
              .toList();
      final List<Purchase> purchases =
          (entry['purchases'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map(
                (Map<String, dynamic> m) =>
                    Purchase.fromMap(m.cast<String, Object?>()),
              )
              .toList();
      return OrderAggregate(order: order, items: items, purchases: purchases);
    }).toList();

    return BoutiqueBackupSnapshot(
      exportedAt:
          DateTime.tryParse((map['exportedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      customers: listOf('customers').map(Customer.fromMap).toList(),
      profiles: listOf('profiles').map(CustomerProfile.fromMap).toList(),
      templates: listOf('templates').map(MeasurementTemplate.fromMap).toList(),
      measurements: listOf('measurements').map(Measurement.fromMap).toList(),
      garments: listOf('garments').map(Garment.fromMap).toList(),
      orders: orders,
      payments: listOf('payments').map(Payment.fromMap).toList(),
      calendarDays: listOf('calendarDays').map(CalendarDay.fromMap).toList(),
      schedulingSettings: map['schedulingSettings'] is Map<String, dynamic>
          ? SchedulingSettings.fromMap(
              (map['schedulingSettings'] as Map<String, dynamic>)
                  .cast<String, Object?>(),
            )
          : SchedulingSettings.defaults(),
      messageTemplates: listOf(
        'messageTemplates',
      ).map(MessageTemplate.fromMap).toList(),
    );
  }
}

/// Exports and restores boutique records across repositories (`T21`).
class BoutiqueBackupService {
  BoutiqueBackupService({
    required this.customersRepository,
    required this.measurementsRepository,
    required this.ordersRepository,
    required this.billingRepository,
    required this.schedulingRepository,
    required this.templatesRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final CustomersRepository customersRepository;
  final MeasurementsRepository measurementsRepository;
  final OrdersRepository ordersRepository;
  final BillingRepository billingRepository;
  final SchedulingRepository schedulingRepository;
  final MessageTemplatesRepository templatesRepository;
  final DateTime Function() _clock;

  Future<BoutiqueBackupSnapshot> exportSnapshot() async {
    final List<Customer> customers =
        await customersRepository.watchCustomers(includeArchived: true).first;
    final List<CustomerProfile> profiles = <CustomerProfile>[];
    final List<Measurement> measurements = <Measurement>[];
    final List<MeasurementTemplate> templates =
        await measurementsRepository.listTemplates();

    for (final Customer c in customers) {
      final List<CustomerProfile> cProfiles =
          await customersRepository.listProfiles(c.id);
      profiles.addAll(cProfiles);
      for (final CustomerProfile p in cProfiles) {
        for (final MeasurementTemplate t in templates) {
          final List<Measurement> history =
              await measurementsRepository.history(
                profileId: p.id,
                templateId: t.id,
              );
          measurements.addAll(history);
        }
      }
    }

    final List<Garment> garments = await ordersRepository.listGarments(
      includeInactive: true,
    );
    final List<OrderAggregate> pending = await ordersRepository.pending();
    final List<OrderAggregate> history = await ordersRepository.history();
    final List<OrderAggregate> orders = <OrderAggregate>[
      ...pending,
      ...history,
    ];

    final List<Payment> payments = <Payment>[];
    for (final OrderAggregate agg in orders) {
      payments.addAll(
        await billingRepository.getPaymentsForOrder(agg.order.id),
      );
    }

    final List<CalendarDay> calendarDays =
        await schedulingRepository.watchCalendarDays().first;
    final SchedulingSettings settings =
        await schedulingRepository.getSettings();
    final List<MessageTemplate> messageTemplates =
        await templatesRepository.listTemplates();

    return BoutiqueBackupSnapshot(
      exportedAt: _clock().toUtc(),
      customers: customers,
      profiles: profiles,
      templates: templates,
      measurements: measurements,
      garments: garments,
      orders: orders,
      payments: payments,
      calendarDays: calendarDays,
      schedulingSettings: settings,
      messageTemplates: messageTemplates,
    );
  }

  Future<void> restoreSnapshot(
    BoutiqueBackupSnapshot snapshot, {
    required String actorId,
  }) async {
    for (final Customer c in snapshot.customers) {
      await customersRepository.saveCustomer(
        id: c.id,
        input: CustomerSaveInput(
          name: c.name,
          phone: c.phone,
          whatsapp: c.whatsapp,
          address: c.address,
          notes: c.notes,
        ),
        actorId: actorId,
      );
      if (c.archived) {
        await customersRepository.setArchived(
          c.id,
          archived: true,
          actorId: actorId,
        );
      }
    }

    for (final MeasurementTemplate t in snapshot.templates) {
      await measurementsRepository.saveTemplate(
        id: t.id,
        name: t.name,
        fields: t.fields,
        actorId: actorId,
      );
    }

    for (final Garment g in snapshot.garments) {
      await ordersRepository.saveGarment(
        id: g.id,
        name: g.name,
        defaultFreshPrice: g.defaultFreshPrice,
        defaultAlterationPrice: g.defaultAlterationPrice,
        templateIds: g.templateIds,
        countsAsSuit: g.countsAsSuit,
        active: g.active,
        actorId: actorId,
      );
    }

    for (final OrderAggregate agg in snapshot.orders) {
      await ordersRepository.saveOrder(
        order: agg.order,
        items: agg.items,
        purchases: agg.purchases,
        actorId: actorId,
      );
    }

    for (final Payment p in snapshot.payments) {
      final Payment recorded = await billingRepository.recordPayment(
        orderId: p.orderId,
        amount: p.amount,
        mode: p.mode,
        date: p.date,
        actorId: actorId,
      );
      if (p.voided) {
        await billingRepository.voidPayment(recorded.id, actorId: actorId);
      }
    }

    await schedulingRepository.saveSettings(
      dailySuitLimit: snapshot.schedulingSettings.dailySuitLimit,
      reminderTime: snapshot.schedulingSettings.reminderTime,
      actorId: actorId,
    );
    for (final CalendarDay d in snapshot.calendarDays) {
      await schedulingRepository.markDay(
        date: d.date,
        type: d.type,
        note: d.note,
        actorId: actorId,
      );
    }

    for (final MessageTemplate tpl in snapshot.messageTemplates) {
      await templatesRepository.saveTemplate(
        id: tpl.id,
        type: tpl.type,
        name: tpl.name,
        text: tpl.text,
        actorId: actorId,
      );
    }
  }
}
