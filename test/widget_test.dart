import 'package:flutter_test/flutter_test.dart';
import 'package:dughry/main.dart';

void main() {
  testWidgets('DUGHRY opens the Arabic customer dashboard', (tester) async {
    await tester.pumpWidget(const DughryApp());
    await tester.pumpAndSettle();

    expect(find.textContaining('دوجري |'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
  });
}
