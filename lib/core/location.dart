part of dughry;

enum UserRoleType {
  customer('عميل', Icons.person_rounded),
  // Kept for older accounts; new registrations use one of the ten types below.
  merchant('تاجر سابق', Icons.storefront_rounded),
  restaurantOwner('صاحب مطعم', Icons.restaurant_rounded),
  clothingShopOwner('صاحب محل ملابس', Icons.checkroom_rounded),
  electricalApplianceShopOwner('صاحب محل أجهزة كهربائية', Icons.electrical_services_rounded),
  sparePartsShopOwner('صاحب محل قطع غيار', Icons.car_repair_rounded),
  homeToolsShopOwner('صاحب محل أدوات منزلية', Icons.home_repair_service_rounded),
  supermarketOwner('صاحب سوبر ماركت', Icons.local_grocery_store_rounded),
  transportProvider('مقدم خدمات نقل', Icons.local_shipping_rounded),
  hotelOwner('صاحب فندق', Icons.hotel_rounded),
  doctor('طبيب', Icons.medical_services_rounded),
  technician('فني / عامل', Icons.handyman_rounded),
  admin('إدارة', Icons.admin_panel_settings_rounded);

  final String labelAr;
  final IconData icon;
  const UserRoleType(this.labelAr, this.icon);

  static const List<UserRoleType> registrationOptions = [
    UserRoleType.restaurantOwner,
    UserRoleType.clothingShopOwner,
    UserRoleType.electricalApplianceShopOwner,
    UserRoleType.sparePartsShopOwner,
    UserRoleType.homeToolsShopOwner,
    UserRoleType.supermarketOwner,
    UserRoleType.transportProvider,
    UserRoleType.hotelOwner,
    UserRoleType.doctor,
    UserRoleType.technician,
  ];

  bool get isProvider => this != customer && this != admin;

  String get categoryKey => switch (this) {
    UserRoleType.restaurantOwner => 'restaurants',
    UserRoleType.clothingShopOwner => 'clothing',
    UserRoleType.electricalApplianceShopOwner => 'electrical_appliances',
    UserRoleType.sparePartsShopOwner => 'spare_parts',
    UserRoleType.homeToolsShopOwner => 'home_tools',
    UserRoleType.supermarketOwner => 'supermarkets',
    UserRoleType.transportProvider => 'transport',
    UserRoleType.hotelOwner => 'hotels',
    UserRoleType.doctor => 'doctor_booking',
    UserRoleType.technician => 'technicians',
    UserRoleType.merchant => 'merchant_other',
    UserRoleType.customer || UserRoleType.admin => '',
  };

  String get registrationDetailLabel => switch (this) {
    UserRoleType.doctor => 'التخصص الطبي',
    UserRoleType.technician => 'الحرفة / مجال الخدمة',
    _ => 'وصف النشاط أو المنتجات والخدمات',
  };

  String get catalogItemLabel => switch (this) {
    UserRoleType.restaurantOwner => 'وجبة',
    UserRoleType.hotelOwner => 'غرفة أو خدمة',
    UserRoleType.doctor => 'خدمة أو كشف',
    UserRoleType.technician => 'خدمة أو صنعة',
    UserRoleType.transportProvider => 'خدمة نقل',
    _ => 'منتج',
  };

  String get defaultUnitLabel => switch (this) {
    UserRoleType.restaurantOwner => 'لكل وجبة',
    UserRoleType.hotelOwner => 'لليلة',
    UserRoleType.doctor => 'لكل كشف',
    UserRoleType.technician => 'لكل زيارة',
    UserRoleType.transportProvider => 'لكل مشوار',
    _ => 'لكل قطعة',
  };

  // Older provider rows may contain singular category keys (for example,
  // "restaurant") while the current app category ID is plural ("restaurants").
  // Normalize them at the data boundary so providers and their products use
  // the same category ID throughout the customer catalog.
  static String normalizeCategoryKey(String key) {
    final value = key.trim().toLowerCase();
    return switch (value) {
      'restaurant' => 'restaurants',
      'supermarket' => 'supermarkets',
      'hotel' => 'hotels',
      'transportation' => 'transport',
      'doctor' => 'doctor_booking',
      'technician' => 'technicians',
      'electrical_appliance' => 'electrical_appliances',
      'spare_part' => 'spare_parts',
      'home_tool' => 'home_tools',
      'merchant' => 'merchant_other',
      _ => value,
    };
  }

  static UserRoleType? fromCategoryKey(String key) {
    final normalizedKey = normalizeCategoryKey(key);
    for (final role in registrationOptions) {
      if (role.categoryKey == normalizedKey) return role;
    }
    return null;
  }

