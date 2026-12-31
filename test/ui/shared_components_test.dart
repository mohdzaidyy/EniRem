import 'package:enirem/app/theme.dart';
import 'package:enirem/ui/shared/shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: buildEniRemTheme(),
    home: Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(16), child: child))),
  );
}

void main() {
  testWidgets('primary and secondary buttons meet 52dp min height', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      _wrap(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            EniRemPrimaryButton(label: 'Save', onPressed: () => taps++),
            const SizedBox(height: 8),
            EniRemSecondaryButton(label: 'Draft', onPressed: () => taps++),
          ],
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(EniRemPrimaryButton)).height,
      greaterThanOrEqualTo(EniRemSpacing.buttonHeight),
    );
    expect(
      tester.getSize(find.byType(EniRemSecondaryButton)).height,
      greaterThanOrEqualTo(EniRemSpacing.buttonHeight),
    );

    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Draft'));
    expect(taps, 2);
  });

  testWidgets('text field keeps label visible above input', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const EniRemTextField(
          label: 'Customer name',
          hintText: 'Meera Patel',
          errorText: 'Required',
        ),
      ),
    );

    expect(find.text('Customer name'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);
    final double labelY = tester.getTopLeft(find.text('Customer name')).dy;
    final double fieldY = tester.getTopLeft(find.byType(TextField)).dy;
    expect(labelY, lessThan(fieldY));
  });

  testWidgets('segmented control and underline tabs switch selection', (
    WidgetTester tester,
  ) async {
    int segment = 0;
    int tab = 0;

    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                EniRemSegmentedControl<int>(
                  segments: const <(int, String)>[
                    (0, 'Today'),
                    (1, 'Week'),
                  ],
                  selected: segment,
                  onChanged: (int v) => setState(() => segment = v),
                ),
                const SizedBox(height: 12),
                EniRemUnderlineTabs(
                  tabs: const <String>['Overview', 'Files'],
                  selectedIndex: tab,
                  onChanged: (int i) => setState(() => tab = i),
                ),
              ],
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(segment, 1);

    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    expect(tab, 1);
  });

  testWidgets('status chip includes text label and toast triggers', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (BuildContext context) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const EniRemStatusChip(
                  label: 'Ready',
                  tone: EniRemStatusTone.success,
                ),
                const SizedBox(height: 12),
                EniRemPrimaryButton(
                  label: 'Notify',
                  onPressed: () => showEniRemToast(
                    context,
                    message: 'Draft saved',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    expect(find.text('Ready'), findsOneWidget);
    await tester.tap(find.text('Notify'));
    await tester.pumpAndSettle();
    expect(find.text('Draft saved'), findsOneWidget);
  });

  testWidgets('order card displays customer, garment, date, status, balance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        const EniRemOrderCard(
          customerName: 'Ananya Sharma',
          garmentSummary: 'Anarkali suit',
          dueDateLabel: '14 Jan',
          statusLabel: 'Stitching',
          statusTone: EniRemStatusTone.primary,
          balanceLabel: '₹1,400',
        ),
      ),
    );

    expect(find.text('Ananya Sharma'), findsOneWidget);
    expect(find.text('Anarkali suit'), findsOneWidget);
    expect(find.text('14 Jan'), findsOneWidget);
    expect(find.text('Stitching'), findsOneWidget);
    expect(find.text('₹1,400'), findsOneWidget);
  });
}
