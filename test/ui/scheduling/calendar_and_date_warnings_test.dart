import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/modules/scheduling/scheduling.dart';
import 'package:enirem/ui/orders/order_item_editor_screen.dart';
import 'package:enirem/ui/scheduling/scheduling_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime today = DateTime(2027, 1, 10);
  final DateTime defaultDeliveryDate = today.add(const Duration(days: 3));

  Garment suitGarment() => Garment(
    id: 'gar-suit',
    name: 'Kameez Shalwar',
    templateIds: const <String>[],
    defaultFreshPrice: 1500,
    defaultAlterationPrice: 400,
    countsAsSuit: true,
    active: true,
    createdAt: today,
    createdBy: 'enirem.reema@gmail.com',
    updatedAt: today,
  );

  CustomerProfile selfProfile() => CustomerProfile(
    id: 'prof-1',
    customerId: 'cust-1',
    name: 'Self',
    isDefault: true,
    createdAt: today,
    createdBy: 'enirem.reema@gmail.com',
    updatedAt: today,
  );

  OrderItem makeSuitItem({
    required String id,
    required DateTime deliveryDate,
  }) =>
      OrderItem(
        id: id,
        orderId: 'ord-1',
        garmentId: 'gar-suit',
        garmentName: 'Kameez Shalwar',
        profileId: 'prof-1',
        workType: WorkType.fresh,
        countsAsSuit: true,
        price: 1500,
        deliveryDate: deliveryDate,
        status: OrderItemStatus.booked,
        createdAt: today,
        createdBy: 'enirem.reema@gmail.com',
        updatedAt: today,
      );

  testWidgets('fifth suit warns on date picker but still saves', (
    WidgetTester tester,
  ) async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    addTearDown(orders.dispose);
    addTearDown(measurements.dispose);
    addTearDown(scheduling.dispose);

    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'ENR-0001',
        customerId: 'cust-1',
        orderDate: today,
        createdAt: today,
        createdBy: 'enirem.reema@gmail.com',
        updatedAt: today,
      ),
      items: List<OrderItem>.generate(
        4,
        (int i) => makeSuitItem(id: 'item-$i', deliveryDate: defaultDeliveryDate),
      ),
      purchases: const <Purchase>[],
      actorId: 'enirem.reema@gmail.com',
    );

    OrderItemDraft? savedDraft;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Builder(
          builder: (BuildContext context) {
            return Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    savedDraft = await Navigator.of(context)
                        .push<OrderItemDraft>(
                          MaterialPageRoute<OrderItemDraft>(
                            builder: (_) => OrderItemEditorScreen(
                              orderId: 'ord-2',
                              garments: <Garment>[suitGarment()],
                              profiles: <CustomerProfile>[selfProfile()],
                              measurementsRepository: measurements,
                              schedulingRepository: scheduling,
                              actorId: 'enirem.reema@gmail.com',
                              today: today,
                            ),
                          ),
                        );
                  },
                  child: const Text('Open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('1 order · 4 items · 4/4 suits due'), findsOneWidget);
    expect(
      find.text('This will be suit 5 of 4 for this date.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Add to order'));
    await tester.pumpAndSettle();

    expect(savedDraft, isNotNull);
    expect(savedDraft!.item.garmentName, 'Kameez Shalwar');
  });

  testWidgets('holiday note is shown on date picker and still saves', (
    WidgetTester tester,
  ) async {
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    addTearDown(orders.dispose);
    addTearDown(measurements.dispose);
    addTearDown(scheduling.dispose);

    await scheduling.markDay(
      date: defaultDeliveryDate,
      type: CalendarDayType.holiday,
      note: 'Eid break',
      actorId: 'enirem.reema@gmail.com',
    );

    OrderItemDraft? savedDraft;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Builder(
          builder: (BuildContext context) {
            return Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    savedDraft = await Navigator.of(context)
                        .push<OrderItemDraft>(
                          MaterialPageRoute<OrderItemDraft>(
                            builder: (_) => OrderItemEditorScreen(
                              orderId: 'ord-2',
                              garments: <Garment>[suitGarment()],
                              profiles: <CustomerProfile>[selfProfile()],
                              measurementsRepository: measurements,
                              schedulingRepository: scheduling,
                              actorId: 'enirem.reema@gmail.com',
                              today: today,
                            ),
                          ),
                        );
                  },
                  child: const Text('Open'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Marked as Holiday: Eid break.'), findsOneWidget);

    await tester.tap(find.text('Add to order'));
    await tester.pumpAndSettle();

    expect(savedDraft, isNotNull);
  });

  testWidgets('CalendarScreen shows deliveries, marks day, and updates limit', (
    WidgetTester tester,
  ) async {
    final InMemoryCustomersRepository customers = InMemoryCustomersRepository();
    final InMemoryMeasurementsRepository measurements =
        InMemoryMeasurementsRepository();
    final InMemoryOrdersRepository orders = InMemoryOrdersRepository();
    final InMemorySchedulingRepository scheduling =
        InMemorySchedulingRepository(
          ordersRepository: orders,
          clock: () => today,
        );
    addTearDown(customers.dispose);
    addTearDown(measurements.dispose);
    addTearDown(orders.dispose);
    addTearDown(scheduling.dispose);

    final Customer reema = await customers.saveCustomer(
      input: const CustomerSaveInput(name: 'Reema', phone: '9876543210'),
      actorId: 'enirem.reema@gmail.com',
    );
    await orders.saveOrder(
      order: Order(
        id: 'ord-1',
        number: 'ENR-0001',
        customerId: reema.id,
        orderDate: today,
        createdAt: today,
        createdBy: 'enirem.reema@gmail.com',
        updatedAt: today,
      ),
      items: <OrderItem>[makeSuitItem(id: 'item-1', deliveryDate: today)],
      purchases: const <Purchase>[],
      actorId: 'enirem.reema@gmail.com',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Scaffold(
          body: CalendarScreen(
            schedulingRepository: scheduling,
            ordersRepository: orders,
            customersRepository: customers,
            measurementsRepository: measurements,
            actorId: 'enirem.reema@gmail.com',
            clock: () => today,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 order · 1 item · 1/4 suits'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Reema · ENR-0001'), 200);
    expect(find.text('Reema · ENR-0001'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Mark day'), -200);
    await tester.tap(find.text('Mark day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reserved'));
    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Eid, family wedding'),
      'Wedding rush',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Reserved'), findsOneWidget);
    expect(find.text('Wedding rush'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Wedding rush'), findsNothing);

    await tester.scrollUntilVisible(find.byTooltip('Suit limit'), -200);
    await tester.tap(find.byTooltip('Suit limit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '4'), '6');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('1 order · 1 item · 1/6 suits'), findsOneWidget);
  });
}