  /// Resolve provider identity from server-owned application/directory data.
  /// Legacy rows store role="merchant" for every provider; their category_key
  /// is the authoritative discriminator in that case.
  static UserRoleType? fromProviderRecord({
    String? providerType,
    String? storedRole,
    String? categoryKey,
  }) {
    final normalizedProviderType = providerType?.trim();
    final normalizedStoredRole = storedRole?.trim();
    if (normalizedProviderType != null &&
        normalizedProviderType.isNotEmpty &&
        normalizedProviderType != 'merchant') {
      for (final role in registrationOptions) {
        if (role.name == normalizedProviderType) return role;
      }
    }
    if (normalizedStoredRole != null &&
        normalizedStoredRole.isNotEmpty &&
        normalizedStoredRole != 'merchant') {
      for (final role in registrationOptions) {
        if (role.name == normalizedStoredRole) return role;
      }
    }
    final fromCategory = fromCategoryKey(categoryKey ?? '');
    if (fromCategory != null) return fromCategory;
    if (normalizedProviderType == 'merchant' ||
        normalizedStoredRole == 'merchant') {
      return UserRoleType.merchant;
    }
    return null;
  }
}

class GovernorateItem {
  final String id;
  final String nameAr;
  final bool isAvailable;
  final List<String> availableCenters;
  final String comingSoonNote;
  final double lat;
  final double lng;

  const GovernorateItem({
    required this.id,
    required this.nameAr,
    required this.isAvailable,
    this.availableCenters = const [],
    this.comingSoonNote = 'قريباً',
    required this.lat,
    required this.lng,
  });
}

class DughryLocationStore {
  static const List<GovernorateItem> governorates = [
    GovernorateItem(
      id: 'cairo',
      nameAr: 'القاهرة',
      isAvailable: true,
      availableCenters: ['مدينة نصر', 'المعادي', 'مصر الجديدة', 'وسط البلد', 'التجمع الخامس'],
      lat: 30.0444,
      lng: 31.2357,
    ),
    GovernorateItem(
      id: 'giza',
      nameAr: 'الجيزة',
      isAvailable: true,
      availableCenters: ['الدقي', 'المهندسين', 'الهرم وفيصل', 'الشيخ زايد', '6 أكتوبر'],
      lat: 30.0131,
      lng: 31.2089,
    ),
    GovernorateItem(
      id: 'alexandria',
      nameAr: 'الإسكندرية',
      isAvailable: false,
      lat: 31.2001,
      lng: 29.9187,
    ),
    GovernorateItem(
      id: 'qalyubia',
      nameAr: 'القليوبية',
      isAvailable: false,
      lat: 30.3292,
      lng: 31.2168,
    ),
    GovernorateItem(
      id: 'sharqia',
      nameAr: 'الشرقية',
      isAvailable: false,
      lat: 30.7327,
      lng: 31.7195,
    ),
    GovernorateItem(
      id: 'dakahlia',
      nameAr: 'الدقهلية',
      isAvailable: false,
      lat: 31.0409,
      lng: 31.3785,
    ),
    GovernorateItem(
      id: 'gharbia',
      nameAr: 'الغربية',
      isAvailable: false,
      lat: 30.8754,
      lng: 31.0335,
    ),
    GovernorateItem(
      id: 'monufia',
      nameAr: 'المنوفية',
      isAvailable: false,
      lat: 30.5972,
      lng: 30.9876,
    ),
    GovernorateItem(
      id: 'beheira',
      nameAr: 'البحيرة',
      isAvailable: false,
      lat: 30.8481,
      lng: 30.3436,
    ),
    GovernorateItem(
      id: 'kafr_el_sheikh',
      nameAr: 'كفر الشيخ',
      isAvailable: false,
      lat: 31.1107,
      lng: 30.94,
    ),
    GovernorateItem(
      id: 'damietta',
      nameAr: 'دمياط',
      isAvailable: false,
      lat: 31.4175,
      lng: 31.8144,
    ),
    GovernorateItem(
      id: 'port_said',
      nameAr: 'بورسعيد',
      isAvailable: false,
      lat: 31.2653,
      lng: 32.3019,
    ),
    GovernorateItem(
      id: 'ismailia',
      nameAr: 'الإسماعيلية',
      isAvailable: false,
      lat: 30.5965,
      lng: 32.2715,
    ),
    GovernorateItem(
      id: 'suez',
      nameAr: 'السويس',
      isAvailable: false,
      lat: 29.9668,
      lng: 32.5498,
    ),
    GovernorateItem(
      id: 'north_sinai',
      nameAr: 'شمال سيناء',
      isAvailable: false,
      lat: 30.5833,
      lng: 33.0833,
    ),
    GovernorateItem(
      id: 'south_sinai',
      nameAr: 'جنوب سيناء',
      isAvailable: false,
      lat: 28.2417,
      lng: 33.6222,
    ),
    GovernorateItem(
      id: 'new_valley',
      nameAr: 'الوادي الجديد',
      isAvailable: false,
      lat: 25.4479,
      lng: 30.5464,
    ),
    GovernorateItem(
      id: 'matrouh',
      nameAr: 'مطروح',
      isAvailable: false,
      lat: 31.3543,
      lng: 27.2373,
    ),
    GovernorateItem(
      id: 'fayoum',
      nameAr: 'الفيوم',
      isAvailable: false,
      lat: 29.3084,
      lng: 30.8428,
    ),
    GovernorateItem(
      id: 'beni_suef',
      nameAr: 'بني سويف',
      isAvailable: false,
      lat: 29.0661,
      lng: 31.0994,
    ),
    GovernorateItem(
      id: 'minya',
      nameAr: 'المنيا',
      isAvailable: false,
      availableCenters: ['العدوة'],
      comingSoonNote: 'مركز العدوة متاح حالياً - باقي مراكز المنيا قريباً',
      lat: 28.1099,
      lng: 30.7503,
    ),
    GovernorateItem(
      id: 'assiut',
      nameAr: 'أسيوط',
      isAvailable: false,
      lat: 27.1809,
      lng: 31.1837,
    ),
    GovernorateItem(
      id: 'sohag',
      nameAr: 'سوهاج',
      isAvailable: false,
      lat: 26.5569,
      lng: 31.6948,
    ),
    GovernorateItem(
      id: 'qena',
      nameAr: 'قنا',
      isAvailable: false,
      lat: 26.1551,
      lng: 32.716,
    ),
    GovernorateItem(
      id: 'luxor',
      nameAr: 'الأقصر',
      isAvailable: false,
      lat: 25.6872,
      lng: 32.6396,
    ),
    GovernorateItem(
      id: 'aswan',
      nameAr: 'أسوان',
      isAvailable: false,
      lat: 24.0889,
      lng: 32.8998,
    ),
    GovernorateItem(
      id: 'red_sea',
      nameAr: 'البحر الأحمر',
      isAvailable: false,
      lat: 27.2579,
      lng: 33.8116,
    ),
  ];


