import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/notifications/notifications.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:enirem/ui/notifications/notifications_ui.dart';
import 'package:enirem/ui/orders/order_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime today = DateTime(2027, 1, 10, 9);
  const String actor = 'enirem.reema@gmail.com';

  testWidgets('RemindersAndTemplatesScreen prompts permission and edits templates', (
    WidgetTester tester,
  ) async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => today,
    );
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository(clock: () => today);
    final BoutiqueRemindersRepository reminders = BoutiqueRemindersRepository(
      ordersRepository: orders,
      schedulingRepository: scheduling,
      clock: () => today,
    );
    addTearDown(() async {
      await orders.dispose();
      await scheduling.dispose();
      templates.dispose();
      reminders.dispose();
    });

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
        OrderItem(
          id: 'item-1',
          orderId: 'ord-1',
          garmentId: 'gar-1',
          garmentName: 'Kameez Shalwar',
          profileId: 'prof-1',
          workType: WorkType.fresh,
          price: 1500,
          deliveryDate: today,
          status: OrderItemStatus.ready,
          createdAt: today,
          createdBy: actor,
          updatedAt: today,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    bool permissionRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: RemindersAndTemplatesScreen(
          schedulingRepository: scheduling,
          remindersRepository: reminders,
          templatesRepository: templates,
          actorId: actor,
          initialPermissionGranted: false,
          requestNotificationPermission: () async {
            permissionRequested = true;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Enable reminders'), findsOneWidget);
    await tester.tap(find.text('Enable reminders'));
    await tester.pumpAndSettle();

    expect(permissionRequested, isTrue);
    expect(find.text('Enable reminders'), findsNothing);

    await tester.tap(find.text('Refresh now'));
    await tester.pumpAndSettle();
    expect(find.text('1 item(s) due today'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Add template'), 200);
    await tester.tap(find.text('Add template'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Order ready'),
      'Pickup note',
    );
    await tester.enterText(
      find.widgetWithText(
        TextField,
        'Hi {name}, your {item} is ready. Balance: {balance}.',
      ),
      'Hi {name}, collect {item}.',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Pickup note'), 200);
    expect(find.text('Pickup note'), findsOneWidget);
  });

  testWidgets('OrderDetailScreen opens WhatsApp message filled from template', (
    WidgetTester tester,
  ) async {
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
    final InMemoryMessageTemplatesRepository templates =
        InMemoryMessageTemplatesRepository(clock: () => today);
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(() async => orders.dispose());
    addTearDown(billing.dispose);
    addTearDown(templates.dispose);

    final Customer customer = await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Asha', phone: '9876543210'),
      actorId: actor,
    );
    final OrderAggregate agg = await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: customer.id,
        orderDate: today,
        createdAt: today,
        createdBy: actor,
        updatedAt: today,
      ),
      items: <OrderItem>[
        OrderItem(
          id: 'item-1',
          orderId: 'ord-1',
          garmentId: 'gar-1',
          garmentName: 'Kameez Shalwar',
          profileId: 'prof-1',
          workType: WorkType.fresh,
          price: 1500,
          deliveryDate: today.add(const Duration(days: 5)),
          status: OrderItemStatus.ready,
          createdAt: today,
          createdBy: actor,
          updatedAt: today,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    Uri? launchedUri;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: OrderDetailScreen(
          orderId: agg.order.id,
          ordersRepository: orders,
          customersRepository: customers,
          measurementsRepository: measurements,
          billingRepository: billing,
          templatesRepository: templates,
          whatsAppLauncher: (Uri uri) async {
            launchedUri = uri;
            return true;
          },
          actorId: actor,
          initialOrder: agg,
          initialCustomer: customer,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Message'), 250);
    await tester.ensureVisible(find.text('Message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();

    expect(find.text('To: +919876543210'), findsOneWidget);
    await tester.tap(find.text('Send on WhatsApp').last);
    await tester.pumpAndSettle();

    expect(launchedUri, isNotNull);
    expect(launchedUri!.host, 'wa.me');
    expect(launchedUri!.path, '/919876543210');
    expect(
      launchedUri!.queryParameters['text'],
      'Hi Asha, your Kameez Shalwar is ready at EniRem Boutique! Balance: ₹1500.',
    );
  });
}
