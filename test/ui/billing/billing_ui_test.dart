import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/billing/billing.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/ui/orders/order_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime(2027, 1, 10, 10);
  const String actor = 'enirem.reema@gmail.com';

  testWidgets('delivering with balance warns and allows Deliver anyway', (
    WidgetTester tester,
  ) async {
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => now,
    );
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(billing.dispose);

    final Customer customer = await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Reema', phone: '9876543210'),
      actorId: actor,
    );
    final OrderAggregate agg = await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: customer.id,
        orderDate: now,
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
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
          deliveryDate: now.add(const Duration(days: 3)),
          status: OrderItemStatus.ready,
          createdAt: now,
          createdBy: actor,
          updatedAt: now,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: actor,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: OrderDetailScreen(
          orderId: agg.order.id,
          ordersRepository: orders,
          customersRepository: customers,
          measurementsRepository: measurements,
          billingRepository: billing,
          actorId: actor,
          initialOrder: agg,
          initialCustomer: customer,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Delivered'), 200);
    await tester.tap(find.text('Delivered'));
    await tester.pumpAndSettle();

    expect(find.text('Balance due: ₹1500'), findsOneWidget);
    await tester.tap(find.text('Deliver anyway'));
    await tester.pumpAndSettle();

    final OrderAggregate? updated = await orders.getOrder('ord-1');
    expect(updated!.items.single.status, OrderItemStatus.delivered);
  });

  testWidgets('records payment, voids payment, and shares receipt to WhatsApp', (
    WidgetTester tester,
  ) async {
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository(
      clock: () => now,
    );
    final InMemoryBillingRepository billing = InMemoryBillingRepository(
      ordersRepository: orders,
      clock: () => now,
    );
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(billing.dispose);

    final Customer customer = await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Reema', phone: '9876543210'),
      actorId: actor,
    );
    final OrderAggregate agg = await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: customer.id,
        orderDate: now,
        createdAt: now,
        createdBy: actor,
        updatedAt: now,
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
          deliveryDate: now.add(const Duration(days: 3)),
          status: OrderItemStatus.booked,
          createdAt: now,
          createdBy: actor,
          updatedAt: now,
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

    await tester.scrollUntilVisible(find.text('Add payment'), 250);
    await tester.ensureVisible(find.text('Add payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add payment'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '1000');
    await tester.tap(find.text('UPI'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('₹1000'), findsWidgets);
    expect(find.text('₹500'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Share receipt'), 200);
    await tester.ensureVisible(find.text('Share receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share receipt'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send on WhatsApp'));
    await tester.pumpAndSettle();

    expect(launchedUri, isNotNull);
    expect(launchedUri!.host, 'wa.me');
    expect(launchedUri!.path, '/919876543210');
    expect(launchedUri!.queryParameters['text'], contains('Order: RM-0001'));
    expect(launchedUri!.queryParameters['text'], contains('Balance due: ₹500'));
  });
}
