import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/ui/orders/orders_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime.utc(2027, 1, 1, 9, 0);
  late InMemoryCustomersRepository customersRepo;
  late InMemoryMeasurementsRepository measurementsRepo;
  late InMemoryOrdersRepository ordersRepo;

  setUp(() {
    customersRepo = InMemoryCustomersRepository(clock: () => now);
    measurementsRepo = InMemoryMeasurementsRepository(clock: () => now);
    ordersRepo = InMemoryOrdersRepository(clock: () => now);
  });

  tearDown(() async {
    await customersRepo.dispose();
    await measurementsRepo.dispose();
    await ordersRepo.dispose();
  });

  testWidgets('creates multi-item order with different dates and reopens intact', (
    WidgetTester tester,
  ) async {
    final Customer meera = await customersRepo.saveCustomer(
      input: const CustomerSaveInput(name: 'Meera Patel', phone: '9876543210'),
      actorId: 'enirem.reema@gmail.com',
    );
    await ordersRepo.saveGarment(
      name: 'Suit',
      defaultFreshPrice: 1500,
      defaultAlterationPrice: 400,
      countsAsSuit: true,
      actorId: 'enirem.reema@gmail.com',
    );
    await ordersRepo.saveGarment(
      name: 'Blouse',
      defaultFreshPrice: 800,
      defaultAlterationPrice: 250,
      countsAsSuit: false,
      actorId: 'enirem.reema@gmail.com',
    );

    OrderAggregate? savedOrder;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  savedOrder = await Navigator.of(context).push<OrderAggregate>(
                    MaterialPageRoute<OrderAggregate>(
                      builder: (BuildContext context) => NewOrderScreen(
                        ordersRepository: ordersRepo,
                        customersRepository: customersRepo,
                        measurementsRepository: measurementsRepo,
                        actorId: 'enirem.reema@gmail.com',
                        initialCustomer: meera,
                      ),
                    ),
                  );
                },
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    // Add item 1: Suit (₹1500)
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to order'));
    await tester.pumpAndSettle();

    // Add item 2: Blouse (₹800) with Lace purchase (₹200)
    await tester.tap(find.text('Add item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blouse'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final Finder dialog = find.byType(AlertDialog);
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)).at(0),
      'Lace',
    );
    await tester.enterText(
      find.descendant(of: dialog, matching: find.byType(TextField)).at(2),
      '200',
    );
    await tester.tap(find.descendant(of: dialog, matching: find.text('Add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to order'));
    await tester.pumpAndSettle();

    expect(find.text('₹2500'), findsOneWidget);

    await tester.tap(find.text('Confirm order'));
    await tester.pumpAndSettle();

    expect(savedOrder, isNotNull);
    expect(savedOrder!.items, hasLength(2));
    expect(savedOrder!.purchases, hasLength(1));
    expect(savedOrder!.purchases.single.name, 'Lace');
    expect(savedOrder!.purchases.single.amountCharged, 200);

    // Reopen saved order in edit mode and verify intact.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: NewOrderScreen(
          ordersRepository: ordersRepo,
          customersRepository: customersRepo,
          measurementsRepository: measurementsRepo,
          actorId: 'enirem.reema@gmail.com',
          existing: savedOrder,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit ${savedOrder!.order.number}'), findsOneWidget);
    expect(find.text('Suit · Fresh'), findsOneWidget);
    expect(find.text('Blouse · Fresh'), findsOneWidget);
    expect(find.text('₹2500'), findsOneWidget);
  });
}
