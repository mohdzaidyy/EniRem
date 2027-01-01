import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/modules/orders/orders.dart';
import 'package:enirem/ui/orders/orders_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime today = DateTime(2027, 1, 10, 10, 0);
  late InMemoryCustomersRepository customersRepo;
  late InMemoryMeasurementsRepository measurementsRepo;
  late InMemoryOrdersRepository ordersRepo;

  setUp(() {
    customersRepo = InMemoryCustomersRepository(clock: () => today.toUtc());
    measurementsRepo = InMemoryMeasurementsRepository(
      clock: () => today.toUtc(),
    );
    ordersRepo = InMemoryOrdersRepository(clock: () => today.toUtc());
  });

  tearDown(() async {
    await customersRepo.dispose();
    await measurementsRepo.dispose();
    await ordersRepo.dispose();
  });

  testWidgets(
    'yesterday open item appears under Overdue, status changes move order to History, and bought items leave To buy',
    (WidgetTester tester) async {
      final Customer meera = await customersRepo.saveCustomer(
        input: const CustomerSaveInput(name: 'Meera Patel', phone: '9876543210'),
        actorId: 'reema',
      );
      final Customer ananya = await customersRepo.saveCustomer(
        input: const CustomerSaveInput(name: 'Ananya Sharma', phone: '9820011223'),
        actorId: 'reema',
      );

      // Yesterday's open item (Overdue)
      await ordersRepo.saveOrder(
        order: Order(
          id: 'ord-overdue',
          number: 'RM-0001',
          customerId: meera.id,
          orderDate: today.subtract(const Duration(days: 3)),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          OrderItem(
            id: 'item-over',
            orderId: 'ord-overdue',
            garmentId: 'g1',
            garmentName: 'Anarkali Suit',
            profileId: 'p1',
            workType: WorkType.fresh,
            price: 1500,
            deliveryDate: today.subtract(const Duration(days: 1)),
            status: OrderItemStatus.stitching,
            countsAsSuit: true,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
        purchases: <Purchase>[
          Purchase(
            id: 'pur-lace',
            itemId: 'item-over',
            name: 'Gold Lace',
            quantity: '2m',
            amountCharged: 200,
            bought: false,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
        actorId: 'reema',
      );

      // Today's open item
      await ordersRepo.saveOrder(
        order: Order(
          id: 'ord-today',
          number: 'RM-0002',
          customerId: ananya.id,
          orderDate: today.subtract(const Duration(days: 1)),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          OrderItem(
            id: 'item-today',
            orderId: 'ord-today',
            garmentId: 'g2',
            garmentName: 'Blouse',
            profileId: 'p2',
            workType: WorkType.fresh,
            price: 800,
            deliveryDate: today,
            status: OrderItemStatus.ready,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
        purchases: const <Purchase>[],
        actorId: 'reema',
      );

      // 1. Home screen: Today shows Ananya, Overdue shows Meera
      await tester.pumpWidget(
        MaterialApp(
          theme: buildEniRemTheme(),
          home: Scaffold(
            body: SafeArea(
              child: HomeScreen(
                ordersRepository: ordersRepo,
                customersRepository: customersRepo,
                measurementsRepository: measurementsRepo,
                actorId: 'reema',
                clock: () => today,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Today (1)'), findsOneWidget);
      expect(find.text('Overdue (1)'), findsOneWidget);
      expect(find.text('Pending (2)'), findsOneWidget);
      expect(find.text('Ananya Sharma'), findsOneWidget);

      await tester.tap(find.text('Overdue (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Meera Patel'), findsOneWidget);
      expect(find.text('₹1700'), findsOneWidget);

      // 2. Open Meera's order and mark Delivered -> moves to History
      await tester.tap(find.text('Meera Patel'));
      await tester.pumpAndSettle();

      expect(find.text('RM-0001'), findsOneWidget);
      await tester.tap(find.text('Delivered'));
      await tester.pumpAndSettle();

      // History screen shows Meera Patel and searches by customer
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey<String>('history-screen'),
          theme: buildEniRemTheme(),
          home: HistoryScreen(
            ordersRepository: ordersRepo,
            customersRepository: customersRepo,
            measurementsRepository: measurementsRepo,
            actorId: 'reema',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Meera Patel'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ananya');
      await tester.pumpAndSettle();
      expect(find.text('No matching orders'), findsOneWidget);

      // 3. To buy screen: Ananya's purchase leaves when marked Bought
      await ordersRepo.saveOrder(
        order: Order(
          id: 'ord-today',
          number: 'RM-0002',
          customerId: ananya.id,
          orderDate: today.subtract(const Duration(days: 1)),
          createdAt: today.toUtc(),
          createdBy: 'reema',
          updatedAt: today.toUtc(),
        ),
        items: <OrderItem>[
          OrderItem(
            id: 'item-today',
            orderId: 'ord-today',
            garmentId: 'g2',
            garmentName: 'Blouse',
            profileId: 'p2',
            workType: WorkType.fresh,
            price: 800,
            deliveryDate: today,
            status: OrderItemStatus.ready,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
        purchases: <Purchase>[
          Purchase(
            id: 'pur-hooks',
            itemId: 'item-today',
            name: 'Brass Hooks',
            quantity: '1 pack',
            amountCharged: 50,
            bought: false,
            createdAt: today.toUtc(),
            createdBy: 'reema',
            updatedAt: today.toUtc(),
          ),
        ],
        actorId: 'reema',
      );

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey<String>('to-buy-screen'),
          theme: buildEniRemTheme(),
          home: ToBuyScreen(
            ordersRepository: ordersRepo,
            customersRepository: customersRepo,
            actorId: 'reema',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Brass Hooks (1 pack)'), findsOneWidget);
      await tester.tap(find.text('Bought'));
      await tester.pumpAndSettle();

      expect(find.text('Brass Hooks (1 pack)'), findsNothing);
      expect(find.text('Nothing to buy'), findsOneWidget);
    },
  );
}
