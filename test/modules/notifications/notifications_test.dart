import 'dart:io';

import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime today = DateTime(2027, 1, 10, 8);
  const String actor = 'enirem.reema@gmail.com';

  OrderItem makeItem({
    required String id,
    required String garmentName,
    required DateTime deliveryDate,
    required OrderItemStatus status,
  }) =>
      OrderItem(
        id: id,
        orderId: 'ord-1',
        garmentId: 'gar-1',
        garmentName: garmentName,
        profileId: 'prof-1',
        workType: WorkType.fresh,
        price: 1500,
        deliveryDate: deliveryDate,
        status: status,
        createdAt: today,
        createdBy: actor,
        updatedAt: today,
      );

  test('placeholder filling and +91 phone normalization', () {
    final String filled = fillMessageTemplate(
      'Hi {name}, your {item} is ready on {date}. Balance: {balance}.',
      customerName: 'Asha',
      itemName: 'Kameez Shalwar',
      deliveryDate: DateTime(2027, 1, 15),
      balance: 600,
    );
    expect(
      filled,
      'Hi Asha, your Kameez Shalwar is ready on 15 Jan 2027. Balance: ₹600.',
    );

    expect(
      fillMessageTemplate(
        '{balance}',
        customerName: 'Asha',
        itemName: 'Suit',
        deliveryDate: today,
        balance: 0,
      ),
      '₹0 (Settled)',
    );
    expect(
      fillMessageTemplate(
        '{balance}',
        customerName: 'Asha',
        itemName: 'Suit',
        deliveryDate: today,
        balance: -200,
      ),
      'Refund ₹200',
    );

    expect(normalizeWhatsAppPhone('9876543210'), '+919876543210');
    expect(normalizeWhatsAppPhone('098765-43210'), '+919876543210');
    expect(normalizeWhatsAppPhone('+91 98765 43210'), '+919876543210');

    final Uri uri = buildWhatsAppMessageUri(
      phone: '9876543210',
      message: 'Hello!',
    );
    expect(uri.host, 'wa.me');
    expect(uri.path, '/919876543210');
    expect(uri.queryParameters['text'], 'Hello!');
  });

  test('computes overdue, today, tomorrow, and 2-day Booked/Cutting reminders', () async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => today,
    );
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    final Directory tempDir = await Directory.systemTemp.createTemp(
      'enirem_rem_',
    );
    addTearDown(() async {
      await orders.dispose();
      await scheduling.dispose();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    await scheduling.saveSettings(
      dailySuitLimit: 4,
      reminderTime: '08:30',
      actorId: actor,
    );

    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: 'cust-1',
        orderDate: today,
        createdAt: today,
        createdBy: actor,
        updatedAt: today,
      ),
      items: <OrderItem>[
        makeItem(
          id: 'over-1',
          garmentName: 'Overdue Suit',
          deliveryDate: today.subtract(const Duration(days: 1)),
          status: OrderItemStatus.stitching,
        ),
        makeItem(
          id: 'today-1',
          garmentName: 'Today Suit',
          deliveryDate: today,
          status: OrderItemStatus.ready,
        ),
        makeItem(
          id: 'tmrw-1',
          garmentName: 'Tomorrow Suit',
          deliveryDate: today.add(const Duration(days: 1)),
          status: OrderItemStatus.stitching,
        ),
        makeItem(
          id: '2d-booked',
          garmentName: '2-Day Booked',
          deliveryDate: today.add(const Duration(days: 2)),
          status: OrderItemStatus.booked,
        ),
        makeItem(
          id: '2d-stitching',
          garmentName: '2-Day Stitching',
          deliveryDate: today.add(const Duration(days: 2)),
          status: OrderItemStatus.stitching,
        ),
        makeItem(
          id: 'closed-1',
          garmentName: 'Delivered Suit',
          deliveryDate: today.subtract(const Duration(days: 2)),
          status: OrderItemStatus.delivered,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    final FileLocalNotificationScheduler scheduler =
        FileLocalNotificationScheduler(
          directoryProvider: () async => tempDir,
        );
    final BoutiqueRemindersRepository remindersRepo =
        BoutiqueRemindersRepository(
          ordersRepository: orders,
          schedulingRepository: scheduling,
          scheduler: scheduler,
          clock: () => today,
        );
    addTearDown(remindersRepo.dispose);

    final List<ScheduledReminder> refreshed =
        await remindersRepo.refreshReminders(now: today);
    expect(refreshed.length, 4);
    expect(
      refreshed.every(
        (ScheduledReminder r) =>
            r.scheduledAt.hour == 8 && r.scheduledAt.minute == 30,
      ),
      isTrue,
    );

    final ScheduledReminder twoDay = refreshed.firstWhere(
      (ScheduledReminder r) =>
          r.category == ReminderCategory.bookedOrCuttingTwoDays,
    );
    expect(twoDay.itemIds, <String>['2d-booked']);

    // Simulate app restart by creating a new scheduler pointing to the same dir.
    final FileLocalNotificationScheduler restartedScheduler =
        FileLocalNotificationScheduler(
          directoryProvider: () async => tempDir,
        );
    final List<ScheduledReminder> afterRestart =
        await restartedScheduler.pendingReminders();
    expect(afterRestart, refreshed);
  });

  test('InMemoryMessageTemplatesRepository provides defaults and CRUD', () async {
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository(clock: () => today);
    addTearDown(templates.dispose);

    final List<MessageTemplate> initial = await templates.listTemplates();
    expect(initial.length, 3);

    final MessageTemplate custom = await templates.saveTemplate(
      type: MessageTemplateType.custom,
      name: 'Fitting note',
      text: 'Hi {name}, please bring dupatta for {item}.',
      actorId: actor,
    );
    expect((await templates.listTemplates()).length, 4);

    await templates.deleteTemplate(custom.id);
    expect((await templates.listTemplates()).length, 3);
  });
}
