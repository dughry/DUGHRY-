import 'package:flutter_test/flutter_test.dart';
import 'package:dughry/main.dart';

void main() {
  testWidgets('DUGHRY opens the customer dashboard in Arabic', (tester) async {
    addTearDown(() => dughryAdminSupabase.auth.stopAutoRefresh());
    await tester.pumpWidget(const DughryApp());
    await tester.pumpAndSettle();

    expect(find.text('دوجري | عميل'), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);
  });
}
