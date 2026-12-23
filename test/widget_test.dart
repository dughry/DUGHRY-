import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:dughry/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Supabase.initialize(
      url: 'https://dughry-widget-test.supabase.co',
      publishableKey: 'test-publishable-key',
    );
  });

  testWidgets('DUGHRY opens its Arabic customer dashboard', (tester) async {
    addTearDown(() => dughryAdminSupabase.auth.stopAutoRefresh());
    await tester.pumpWidget(const DughryApp());
    // The dashboard intentionally contains repeating floating animations.
    // Pump a bounded frame rather than waiting for an animation to settle.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('دوجري | عميل'), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);
  });
}
