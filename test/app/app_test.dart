import 'package:enirem/app/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BoutiqueApp renders app title', (WidgetTester tester) async {
    await tester.pumpWidget(const BoutiqueApp());

    expect(find.text('Boutique Manager'), findsOneWidget);
  });
}
