import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dughry/main.dart' as app;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    app.DughryAppStateStore.submitOrderOverride = (_) async {};
    app.DughryAppStateStore.cartItems.clear();
    app.DughryAppStateStore.orders.clear();
    app.DughryLocationStore.selectedGovernorateId = 'cairo';
    app.DughryLocationStore.selectedCenter = 'مدينة نصر';
    await app.DughryAppStateStore.restoreCommerceState();
  });

  test('cart and order history survive a store reload', () async {
    final product = app.DughryCatalogProduct(
      id: 'TEST-PERSISTENCE-1',
      nameAr: 'منتج اختبار الحفظ',
      categoryId: 'restaurants',
      categoryTitleAr: 'مطاعم',
      governorateAr: 'القاهرة',
      price: 125,
      unitLabel: 'لكل قطعة',
      icon: app.DughryAppStateStore.categories.first.icon,
      badge: 'اختبار',
      providerId: 'TEST-MERCHANT-PERSISTENCE',
    );
    app.DughryAppStateStore.providerCatalogProducts.add(product);

    await app.DughryAppStateStore.addToCart(product);
    await app.DughryAppStateStore.addToCart(product);
    expect(app.DughryAppStateStore.totalCartCount, 2);

    app.DughryAppStateStore.cartItems.clear();
    await app.DughryAppStateStore.restoreCommerceState();
    expect(app.DughryAppStateStore.totalCartCount, 2);
    expect(app.DughryAppStateStore.cartItems.single.product.id, product.id);

    final order = await app.DughryAppStateStore.checkoutCart(
      'القاهرة - مدينة نصر',
    );
    expect(order, isNotNull);
    expect(order, hasLength(1));
    expect(app.DughryAppStateStore.cartItems, isEmpty);

    app.DughryAppStateStore.orders.clear();
    await app.DughryAppStateStore.restoreCommerceState();
    expect(app.DughryAppStateStore.orders, hasLength(1));
    expect(app.DughryAppStateStore.orders.single.orderId, order!.single.orderId);
    expect(
      app.DughryAppStateStore.orders.single.totalAmount,
      product.price * 2,
    );
  });
}