  static const Map<String, List<String>> majorCities = {
    'cairo': ['مدينة نصر','مصر الجديدة','المعادي','حلوان','شبرا','عين شمس','المطرية','التجمع الخامس','الشروق','بدر','وسط البلد','الزمالك','المقطم','المرج','السلام'],
    'giza': ['الدقي','العجوزة','المهندسين','الهرم','فيصل','بولاق الدكرور','إمبابة','الوراق','6 أكتوبر','الشيخ زايد','الحوامدية','البدرشين','الصف','أطفيح','أوسيم','كرداسة','أبو النمرس'],
    'alexandria': ['المنتزه','شرق','وسط','غرب','الجمرك','العجمي','العامرية','برج العرب','سيدي جابر','سموحة','محرم بك','العصافرة','ميامي'],
    'qalyubia': ['بنها','شبرا الخيمة','قليوب','القناطر الخيرية','الخانكة','كفر شكر','طوخ','قها','شبين القناطر','الخصوص','العبور'],
    'sharqia': ['الزقازيق','بلبيس','منيا القمح','فاقوس','أبو كبير','الحسينية','ديرب نجم','ههيا','أبو حماد','الإبراهيمية','كفر صقر','أولاد صقر','مشتول السوق','الصالحية الجديدة'],
    'dakahlia': ['المنصورة','طلخا','ميت غمر','دكرنس','أجا','السنبلاوين','منية النصر','بلقاس','شربين','نبروه','الجمالية','تمي الأمديد','بني عبيد','ميت سلسيل','المطرية'],
    'gharbia': ['طنطا','المحلة الكبرى','كفر الزيات','زفتى','سمنود','قطور','بسيون','السنطة'],
    'monufia': ['شبين الكوم','منوف','السادات','أشمون','قويسنا','تلا','بركة السبع','الباجور','الشهداء','سرس الليان'],
    'beheira': ['دمنهور','كفر الدوار','رشيد','إدكو','أبو حمص','أبو المطامير','الدلنجات','المحمودية','حوش عيسى','شبراخيت','إيتاي البارود','كوم حمادة','بدر','وادي النطرون'],
    'kafr_el_sheikh': ['كفر الشيخ','دسوق','فوه','مطوبس','بلطيم','الحامول','بيلا','سيدي سالم','قلين','الرياض','سيدي غازي','برج البرلس'],
    'damietta': ['دمياط','دمياط الجديدة','فارسكور','الزرقا','كفر سعد','كفر البطيخ','رأس البر','عزبة البرج'],
    'port_said': ['بورفؤاد','حي الشرق','حي العرب','حي المناخ','حي الضواحي','حي الزهور','حي الجنوب','حي الغرب'],
    'ismailia': ['الإسماعيلية','فايد','القنطرة شرق','القنطرة غرب','التل الكبير','أبو صوير','القصاصين الجديدة'],
    'suez': ['حي السويس','الأربعين','عتاقة','فيصل','الجناين'],
    'north_sinai': ['العريش','بئر العبد','الشيخ زويد','رفح','الحسنة','نخل'],
    'south_sinai': ['الطور','شرم الشيخ','دهب','نويبع','طابا','سانت كاترين','أبو رديس','أبو زنيمة','رأس سدر'],
    'new_valley': ['الخارجة','الداخلة','الفرافرة','باريس','بلاط'],
    'matrouh': ['مرسى مطروح','الحمام','العلمين','الضبعة','سيدي براني','النجيلة','السلوم','سيوة'],
    'fayoum': ['الفيوم','سنورس','إطسا','طامية','أبشواي','يوسف الصديق'],
    'beni_suef': ['بني سويف','الواسطى','ناصر','إهناسيا','ببا','سمسطا','الفشن'],
    'minya': ['مغاغة','بني مزار','مطاي','سمالوط','المنيا','أبو قرقاص','ملوي','دير مواس','العدوة'],
    'assiut': ['أسيوط','ديروط','القوصية','منفلوط','أبنوب','الفتح','ساحل سليم','البداري','صدفا','الغنايم','أبو تيج'],
    'sohag': ['سوهاج','أخميم','ساقلته','المراغة','طهطا','طما','جرجا','البلينا','المنشأة','دار السلام'],
    'qena': ['قنا','نجع حمادي','دشنا','أبو تشت','فرشوط','قفط','قوص','نقادة','الوقف'],
    'luxor': ['الأقصر','القرنة','الزينية','البياضية','الطود','أرمنت','إسنا'],
    'aswan': ['أسوان','دراو','كوم أمبو','نصر النوبة','إدفو','أبو سمبل'],
    'red_sea': ['الغردقة','رأس غارب','سفاجا','القصير','مرسى علم','الشلاتين','حلايب']
  };

