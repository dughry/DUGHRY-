import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dughry/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  setUp(() {
    DughryAppStateStore.cartItems.clear();
    DughryAppStateStore.orders.clear();
    DughryAppStateStore.submitOrderOverride = null;
    DughryLocationStore.selectedGovernorateId = 'cairo';
    DughryLocationStore.selectedCenter = 'مدينة نصر';
    DughryLocationStore.isGpsSynced = false;
    DughryLocationStore.centerAvailabilityOverrides.clear();
    DughryLocationStore.availabilityOverrides.clear();
    DughryAppStateStore.hiddenCategoryIds.clear();
  });

  tearDown(() {
    DughryAppStateStore.cartItems.clear();
    DughryAppStateStore.orders.clear();
    DughryAppStateStore.submitOrderOverride = null;
  });

  test('legacy provider category keys map to the customer category IDs', () {
    expect(UserRoleType.normalizeCategoryKey('restaurant'), 'restaurants');
    expect(UserRoleType.normalizeCategoryKey('restaurants'), 'restaurants');
    expect(UserRoleType.fromCategoryKey('restaurants'), UserRoleType.restaurantOwner);

    final provider = ProviderDirectoryRecord.fromRemote({
      'provider_id': 'REQ-TEST-RESTAURANT',
      'role': 'merchant',
      'display_name': 'مطعم اختبار',
      'governorate_ar': 'القاهرة',
      'center_ar': 'مدينة نصر',
      'category_key': 'restaurants',
      'primary_detail': 'وجبات',
    });
    expect(provider.role, UserRoleType.restaurantOwner);
    expect(provider.categoryKey, 'restaurants');
    expect(provider.governorateAr, 'القاهرة');
    expect(provider.addressOrCenter, 'مدينة نصر');
  });

  test('every provider type resolves from its server role value', () {
    for (final role in UserRoleType.registrationOptions) {
      expect(
        UserRoleType.fromProviderRecord(
          providerType: role.name,
          storedRole: 'merchant',
        ),
        role,
        reason: 'Each server provider_type must restore its matching role',
      );
    }
  });

  test('provider roles resolve from authenticated application and legacy category data', () {
    expect(
      UserRoleType.fromProviderRecord(
        providerType: 'merchant',
        storedRole: 'merchant',
        categoryKey: 'restaurants',
      ),
      UserRoleType.restaurantOwner,
    );
    expect(
      UserRoleType.fromProviderRecord(
        providerType: 'doctor',
        storedRole: 'merchant',
      ),
      UserRoleType.doctor,
    );
    expect(
      UserRoleType.fromProviderRecord(
        providerType: 'technician',
        storedRole: 'merchant',
      ),
      UserRoleType.technician,
    );
    expect(
      UserRoleType.fromProviderRecord(
        providerType: 'merchant',
        storedRole: 'merchant',
      ),
      UserRoleType.merchant,
    );
  });

  test('all eleven provider account types map to a customer-facing category and catalog label', () {
    expect(UserRoleType.registrationOptions, hasLength(11));
    for (final role in UserRoleType.registrationOptions) {
      expect(role.isProvider, isTrue, reason: role.name);
      expect(role.categoryKey, isNotEmpty, reason: role.name);
      expect(
        UserRoleType.fromCategoryKey(role.categoryKey),
        role,
        reason: 'Provider type ${role.name} must map back from ${role.categoryKey}',
      );
      expect(
        DughryAppStateStore.categories.any((category) => category.id == role.categoryKey),
        isTrue,
        reason: 'Missing customer category for ${role.name}',
      );
      expect(role.catalogItemLabel, isNotEmpty, reason: role.name);
      expect(role.defaultUnitLabel, isNotEmpty, reason: role.name);
    }
    expect(
      UserRoleType.fromProviderRecord(
        providerType: 'lawyer',
        storedRole: 'merchant',
      ),
      UserRoleType.lawyer,
    );
    expect(UserRoleType.lawyer.categoryKey, 'lawyers');
    expect(UserRoleType.lawyer.catalogItemLabel, isNotEmpty);
  });

  test('Nasr City administrative labels resolve to the same customer area', () {
    final areas = DughryLocationStore.areasForGovernorate('cairo');
    expect(areas, contains('مدينة نصر'));
    expect(areas.where((area) =>
        DughryLocationStore.normalizeAreaLabel(area) ==
        DughryLocationStore.normalizeAreaLabel('مدينة نصر')), hasLength(1));
    expect(
      DughryLocationStore.normalizeAreaLabel('قسم أول مدينة نصر'),
      DughryLocationStore.normalizeAreaLabel('مدينة نصر'),
    );
    expect(
      DughryLocationStore.normalizeAreaLabel('قسم ثانمدينةنصر'),
      DughryLocationStore.normalizeAreaLabel('مدينة نصر'),
    );
    expect(DughryLocationStore.canonicalAreaLabel('قسم أول مدينة نصر'), 'مدينة نصر');
    expect(DughryLocationStore.areasForGovernorate('cairo'), isNot(contains('قسم أول مدينة نصر')));
    expect(DughryLocationStore.canonicalServiceCityLabel('مدينة نصر - قرية طموه'), 'مدينة نصر');
  });

  test('professional booking departments have independent lifecycle labels', () {
    expect(DughryProfessionalServiceFlow.isProfessionalCategory('doctor_booking'), isTrue);
    expect(DughryProfessionalServiceFlow.isProfessionalCategory('technicians'), isTrue);
    expect(DughryProfessionalServiceFlow.isProfessionalCategory('lawyers'), isTrue);
    expect(DughryProfessionalServiceFlow.isProfessionalCategory('transport'), isFalse);
    expect(DughryProfessionalServiceFlow.departmentLabel('doctor_booking'), 'حجز الدكتور');
    expect(DughryProfessionalServiceFlow.departmentLabel('technicians'), 'خدمات الفني');
    expect(DughryProfessionalServiceFlow.departmentLabel('lawyers'), 'الاستشارات القانونية');
    expect(DughryProfessionalServiceFlow.bookingStatusLabel('pending_provider'), contains('تأكيد'));
    expect(DughryProfessionalServiceFlow.bookingStatusLabel('awaiting_customer_confirmation'), contains('العميل'));
    expect(DughryProfessionalServiceFlow.bookingStatusLabel('customer_confirmed'), contains('أكد'));
  });

  test('professional customer orders remain recognizable without nested order-item reads', () {
    final order = DughryOrderRecord(
      orderId: 'ORD-PROFESSIONAL-TEST',
      createdAt: DateTime(2026, 12, 19),
      governorateAr: 'القاهرة',
      summaryText: 'حجز كشف',
      totalAmount: 250,
      statusText: 'بانتظار تأكيد الموعد',
      serviceScheduledAt: DateTime(2026, 12, 20, 10),
      serviceMode: 'clinic',
    );
    expect(order.isProfessionalService, isTrue);
  });

  test('a professional booking cannot mix departments or providers in one checkout', () async {
    final doctor = DughryCatalogProduct(
      id: 'TEST-DOCTOR-1',
      nameAr: 'كشف اختبار',
      categoryId: 'doctor_booking',
      categoryTitleAr: 'حجز دكتور',
      governorateAr: 'القاهرة',
      price: 250,
      unitLabel: 'للكشف',
      icon: DughryAppStateStore.categories.first.icon,
      badge: 'اختبار',
      providerId: 'TEST-DOCTOR-PROVIDER',
    );
    final technician = DughryCatalogProduct(
      id: 'TEST-TECH-1',
      nameAr: 'زيارة فني اختبار',
      categoryId: 'technicians',
      categoryTitleAr: 'فنيين',
      governorateAr: 'القاهرة',
      price: 150,
      unitLabel: 'للزيارة',
      icon: DughryAppStateStore.categories.first.icon,
      badge: 'اختبار',
      providerId: 'TEST-TECH-PROVIDER',
    );
    await DughryAppStateStore.addToCart(doctor);
    await DughryAppStateStore.addToCart(technician);
    await expectLater(
      DughryAppStateStore.checkoutCart('القاهرة - مدينة نصر'),
      throwsA(isA<StateError>()),
    );
    expect(DughryAppStateStore.cartItems, hasLength(2));
    expect(DughryAppStateStore.orders, isEmpty);
  });

  test('the location catalogue contains all 27 governorates', () {
    expect(DughryLocationStore.governorates, hasLength(27));
    expect(DughryAppStateStore.categories, hasLength(12));
    expect(
      DughryAppStateStore.categories.any((category) => category.id == 'supermarkets'),
      isTrue,
    );
  });

  test('the administrative catalogue includes every governorate and El Adwa', () {
    expect(DughryLocationStore.officialDistricts, hasLength(27));
    final total = DughryLocationStore.officialDistricts.values
        .fold<int>(0, (sum, areas) => sum + areas.length);
    expect(total, greaterThanOrEqualTo(365));
    expect(DughryLocationStore.areasForGovernorate('minya'), contains('العدوة'));
    expect(DughryLocationStore.areasForGovernorate('minya'), contains('مغاغة'));
    for (final governorate in DughryLocationStore.governorates) {
      expect(DughryLocationStore.areasForGovernorate(governorate.id), isNotEmpty,
          reason: 'Missing administrative areas for ${governorate.nameAr}');
    }
  });

  test('all 27 governorates and their cities are available by default', () {
    expect(DughryLocationStore.governorates, hasLength(27));
    for (final governorate in DughryLocationStore.governorates) {
      expect(DughryLocationStore.isGovernorateAvailable(governorate), isTrue,
          reason: governorate.nameAr);
      final centers = DughryLocationStore.areasForGovernorate(governorate.id);
      expect(centers, isNotEmpty, reason: governorate.nameAr);
      for (final center in centers) {
        expect(DughryLocationStore.isCenterAvailable(governorate.id, center), isTrue,
            reason: '${governorate.nameAr} - $center');
      }
    }
    DughryLocationStore.selectedGovernorateId = 'minya';
    DughryLocationStore.selectedCenter = 'مركز بني مزار';
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
  });

  test('admin can suspend and reactivate an approved provider account', () {
    final record = RegistrationRequestRecord(
      id: 'REQ-TEST-1',
      role: UserRoleType.technician,
      fullName: 'فني اختبار',
      phone: '01000000000',
      governorateAr: 'القاهرة',
      addressOrCenter: 'مدينة نصر',
      primaryDetail: 'كهرباء',
      secondaryDetail: 'خبرة',
      status: RegistrationStatus.active,
    );
    DughryPortalStore.records
      ..clear()
      ..add(record);
    DughryPortalStore.updateStatus(record.id, RegistrationStatus.suspended);
    expect(DughryPortalStore.records.single.status, RegistrationStatus.suspended);
    DughryPortalStore.updateStatus(record.id, RegistrationStatus.active);
    expect(DughryPortalStore.records.single.status, RegistrationStatus.active);
    DughryPortalStore.records.clear();
  });

  test('center availability defaults match the launch rollout', () {
    expect(DughryLocationStore.isCenterAvailable('cairo', 'مدينة نصر'), isTrue);
    expect(DughryLocationStore.isCenterAvailable('giza', 'الدقي'), isTrue);
    expect(DughryLocationStore.isCenterAvailable('minya', 'مركز العدوة'), isTrue);
    expect(DughryLocationStore.isGovernorateAvailable(DughryLocationStore.currentGovernorate), isTrue);
    expect(DughryLocationStore.isCenterAvailable('minya', 'العدوة'), isTrue);
    expect(DughryLocationStore.isCenterAvailable('minya', 'مغاغة'), isTrue);
    expect(DughryLocationStore.isCenterAvailable('alexandria', 'سموحة'), isTrue);
    expect(DughryLocationStore.isGovernorateAvailable(
      DughryLocationStore.governorates.firstWhere((gov) => gov.id == 'aswan'),
    ), isTrue);
  });

  test('closing a governorate closes its otherwise enabled centers', () {
    DughryLocationStore.selectedGovernorateId = 'minya';
    DughryLocationStore.selectedCenter = 'مركز العدوة';
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
    DughryLocationStore.availabilityOverrides['minya'] = false;
    expect(DughryLocationStore.isCurrentAreaAvailable, isFalse);
    DughryLocationStore.availabilityOverrides['minya'] = true;
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
  });

  test('admin center overrides control current area availability', () {
    DughryLocationStore.selectedGovernorateId = 'alexandria';
    DughryLocationStore.selectedCenter = 'سموحة';
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
    DughryLocationStore.centerAvailabilityOverrides['alexandria::سموحة'] = false;
    expect(DughryLocationStore.isCurrentAreaAvailable, isFalse);
    DughryLocationStore.centerAvailabilityOverrides['alexandria::سموحة'] = true;
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
    DughryLocationStore.availabilityOverrides['alexandria'] = false;
    expect(DughryLocationStore.isCurrentAreaAvailable, isFalse);
    DughryLocationStore.availabilityOverrides['alexandria'] = true;
    expect(DughryLocationStore.isCurrentAreaAvailable, isTrue);
  });

  test('admin can hide and restore a customer category', () {
    expect(DughryAppStateStore.isCategoryVisible('restaurants'), isTrue);
    DughryAppStateStore.hiddenCategoryIds.add('restaurants');
    expect(DughryAppStateStore.isCategoryVisible('restaurants'), isFalse);
    DughryAppStateStore.hiddenCategoryIds.remove('restaurants');
    expect(DughryAppStateStore.isCategoryVisible('restaurants'), isTrue);
  });

  test('checkout rejects an admin-closed delivery area', () async {
    DughryLocationStore.selectedGovernorateId = 'alexandria';
    DughryLocationStore.selectedCenter = 'سموحة';
    DughryLocationStore.availabilityOverrides['alexandria'] = false;
    final product = DughryCatalogProduct(
      id: 'TEST-CAIRO-1',
      nameAr: 'منتج اختبار القاهرة',
      categoryId: 'restaurants',
      categoryTitleAr: 'مطاعم',
      governorateAr: 'القاهرة',
      price: 100,
      unitLabel: 'لكل قطعة',
      icon: DughryAppStateStore.categories.first.icon,
      badge: 'اختبار',
      providerId: 'TEST-MERCHANT-1',
    );
    await DughryAppStateStore.addToCart(product);
    expect(await DughryAppStateStore.checkoutCart('الإسكندرية - سموحة'), isNull);
    expect(DughryAppStateStore.cartItems, hasLength(1));
    expect(DughryAppStateStore.orders, isEmpty);
  });

  test('checkout rejects a cart item from another governorate', () async {
    final gizaProduct = DughryCatalogProduct(
      id: 'TEST-GIZA-1',
      nameAr: 'منتج اختبار الجيزة',
      categoryId: 'restaurants',
      categoryTitleAr: 'مطاعم',
      governorateAr: 'الجيزة',
      price: 120,
      unitLabel: 'لكل قطعة',
      icon: DughryAppStateStore.categories.first.icon,
      badge: 'اختبار',
      providerId: 'TEST-MERCHANT-2',
    );
    await DughryAppStateStore.addToCart(gizaProduct);
    expect(await DughryAppStateStore.checkoutCart('القاهرة - مدينة نصر'), isNull);
    expect(DughryAppStateStore.cartItems, hasLength(1));
    expect(DughryAppStateStore.orders, isEmpty);
  });
}
