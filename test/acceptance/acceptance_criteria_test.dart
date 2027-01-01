import 'package:enirem/modules/auth/auth.dart';
import 'package:enirem/modules/backup/backup.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime today = DateTime(2027, 1, 10, 9);
  const String actor = 'enirem.reema@gmail.com';

  test('04-acceptance-criteria end-to-end verification & backup restore', () async {
    // 1. Third Google account rejected by auth allowlist.
    expect(isAllowedOwnerEmail('enirem.reema@gmail.com'), isTrue);
    expect(isAllowedOwnerEmail('enirem.uzair@gmail.com'), isTrue);
    expect(isAllowedOwnerEmail('stranger@gmail.com'), isFalse);

    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => today,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => today,
    );
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository(clock: () => today);
    addTearDown(() async {
      await customers.dispose();
      await measurements.dispose();
      await orders.dispose();
      billing.dispose();
      await scheduling.dispose();
      templates.dispose();
    });

    // 2. Duplicate phone number detected.
    final Customer reema = await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Reema', phone: '9876543210'),
      actorId: actor,
    );
    final Customer? dup = await customers.findByPhone('+91 98765 43210');
    expect(dup?.id, reema.id);

    // 3. Re-measuring keeps old version & leaves existing item snapshot unchanged.
    final List<CustomerProfile> profiles =
        await customers.listProfiles(reema.id);
    final CustomerProfile self = profiles.first;
    final List<MeasurementTemplate> mTemplates =
        await measurements.listTemplates();
    final MeasurementTemplate kameezTpl = mTemplates.first;

    final Measurement v1 = await measurements.saveMeasurement(
      input: MeasurementSaveInput(
        profileId: self.id,
        templateId: kameezTpl.id,
        values: const <String, String>{'Length': '40'},
        date: today,
      ),
      actorId: actor,
    );
    final MeasurementSnapshot snap1 = buildMeasurementSnapshot(
      values: v1.values,
      sourceMeasurementId: v1.id,
      templateId: v1.templateId,
      date: v1.date,
      sampleGarmentGiven: v1.sampleGarmentGiven,
    );

    await measurements.saveMeasurement(
      input: MeasurementSaveInput(
        profileId: self.id,
        templateId: kameezTpl.id,
        values: const <String, String>{'Length': '42'},
        date: today.add(const Duration(days: 1)),
      ),
      actorId: actor,
    );
    final List<Measurement> mHistory = await measurements.history(
      profileId: self.id,
      templateId: kameezTpl.id,
    );
    expect(mHistory.length, 2);
    expect(snap1.values['Length'], '40');

    // 4. Multi-item order with different delivery dates & statuses under one bill.
    final DateTime d1 = today.add(const Duration(days: 3));
    final DateTime d2 = today.add(const Duration(days: 5));
    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: reema.id,
        orderDate: today,
        discount: 100,
        createdAt: today,
        createdBy: actor,
        updatedAt: today,
      ),
      items: <OrderItem>[
        OrderItem(
          id: 'item-1',
          orderId: 'ord-1',
          garmentId: 'gar-suit',
          garmentName: 'Suit',
          profileId: self.id,
          workType: WorkType.fresh,
          countsAsSuit: true,
          price: 1500,
          deliveryDate: d1,
          status: OrderItemStatus.stitching,
          measurementSnapshot: snap1,
          createdAt: today,
          createdBy: actor,
          updatedAt: today,
        ),
        OrderItem(
          id: 'item-2',
          orderId: 'ord-1',
          garmentId: 'gar-blouse',
          garmentName: 'Blouse',
          profileId: self.id,
          workType: WorkType.fresh,
          countsAsSuit: false,
          price: 800,
          deliveryDate: d2,
          status: OrderItemStatus.booked,
          createdAt: today,
          createdBy: actor,
          updatedAt: today,
        ),
      ],
      purchases: <Purchase>[
        Purchase(
          id: 'pur-1',
          itemId: 'item-1',
          name: 'Lace',
          quantity: '2m',
          amountCharged: 200,
          bought: false,
          createdAt: today,
          createdBy: actor,
          updatedAt: today,
        ),
      ],
      actorId: actor,
    );

    // 5 & 6. Billing math: 1500+800+200-100-1000 = 2400 total, 1400 balance.
    await billing.recordPayment(
      orderId: 'ord-1',
      amount: 1000,
      mode: PaymentMode.cash,
      actorId: actor,
    );
    expect((await billing.getOrderBill('ord-1')).total, 2400);
    expect((await billing.getOrderBill('ord-1')).balance, 1400);

    // Cancel 800 item -> 1600 total, 600 balance; order stays Pending until item-1 closes.
    await orders.setStatus(
      itemId: 'item-2',
      status: OrderItemStatus.cancelled,
      actorId: actor,
    );
    expect((await billing.getOrderBill('ord-1')).total, 1600);
    expect((await billing.getOrderBill('ord-1')).balance, 600);
    expect((await orders.pending()).length, 1);

    // 7. Holiday note & 5th suit warning.
    await scheduling.markDay(
      date: d1,
      type: CalendarDayType.holiday,
      note: 'Eid',
      actorId: actor,
    );
    final DateCheckResult holidayCheck = await scheduling.checkDeliveryDate(
      date: d1,
      additionalSuits: 4,
      isNewItem: true,
      today: today,
    );
    expect(holidayCheck.exceedsSuitLimit, isTrue);
    expect(holidayCheck.canSave, isTrue);
    expect(
      holidayCheck.warnings.any((String w) => w.contains('Holiday: Eid')),
      isTrue,
    );

    // 8. Overdue item from yesterday.
    final OrderItem yesterdayItem = OrderItem(
      id: 'item-over',
      orderId: 'ord-1',
      garmentId: 'gar-suit',
      garmentName: 'Suit',
      profileId: self.id,
      workType: WorkType.fresh,
      price: 500,
      deliveryDate: today.subtract(const Duration(days: 1)),
      status: OrderItemStatus.cutting,
      createdAt: today,
      createdBy: actor,
      updatedAt: today,
    );
    expect(isItemOverdue(yesterdayItem, today), isTrue);

    // 9. WhatsApp message filled in.
    final String msg = fillMessageTemplate(
      'Hi {name}, your {item} is ready. Balance: {balance}.',
      customerName: reema.name,
      itemName: 'Suit',
      deliveryDate: d1,
      balance: 600,
    );
    expect(msg, 'Hi Reema, your Suit is ready. Balance: ₹600.');

    // 10. Backup export & restore into fresh repositories.
    final BoutiqueBackupService exporter = BoutiqueBackupService(
      customersRepository: customers,
      measurementsRepository: measurements,
      ordersRepository: orders,
      billingRepository: billing,
      schedulingRepository: scheduling,
      templatesRepository: templates,
      clock: () => today,
    );
    final String json = (await exporter.exportSnapshot()).toJsonString();
    final BoutiqueBackupSnapshot parsed = BoutiqueBackupSnapshot.fromJsonString(
      json,
    );

    final InMemoryCustomersRepository customers2 =
        InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements2 =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders2 = InMemoryOrdersRepository(
      clock: () => today,
    );
    final InMemoryBillingRepository billing2 = InMemoryBillingRepository(
      ordersRepository: orders2,
      clock: () => today,
    );
    final InMemorySchedulingRepository scheduling2 =
        InMemorySchedulingRepository(
          ordersRepository: orders2,
          clock: () => today,
        );
    final InMemoryMessageTemplatesRepository templates2 =
        InMemoryMessageTemplatesRepository(clock: () => today);
    addTearDown(() async {
      await customers2.dispose();
      await measurements2.dispose();
      await orders2.dispose();
      billing2.dispose();
      await scheduling2.dispose();
      templates2.dispose();
    });

    final BoutiqueBackupService restorer = BoutiqueBackupService(
      customersRepository: customers2,
      measurementsRepository: measurements2,
      ordersRepository: orders2,
      billingRepository: billing2,
      schedulingRepository: scheduling2,
      templatesRepository: templates2,
      clock: () => today,
    );
    await restorer.restoreSnapshot(parsed, actorId: actor);

    expect((await customers2.watchCustomers().first).single.name, 'Reema');
    expect((await billing2.getOrderBill('ord-1')).total, 1600);
    expect((await billing2.getOrderBill('ord-1')).balance, 600);
  });
}