  // Administrative districts from Open Admin Data (CC BY 4.0), combined with
  // the existing major-city list so customers can choose both district and city.
  static const Map<String, List<String>> officialDistricts = {
    'cairo': ['قسم 15 مايو', 'قسم عابدين', 'قسم عينشمس', 'قسم الأزبكية', 'قسم الدرب الأحمر', 'قسم الخليفة', 'قسم المطرية', 'قسم الساحل', 'قسم السلام', 'قسم الشرابية', 'قسم التبين', 'قسم الوايلي', 'قسم الظاهر', 'قسم الزيتون', 'قسم باب الشعرية', 'قسم بدر', 'قسم البساتين', 'قسم بولاق', 'قسم الجمالية', 'قسم حدائقالقبة', 'قسم حلوان', 'قسم المعادي', 'قسم ثانمدينةنصر', 'قسم المرج', 'منشأةناصر', 'قسم مصرالجديدة', 'مصرالقديمة', 'قسم الموسكي', 'قسم أول مدينة نصر', 'قسم أول القاهرة الجديدة', 'قسم ثان القاهرة الجديدة', 'قسم ثالث القاهرة الجديدة', 'قسم النزهة', 'قسم قصر النيل', 'قسم روضالفرج', 'قسم السيدة زينب', 'قسم الشروق', 'قسم شبرا', 'قسم طره', 'قسم الزمالك', 'قسم الزاويةالحمراء', 'خارج الزمام', 'مدينة نصر', 'مصر الجديدة', 'عين شمس', 'التجمع الخامس', 'وسط البلد', 'المقطم'],
    'giza': ['قسم أول 6 أكتوبر', 'قسم ثان 6 أكتوبر', 'قسم العجوزة', 'قسم الأهرام', 'مركز أطفيح', 'مركز أوسيم', 'مركز العياط', 'مركز البدرشين', 'قسم الواحاتالبحرية', 'قسم بولاق الدكرور', 'قسم الدقي', 'قسم الجيزة', 'قسم الحوامدية', 'قسم امبابه', 'مركز إمبابة', 'مركز كرداسة', 'مركز الصف', 'قسم الشيخ زايد', 'قسم العمرانية', 'قسم الوراق', 'خارج الزمام', 'المهندسين', 'الهرم', 'فيصل', '6 أكتوبر', 'أبو النمرس'],
    'alexandria': ['قسم اللبان', 'قسم العامرية', 'قسم العطارين', 'قسم الدخيلة', 'قسم الجمرك', 'قسم المنشية', 'قسم أول الرمل', 'قسم باب شرقى', 'قسم برج العرب', 'مدينه برج العرب الجديده', 'قسم كرموز', 'قسم ثان الرمل', 'قسم مينا البصل', 'قسم محرم بك', 'قسم المنتزة', 'الساحل الشمالى', 'اداره شرطه ميناء الأسكندريه', 'قسم سيدى جابر', 'خارج الزمام', 'المنتزه', 'شرق', 'وسط', 'غرب', 'العجمي', 'سيدي جابر', 'سموحة', 'العصافرة', 'ميامي'],
    'qalyubia': ['قسم العبور', 'مركز الخانكة', 'قسم بنها', 'مركز كفر شكر', 'قسم الخصوص', 'قسم قها', 'قسم قليوب', 'مركز القناطر الخيرية', 'مركز شبين القناطر', 'قسم أول شبرا الخيمة', 'قسم ثان شبرا الخيمة', 'مركز طوخ', 'خارج الزمام', 'شبرا الخيمة'],
    'sharqia': ['قسم اول مدينة العاشر من رمضان', 'قسم ثان مدينه العاشر من رمضان', 'مركز أبو حماد', 'مركز أبوكبير', 'مركز الحسينية', 'قسم القنايات', 'قسم الصالحية الجديدة', 'مركز أولاد صقر', 'مركز بلبيس', 'مركز ديرب نجم', 'مركز الأبراهيمية', 'قسم فاقوس', 'مركز ههيا', 'مركز كفر صقر', 'مركز مشتول السوق', 'مركز منيا القمح', 'قسم القرين', 'مركز الزقازيق', 'قسم اول الزقازيق', 'قسم ثان الزقازيق', 'خارج الزمام', 'أبو كبير', 'الإبراهيمية'],
    'dakahlia': ['مركز أجا', 'مركز بنى عبيد', 'مركز بلقاس', 'مركز دكرنس', 'قسم ثان المنصورة', 'مركز المنصورة', 'قسم اول المنصورة', 'مركز الجمالية', 'قسم جمصة', 'مركز محلة دمنة', 'مركز المنزلة', 'مركز المطرية', 'مركز منية النصر', 'قسم ميت غمر', 'مركز ميت سلسيل', 'مركز نبروة', 'مركز شربين', 'مركز السنبلاوين', 'مركز طلخا', 'مركز تمى الأمديد', 'نبروه', 'تمي الأمديد', 'بني عبيد'],
    'gharbia': ['مركز بسيون', 'مركز المحله الكبرى', 'قسم أول المحلة الكبرى', 'قسم ثان المحلة الكبرى', 'مركز كفر الزيات', 'مركز قطور', 'مركز سمنود', 'مركز السنطة', 'مركز طنطا', 'قسم أول طنطا', 'قسم ثان طنطا', 'مركز زفتى', 'المحلة الكبرى'],
    'monufia': ['مركز الباجور', 'مركز الشهداء', 'مركز أشمون', 'مركز بركة السبع', 'مركز منوف', 'قسم مدينة منوف', 'مركز قويسنا', 'مركز السادات', 'قسم شبين الكوم', 'قسم مدينة سرس الليانة', 'مركز تلا', 'سرس الليان'],
    'beheira': ['مركز ابوالمطامير', 'مركز ابوحمص', 'مركز الدلنجات', 'مركز المحمودية', 'مركز الرحمانية', 'مركز بدر', 'قسم دمنهور', 'مركز حوش عيسى', 'مركز إدكو', 'مركز إيتاى البارود', 'قسم كفرالدوار', 'مركز كفر الدوار', 'مركز كوم حمادة', 'قسم غرب النوبارية', 'مركز رشيد', 'مركز شبراخيت', 'مركز وادى النطرون', 'خارج الزمام', 'أبو حمص', 'أبو المطامير', 'إيتاي البارود', 'وادي النطرون'],
    'kafr_el_sheikh': ['مركز الحامول', 'مركز بيلا', 'مركز البرلس', 'قسم دسوق', 'مركز فوه', 'قسم كفر الشيخ', 'مركز مطوبس', 'مركز قلين', 'مركز الرياض', 'مركز سيدى سالم', 'بلطيم', 'سيدي سالم', 'سيدي غازي', 'برج البرلس'],
    'damietta': ['مركز دمياط', 'قسم أول دمياط', 'قسم ثان دمياط', 'قسم مدينه دمياط الجديده', 'مركز فارسكور', 'مركز كفر سعد', 'إداره شرطه ميناء دمياط الجديد', 'قسم رأس البر', 'مركز الزرقا', 'دمياط الجديدة', 'كفر البطيخ', 'عزبة البرج'],
    'port_said': ['قسم العرب', 'قسم الضواحى', 'قسم الجنوب', 'قسم ثان الجنوب', 'قسم المناصرة', 'قسم المناخ', 'قسم الشرق', 'قسم الزهور', 'قسم مبارك - شرق التفريعة', 'إدارة شرطة ميناء بورسعيد', 'قسم بور فؤاد', 'قسم ثان بور فؤاد', 'بورفؤاد', 'حي الشرق', 'حي العرب', 'حي المناخ', 'حي الضواحي', 'حي الزهور', 'حي الجنوب', 'حي الغرب'],
    'ismailia': ['مركز فايد', 'مركز الاسماعيلية', 'قسم أول الاسماعيلية', 'قسم ثان الاسماعيلية', 'قسم ثالث الاسماعيلية', 'مركز القنطرة', 'قسم القنطرة شرق', 'مركز التل الكبير', 'الإسماعيلية', 'القنطرة غرب', 'أبو صوير', 'القصاصين الجديدة'],
    'suez': ['قسم الأربعين', 'قسم الجناين', 'قسم عتاقة', 'قسم فيصل', 'إدارة شرطة ميناء السويس', 'قسم السويس', 'حي السويس'],
    'north_sinai': ['قسم الحسنة', 'قسم بئر العبد', 'قسم أول العريش', 'قسم ثان العريش', 'قسم ثالث العريش', 'قسم رابع العريش', 'قسم نخل', 'قسم القسيمة', 'قسم رفح', 'قسم رمانة', 'قسم الشيخ زويد', 'العريش'],
    'south_sinai': ['قسم أبو رديس', 'قسم الطور', 'قسم دهب', 'قسم نويبع', 'قسم رأس سدر', 'قسم سانت كاترين', 'قسم شرم الشيخ', 'قسم طابا', 'أبو زنيمة'],
    'new_valley': ['مركز الوحات الداخلة', 'مركز الواحات الخارجة', 'مركز الفرافرة', 'مركز باريس', 'الخارجة', 'الداخلة', 'بلاط'],
    'matrouh': ['قسم الحمام', 'قسم مارينا العلمين السياحية', 'مركز الضبعة', 'قسم مرسى مطروح', 'قسم الساحل الشمالى-جزء', 'قسم السلوم', 'قسم سيدى برانى', 'مركز سيوة', 'العلمين', 'سيدي براني', 'النجيلة'],
    'fayoum': ['مركز أبشواى', 'مركز أطسا', 'قسم الفيوم', 'مدينة الفيوم الجديدة', 'مركز سنورس', 'مركز طامية', 'مركز يوسف الصديق', 'خارج الزمام', 'إطسا', 'أبشواي'],
    'beni_suef': ['مركز أهناسيا', 'مركز الفشن', 'مركز الواسطى', 'قسم بنى سويف', 'قسم مدينة بنى سويف الجديدة', 'مركز ببا', 'مركز ناصر', 'مركز سمسطا', 'خارج الزمام', 'بني سويف', 'إهناسيا'],
    'minya': ['قسم المنيا', 'قسم ملوى', 'مركز ابو قرقاص', 'مركز العدوة', 'مركز بنى مزار', 'مركز دير مواس', 'مركز مغاغة', 'مركز مطاى', 'مركز سمالوط', 'مدينة المنيا الجديدة', 'خارج الزمام', 'بني مزار', 'مطاي', 'أبو قرقاص', 'ملوي'],
    'assiut': ['مركز أبنوب', 'مركز أبوتيج', 'مركز البدارى', 'مركز الغنايم', 'مركز القوصية', 'مركز الفتح', 'مركز أسيوط', 'مدينة اسيوط الجديدة', 'مركز ديروط', 'قسم أول أسيوط', 'قسم ثان أسيوط', 'مركز منفلوط', 'مركز ساحل سليم', 'مركز صدفا', 'صحراء أسيوط', 'البداري', 'أبو تيج'],
    'sohag': ['مركز أخميم', 'مدينة أخميم الجديدة', 'مركز البلينا', 'مركز المراغة', 'مركز المنشأة', 'مركز العسيرات', 'مركز دار السلام', 'قسم جرجا', 'مركز جهينة الغربية', 'قسم الكوثر', 'قسم طهطا', 'مركز ساقلته', 'قسم اول سوهاج', 'مركز سوهاج', 'قسم ثان سوهاج', 'مدينة سوهاج الجديدة', 'مركز طما', 'صحراء سوهاج'],
    'qena': ['مركز أبو طشت', 'مركز الوقف', 'مركز أرمنت', 'مركز دشنا', 'مركز فرشوط', 'مركز إسنا', 'مركز نجع حمادى', 'مركز نقادة', 'مركز قفط', 'قسم قنا', 'مدينة قنا الجديدة', 'مركز قوص', 'صحراء قنا', 'نجع حمادي', 'أبو تشت'],
    'luxor': ['قسم الأقصر', 'مركز شرطة طيبة', 'خارج الزمام', 'القرنة', 'الزينية', 'البياضية', 'الطود', 'أرمنت', 'إسنا'],
    'aswan': ['مركز أبوسنبل', 'مركز أدفو', 'قسم أسوان', 'مدينة أسوان الجديدة', 'مركز دراو', 'مركز كوم امبو', 'مركز نصر', 'مدينة توشكى الجديدة', 'خارج الزمام', 'كوم أمبو', 'نصر النوبة', 'إدفو', 'أبو سمبل'],
    'red_sea': ['قسم حلايب', 'قسم أول الغردقة', 'قسم ثان الغردقة', 'قسم مرسى علم', 'قسم القصير', 'قسم رأس غارب', 'قسم سفاجا', 'قسم شلاتين', 'الغردقة', 'الشلاتين'],
  };

