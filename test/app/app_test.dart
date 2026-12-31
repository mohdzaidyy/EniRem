import 'package:enirem/app/app.dart';
import 'package:enirem/app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BoutiqueApp renders EniRem preview and navigation tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const BoutiqueApp());

    expect(find.text('EniRem Design Kit'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
    expect(find.text('New order'), findsWidgets);

    // Floating New order button hides outside Home.
    await tester.tap(find.text('Customers'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Customer directory and profiles arrive in T06.'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('renders cleanly at 2.0x text scale without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: BoutiqueApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('EniRem Design Kit'), findsOneWidget);
  });

  testWidgets('centers content to max 640 on tablet width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BoutiqueApp());
    await tester.pumpAndSettle();

    final RenderBox listBox = tester.renderObject<RenderBox>(
      find.byType(ListView),
    );
    expect(listBox.size.width, lessThanOrEqualTo(EniRemSpacing.maxContentWidth));
  });
}
