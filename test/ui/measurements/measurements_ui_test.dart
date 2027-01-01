import 'package:enirem/app/theme.dart';
import 'package:enirem/modules/customers/customers.dart';
import 'package:enirem/ui/measurements/measurements_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late InMemoryMeasurementsRepository repo;
  late CustomerProfile profile;

  setUp(() {
    now = DateTime.utc(2027, 1, 1, 10, 0);
    repo = InMemoryMeasurementsRepository(clock: () => now);
    profile = CustomerProfile(
      id: 'prof-1',
      customerId: 'cust-1',
      name: 'Self',
      isDefault: true,
      createdAt: now,
      createdBy: 'enirem.reema@gmail.com',
      updatedAt: now,
    );
  });

  tearDown(() => repo.dispose());

  testWidgets('enters free text with fraction button and saves offline version', (
    WidgetTester tester,
  ) async {
    Measurement? savedResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  savedResult = await Navigator.of(context).push<Measurement>(
                    MaterialPageRoute<Measurement>(
                      builder: (BuildContext context) => MeasurementFormScreen(
                        repository: repo,
                        profile: profile,
                        actorId: 'enirem.reema@gmail.com',
                        initialTemplateId: kKameezTemplateId,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // First field is Length; enter 42 and tap 1/2 fraction button.
    await tester.enterText(find.byType(TextField).at(0), '42');
    await tester.tap(find.text('1/2'));
    await tester.pumpAndSettle();

    // Second field is Chest; enter 16/9 verbatim.
    await tester.enterText(find.byType(TextField).at(1), '16/9');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save measurement'));
    await tester.pumpAndSettle();

    expect(savedResult, isNotNull);
    expect(savedResult!.values['Length'], '42 1/2');
    expect(savedResult!.values['Chest'], '16/9');

    // Reopening shows history with that saved version.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: MeasurementHistoryScreen(
          repository: repo,
          profile: profile,
          actorId: 'enirem.reema@gmail.com',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kameez'), findsWidgets);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('42 1/2 in'), findsOneWidget);
    expect(find.text('16/9 in'), findsOneWidget);
  });

  testWidgets('re-measuring keeps old version in history', (
    WidgetTester tester,
  ) async {
    await repo.saveMeasurement(
      input: MeasurementSaveInput(
        profileId: profile.id,
        templateId: kKameezTemplateId,
        values: const <String, String>{'Length': '40', 'Chest': '36'},
        date: DateTime.utc(2027, 1, 1),
      ),
      actorId: 'reema',
    );
    now = DateTime.utc(2027, 1, 15);
    await repo.saveMeasurement(
      input: MeasurementSaveInput(
        profileId: profile.id,
        templateId: kKameezTemplateId,
        values: const <String, String>{'Length': '41', 'Chest': '37'},
        date: DateTime.utc(2027, 1, 15),
      ),
      actorId: 'uzair',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: MeasurementHistoryScreen(
          repository: repo,
          profile: profile,
          actorId: 'reema',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('41 in'), findsOneWidget);
    expect(find.text('40 in'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
  });

  testWidgets('templates screen lists defaults and adds custom Blouse template', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildEniRemTheme(),
        home: MeasurementTemplatesScreen(
          repository: repo,
          actorId: 'reema',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kameez'), findsOneWidget);
    expect(find.text('Bottom (pant/salwar)'), findsOneWidget);

    await tester.tap(find.byTooltip('Add template'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Blouse');
    await tester.enterText(
      find.byType(TextField).at(1),
      'Length, Chest, Waist, Neck',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Blouse'), findsWidgets);
    expect(find.text('Length · Chest · Waist · Neck'), findsOneWidget);
  });

  testWidgets('measurement form renders cleanly at 2.0x text scale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: MaterialApp(
          theme: buildEniRemTheme(),
          home: MeasurementFormScreen(
            repository: repo,
            profile: profile,
            actorId: 'reema',
            initialTemplateId: kKameezTemplateId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Save measurement'), findsOneWidget);
  });
}