  // Canonicalize administrative aliases so customers and providers use the
  // same area identity even when one flow previously stored a police-district label.
  static String _normalizedAreaText(String value) {
    return value
        .replaceAll(RegExp(r'[ًٌٍَُِّْـ]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String canonicalAreaLabel(String value) {
    final cleaned = _normalizedAreaText(value);
    var candidate = cleaned.replaceFirst(RegExp(r'^قسم\s*'), '');
    candidate = candidate.replaceFirst(
      RegExp(r'^(?:اول|ثان|ثاني|ثالث)\s*'),
      '',
    );
    final compactCandidate = candidate.replaceAll(' ', '');

    // If a police-district or center label points to a city already present
    // in the shared city list, publish and match it under that city name.
    for (final cities in majorCities.values) {
      for (final city in cities) {
        if (_normalizedAreaText(city).replaceAll(' ', '') ==
            compactCandidate) {
          return city;
        }
      }
    }
    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String normalizeAreaLabel(String value) {
    return canonicalAreaLabel(value)
        .replaceAll(RegExp(r'[ًٌٍَُِّْـ]'), '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // Customer/provider selectors stop at main cities and service centers.
  // Villages stay in the free-text delivery/service address and never clutter
  // the main location dropdown.
  static List<String> areasForGovernorate(String governorateId) {
    final cities = majorCities[governorateId] ?? const <String>[];
    final unique = <String, String>{};
    for (final area in cities) {
      final canonical = canonicalAreaLabel(area);
      unique.putIfAbsent(normalizeAreaLabel(canonical), () => canonical);
    }
    return unique.values.toList();
  }

  // Provider rows historically store the selected city and optional street
  // details in one text column. Match on the city prefix, not the full address.
  static String canonicalServiceCityLabel(String value) {
    final city = value.split(RegExp(r'\s+-\s+')).first.trim();
    return canonicalAreaLabel(city);
  }

  static String selectedGovernorateId = 'cairo';
  static String selectedCenter = 'مدينة نصر';
  // اختيار المنطقة لا يعني أن GPS تم تشغيله أو التحقق منه.
  static bool isGpsSynced = false;
  static double? currentLatitude;
  static double? currentLongitude;
  static String currentAddress = '';
  static final Map<String, bool> availabilityOverrides = {};
  static final Map<String, bool> centerAvailabilityOverrides = {};

  static bool isCenterAvailable(String governorateId, String center) {
    final key = '$governorateId::${canonicalAreaLabel(center)}';
    final saved = centerAvailabilityOverrides[key];
    if (saved != null) return saved;
    if (governorateId == 'cairo' || governorateId == 'giza') return true;
    return governorateId == 'minya' && (center == 'مركز العدوة' || center == 'العدوة');
  }

  static Future<void> setCenterAvailability(
    String governorateId,
    String center,
    bool enabled,
  ) async {
    final canonicalCenter = canonicalAreaLabel(center);
    final authClient = dughryActiveAuthSupabase;
    final userId = authClient.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('سجل الدخول بحساب المدير المتصل بالخادم أولاً.');
    }
    await authClient.from('dughry_center_availability').upsert({
      'governorate_id': governorateId,
      'center_name': canonicalCenter,
      'is_available': enabled,
      'updated_by': userId,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'governorate_id,center_name');
    final key = '$governorateId::$canonicalCenter';
    centerAvailabilityOverrides[key] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('center_enabled_$key', enabled);
  }

  static bool isGovernorateAvailable(GovernorateItem gov) =>
      availabilityOverrides[gov.id] ?? (gov.isAvailable || gov.id == 'minya');

  static String governorateAvailabilityLabel(GovernorateItem gov) {
    if (gov.id == 'minya' && isGovernorateAvailable(gov)) {
      final centers = areasForGovernorate(gov.id);
      final availableCount = centers
          .where((center) => isCenterAvailable(gov.id, center))
          .length;
      if (availableCount < centers.length) {
        return availableCount == 1
            ? 'متاحة جزئياً — العدوة فقط'
            : 'متاحة جزئياً — $availableCount من ${centers.length} مركز';
      }
    }
    return isGovernorateAvailable(gov) ? 'متاحة للعملاء' : 'مغلقة / قريباً';
  }

  static Future<void> setGovernorateAvailability(String id, bool enabled) async {
    final authClient = dughryActiveAuthSupabase;
    final userId = authClient.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('سجل الدخول بحساب المدير المتصل بالخادم أولاً.');
    }
    await authClient.from('dughry_governorate_availability').upsert({
      'governorate_id': id,
      'is_available': enabled,
      'updated_by': userId,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'governorate_id');
    availabilityOverrides[id] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('governorate_enabled_$id', enabled);
  }

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    selectedGovernorateId = prefs.getString('location_governorate') ?? selectedGovernorateId;
    selectedCenter = canonicalAreaLabel(prefs.getString('location_center') ?? selectedCenter);
    currentLatitude = prefs.getDouble('location_latitude');
    currentLongitude = prefs.getDouble('location_longitude');
    currentAddress = prefs.getString('location_address') ?? '';
    isGpsSynced = currentLatitude != null && currentLongitude != null;
    for (final gov in governorates) {
      final saved = prefs.getBool('governorate_enabled_${gov.id}');
      if (saved != null) availabilityOverrides[gov.id] = saved;
      final centers = areasForGovernorate(gov.id);
      for (final center in centers) {
        final centerSaved = prefs.getBool('center_enabled_${gov.id}::$center');
        if (centerSaved != null) {
          centerAvailabilityOverrides['${gov.id}::$center'] = centerSaved;
        }
      }
    }
    // Server settings take precedence over legacy device-only overrides.
    // If the migration is not deployed yet, keep the existing local fallback.
    try {
      await _restoreRemoteAvailability();
    } catch (_) {
      // Keep the app usable with its current defaults while offline or before
      // the shared-availability migration has been deployed.
    }
  }

  static Future<void> _restoreRemoteAvailability() async {
    final governorateRows = await dughrySupabase
        .from('dughry_governorate_availability')
        .select('governorate_id,is_available');
    final centerRows = await dughrySupabase
        .from('dughry_center_availability')
        .select('governorate_id,center_name,is_available');

    final remoteGovernorates = <String, bool>{};
    for (final raw in governorateRows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['governorate_id']?.toString() ?? '';
      if (id.isNotEmpty && row['is_available'] is bool) {
        remoteGovernorates[id] = row['is_available'] as bool;
      }
    }

    final remoteCenters = <String, bool>{};
    for (final raw in centerRows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['governorate_id']?.toString() ?? '';
      final name = row['center_name']?.toString() ?? '';
      if (id.isNotEmpty && name.isNotEmpty && row['is_available'] is bool) {
        remoteCenters['$id::${canonicalAreaLabel(name)}'] =
            row['is_available'] as bool;
      }
    }

    availabilityOverrides
      ..clear()
      ..addAll(remoteGovernorates);
    centerAvailabilityOverrides
      ..clear()
      ..addAll(remoteCenters);
  }

  static Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('location_governorate', selectedGovernorateId);
    selectedCenter = canonicalAreaLabel(selectedCenter);
    await prefs.setString('location_center', selectedCenter);
    if (currentLatitude != null) await prefs.setDouble('location_latitude', currentLatitude!);
    if (currentLongitude != null) await prefs.setDouble('location_longitude', currentLongitude!);
    await prefs.setString('location_address', currentAddress);
  }

  static bool get isCurrentAreaAvailable => isGovernorateAvailable(currentGovernorate) && isCenterAvailable(selectedGovernorateId, selectedCenter);

  static GovernorateItem get currentGovernorate {
    return governorates.firstWhere(
      (g) => g.id == selectedGovernorateId,
      orElse: () => governorates.first,
    );
  }
}
