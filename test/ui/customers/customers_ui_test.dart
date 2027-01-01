import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/ui/customers/customers_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: buildEniRemTheme(),
    home: Scaffold(body: SafeArea(child: child)),
  );
}

void main() {
  late InMemoryCustomersRepository repo;
  late InMemoryMeasurementsRepository measurements;

  setUp(() {
    repo = InMemoryCustomersRepository(
      clock: () => DateTime.utc(2027, 1, 1, 9, 0),
    );
    measurements = InMemoryMeasurementsRepository(
      clock: () => DateTime.utc(2027, 1, 1, 9, 0),
    );
  });

  tearDown(() async {
    await repo.dispose();
    await measurements.dispose();
  });

  testWidgets('adds customer, opens detail with Self profile, and opens Measure', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _host(
        CustomersListScreen(
          repository: repo,
          measurementsRepository: measurements,
          actorId: 'enirem.reema@gmail.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No customers yet'), findsOneWidget);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Meera Patel');
    await tester.enterText(find.byType(TextField).at(1), '98765 43210');

    await tester.scrollUntilVisible(
      find.text('Save customer'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save customer'));
    await tester.pumpAndSettle();

    expect(find.text('Meera Patel'), findsWidgets);
    expect(find.text('Self'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);

    // Measure button wired directly on profile card.
    await tester.tap(find.text('Measure'));
    await tester.pumpAndSettle();
    expect(find.text('Measure · Self'), findsOneWidget);
    expect(find.text('Save measurement'), findsOneWidget);
  });

  testWidgets('duplicate phone warns with existing customer', (
    WidgetTester tester,
  ) async {
    await repo.saveCustomer(
      input: const CustomerSaveInput(
        name: 'Ananya Sharma',
        phone: '98765 43210',
      ),
      actorId: 'enirem.reema@gmail.com',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: CustomerFormScreen(
          repository: repo,
          measurementsRepository: measurements,
          actorId: 'enirem.uzair@gmail.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Ananya Duplicate');
    await tester.enterText(find.byType(TextField).at(1), '+91 98765-43210');
    await tester.pumpAndSettle();

    expect(find.text('Phone already saved'), findsOneWidget);
    expect(find.text('Ananya Sharma · 98765 43210'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Save anyway'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save anyway'), findsOneWidget);
  });

  testWidgets('search by name/phone and archive filter work cleanly', (
    WidgetTester tester,
  ) async {
    final Customer zoya = await repo.saveCustomer(
      input: const CustomerSaveInput(name: 'Zoya Khan', phone: '91111 22222'),
      actorId: 'reema',
    );
    await repo.saveCustomer(
      input: const CustomerSaveInput(name: 'Asha Verma', phone: '93333 44444'),
      actorId: 'reema',
    );
    await repo.setArchived(zoya.id, archived: true, actorId: 'reema');

    await tester.pumpWidget(
      _host(
        CustomersListScreen(
          repository: repo,
          measurementsRepository: measurements,
          actorId: 'reema',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Zoya Khan'), findsNothing);

    await tester.tap(find.text('Include archived'));
    await tester.pumpAndSettle();
    expect(find.text('Zoya Khan'), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '9333344444');
    await tester.pumpAndSettle();
    expect(find.text('Asha Verma'), findsOneWidget);
    expect(find.text('Zoya Khan'), findsNothing);
  });
}
