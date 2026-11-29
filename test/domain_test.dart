import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dughry/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DughryNotificationStore.items.clear();
    DughryPortalStore.records.clear();
    DughryPortalStore.latestActiveSession = null;
    DughryPortalStore.latestCustomerSession = null;
    DughryAppStateStore.categoryVisibility.clear();
    DughryAppStateStore.categories.removeWhere((v) => v.id.startsWith('custom_'));
    DughryLocationStore.availabilityOverrides.clear();
    DughryLocationStore.areaAvailabilityOverrides.clear();
    DughryCommerceStore.entries.clear();
    DughryCommerceStore.orders.clear();
    DughryAppStateStore.cartItems.clear();
    DughryAppStateStore.orders.clear();
    DughryLocationStore.selectedGovernorateId = 'cairo';
    DughryLocationStore.selectedCenter = 'مدينة نصر';
    DughryLocationStore.isGpsSynced = false;
  });

  tearDown(() {
    DughryAppStateStore.cartItems.clear();
    DughryAppStateStore.orders.clear();
  });

  test('the location catalogue contains all 27 governorates', () {
    expect(DughryLocationStore.governorates, hasLength(27));
    expect(DughryAppStateStore.categories, hasLength(10));
  });

  test('Minya is available only in El Adwa', () {
    DughryLocationStore.selectedGovernorateId = 'minya';
    DughryLocationStore.selectedCenter = 'مركز العدوة';
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);

    DughryLocationStore.selectedCenter = 'مركز بني مزار';
    expect(DughryLocationStore.isCurrentAreaAvailable, isFalse);
  });

  test('in-app notifications persist and can be marked read by their owner', () async {
    await DughryNotificationStore.add('user-1', 'طلب جديد', 'وصل طلب شراء');
    final notification = DughryNotificationStore.forUser('user-1').single;
    expect(DughryNotificationStore.unreadCount('user-1'), 1);
    await DughryNotificationStore.markRead(notification.id, 'user-1');
    expect(DughryNotificationStore.unreadCount('user-1'), 0);
    DughryNotificationStore.items.clear();
    await DughryNotificationStore.restore();
    expect(DughryNotificationStore.forUser('user-1').single.isRead, isTrue);
  });

  test('registration applications and administrator decisions persist locally', () async {
    final record = RegistrationRequestRecord(
      id: 'REQ-LOCAL-1',
      role: UserRoleType.merchant,
      fullName: 'تاجر تجريبي',
      phone: '01000000000',
      governorateAr: 'القاهرة',
      addressOrCenter: 'مدينة نصر',
      primaryDetail: 'مطعم',
      secondaryDetail: 'مطعم تجريبي',
      status: RegistrationStatus.pendingAdmin,
    );
    await DughryPortalStore.addRequest(record);
    await DughryPortalStore.updateStatus(record.id, RegistrationStatus.active);
    DughryPortalStore.records.clear();
    DughryPortalStore.latestActiveSession = null;
    await DughryPortalStore.restore();
    expect(DughryPortalStore.records.single.status, RegistrationStatus.active);
    expect(DughryPortalStore.latestActiveSession?.id, record.id);
  });

  test('merchant and open-market entries persist locally and remain pending until approved', () async {
    final entry = DughryManagedEntry(
      id: 'ENT-TEST',
      ownerId: 'seller-1',
      kind: DughryEntryKind.openMarket,
      categoryId: 'open_market',
      title: 'كرسي مستعمل',
      description: 'حالة جيدة',
      price: 500,
      governorateId: 'cairo',
      areaName: 'مدينة نصر',
      status: DughryEntryStatus.pending,
      createdAt: DateTime(2026, 11, 29),
    );
    await DughryCommerceStore.saveEntry(entry, actorId: 'seller-1');
    expect(DughryCommerceStore.visibleInArea('cairo', 'مدينة نصر'), isEmpty);

    await DughryCommerceStore.moderate('ENT-TEST', DughryEntryStatus.approved);
    expect(DughryCommerceStore.visibleInArea('cairo', 'مدينة نصر'), hasLength(1));

    DughryCommerceStore.entries.clear();
    await DughryCommerceStore.restore();
    expect(DughryCommerceStore.entries.single.title, 'كرسي مستعمل');
    expect(DughryCommerceStore.entries.single.status, DughryEntryStatus.approved);
  });

  test('open-market purchase requests are sent only for approved available items', () async {
    final entry = DughryManagedEntry(
      id: 'ENT-BUY',
      ownerId: 'seller-2',
      kind: DughryEntryKind.openMarket,
      categoryId: 'open_market',
      title: 'مكتب',
      description: 'مستعمل',
      price: 750,
      governorateId: 'giza',
      areaName: 'الهرم',
      status: DughryEntryStatus.approved,
      createdAt: DateTime(2026, 11, 29),
    );
    final order = await DughryCommerceStore.requestPurchase(
      entry, 'buyer-1', requestDetails: 'التاريخ: 2026-12-01 • الوقت: 10:00',
    );
    expect(order, isNotNull);
    expect(DughryCommerceStore.orders.single.sellerId, 'seller-2');
    expect(DughryCommerceStore.orders.single.requestDetails, contains('2026-12-01'));
    await DughryCommerceStore.updateOrderStatus(order!.id, 'seller-2', 'تم قبول الطلب');
    expect(DughryCommerceStore.orders.single.requestDetails, contains('10:00'));
    expect(await DughryCommerceStore.requestPurchase(entry, 'seller-2'), isNull);
  });

  test('a content owner cannot edit another owner entry', () async {
    final entry = DughryManagedEntry(
      id: 'ENT-OWNER',
      ownerId: 'seller-1',
      kind: DughryEntryKind.merchantProduct,
      categoryId: 'restaurants',
      title: 'وجبة',
      description: '',
      price: 100,
      governorateId: 'cairo',
      areaName: 'المعادي',
      createdAt: DateTime(2026, 11, 29),
    );
    await expectLater(
      DughryCommerceStore.saveEntry(entry, actorId: 'seller-2'),
      throwsStateError,
    );
  });

  test('administrator category visibility and custom categories persist locally', () async {
    await DughryAppStateStore.setCategoryAvailability('restaurants', false);
    await DughryAppStateStore.addCustomCategory('خدمات منزلية إضافية', 'خدمات');
    expect(DughryAppStateStore.isCategoryAvailable('restaurants'), isFalse);
    expect(DughryAppStateStore.categories.any((v) => v.titleAr == 'خدمات منزلية إضافية'), isTrue);
    DughryAppStateStore.categories.removeWhere((v) => v.id.startsWith('custom_'));
    DughryAppStateStore.categoryVisibility.clear();
    await DughryAppStateStore.restoreCategories();
    expect(DughryAppStateStore.isCategoryAvailable('restaurants'), isFalse);
    expect(DughryAppStateStore.categories.any((v) => v.titleAr == 'خدمات منزلية إضافية'), isTrue);
  });

  test('area availability can be switched independently and center aliases match', () async {
    DughryLocationStore.selectedGovernorateId = 'minya';
    DughryLocationStore.selectedCenter = 'مركز العدوة';
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
    await DughryLocationStore.setAreaAvailability('minya', 'العدوة', false);
    expect(DughryLocationStore.isCurrentAreaAvailable, isFalse);
    await DughryLocationStore.setAreaAvailability('minya', 'مركز العدوة', true);
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
  });

  test('checkout rejects a cart item from another governorate', () {
    final gizaProduct = DughryAppStateStore.sampleProducts.firstWhere(
      (product) => product.governorateAr == 'الجيزة',
    );
    DughryAppStateStore.addToCart(gizaProduct);

    expect(DughryAppStateStore.checkoutCart('القاهرة - مدينة نصر'), isNull);
    expect(DughryAppStateStore.cartItems, hasLength(1));
    expect(DughryAppStateStore.orders, isEmpty);
  });
}
