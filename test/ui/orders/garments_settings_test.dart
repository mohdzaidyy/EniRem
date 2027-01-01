import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/ui/orders/orders_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime.utc(2027, 1, 1, 9, 0);
  late InMemoryOrdersRepository ordersRepo;
  late InMemoryMeasurementsRepository measurementsRepo;

  setUp(() {
    ordersRepo = InMemoryOrdersRepository(clock: () => now);
    measurementsRepo = InMemoryMeasurementsRepository(clock: () => now);
  });

  tearDown(() async {
    await ordersRepo.dispose();
    await measurementsRepo.dispose();
  });

  testWidgets('adds, edits price without changing existing order, and deactivates', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: GarmentsSettingsScreen(
          ordersRepository: ordersRepo,
          measurementsRepository: measurementsRepo,
          actorId: 'enirem.reema@gmail.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No garments yet'), findsOneWidget);

    // Add a new garment.
    await tester.tap(find.byTooltip('Add garment'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Salwar Suit');
    await tester.enterText(find.byType(TextField).at(1), '1500');
    await tester.enterText(find.byType(TextField).at(2), '400');
    await tester.tap(find.text('Counts as suit'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Salwar Suit'), findsOneWidget);
    expect(find.text('₹1500'), findsOneWidget);
    expect(find.text('₹400'), findsOneWidget);
    expect(find.text('Counts as suit'), findsOneWidget);

    // Create an existing order using this garment at ₹1500.
    final Garment savedGarment = (await ordersRepo.listGarments()).single;
    await ordersRepo.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'RM-0001',
        customerId: 'cust-1',
        orderDate: now,
        createdAt: now,
        createdBy: 'reema',
        updatedAt: now,
      ),
      items: <OrderItem>[
        OrderItem(
          id: 'item-1',
          orderId: 'ord-1',
          garmentId: savedGarment.id,
          garmentName: savedGarment.name,
          profileId: 'prof-1',
          workType: WorkType.fresh,
          price: savedGarment.defaultFreshPrice,
          deliveryDate: now.add(const Duration(days: 5)),
          status: OrderItemStatus.booked,
          countsAsSuit: savedGarment.countsAsSuit,
          createdAt: now,
          createdBy: 'reema',
          updatedAt: now,
        ),
      ],
      purchases: const <Purchase>[],
      actorId: 'reema',
    );

    // Edit garment price to ₹1800 and deactivate it.
    await tester.tap(find.text('Salwar Suit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '1800');
    await tester.ensureVisible(find.text('Active').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active').last);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Hidden in Active filter, visible in Include inactive.
    expect(find.text('No garments yet'), findsOneWidget);
    await tester.tap(find.text('Include inactive'));
    await tester.pumpAndSettle();

    expect(find.text('Salwar Suit'), findsOneWidget);
    expect(find.text('₹1800'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);

    // Existing order still keeps ₹1500.
    final OrderAggregate? existing = await ordersRepo.getOrder('ord-1');
    expect(existing!.items.single.price, 1500);
  });
}
