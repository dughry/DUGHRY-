part of dughry;

enum UserRoleType {
  customer('عميل', Icons.person_rounded),
  merchant('تاجر', Icons.storefront_rounded),
  technician('فني', Icons.handyman_rounded),
  doctor('دكتور', Icons.medical_services_rounded),
  admin('إدارة', Icons.admin_panel_settings_rounded);

  final String labelAr;
  final IconData icon;
  const UserRoleType(this.labelAr, this.icon);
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
      availableCenters: ['مركز العدوة'],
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

  static String selectedGovernorateId = 'cairo';
  static String selectedCenter = 'مدينة نصر';
  // اختيار المنطقة لا يعني أن GPS تم تشغيله أو التحقق منه.
  static bool isGpsSynced = false;
  static double? currentLatitude;
  static double? currentLongitude;
  static String currentAddress = '';
  static final Map<String, bool> availabilityOverrides = {};
  static final Map<String, bool> areaAvailabilityOverrides = {};

  static bool isGovernorateAvailable(GovernorateItem gov) =>
      availabilityOverrides[gov.id] ?? gov.isAvailable;

  static String _canonicalAreaName(String areaName) =>
      areaName.replaceFirst(RegExp(r'^مركز\\s+'), '').trim();

  static bool isAreaAvailable(String governorateId, String areaName) {
    final canonicalArea = _canonicalAreaName(areaName);
    final key = governorateId + '::' + canonicalArea;
    final override = areaAvailabilityOverrides[key];
    if (override != null) return override;
    if (governorateId == 'cairo' || governorateId == 'giza') return true;
    if (governorateId == 'minya' &&
        canonicalArea.contains('العدوة')) return true;
    return false;
  }

  static Future<void> setAreaAvailability(
      String governorateId, String areaName, bool enabled) async {
    final canonicalArea = _canonicalAreaName(areaName);
    final key = governorateId + '::' + canonicalArea;
    areaAvailabilityOverrides[key] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('area_enabled_' + governorateId + '::' + canonicalArea, enabled);
  }

  static Future<void> setGovernorateAvailability(String id, bool enabled) async {
    availabilityOverrides[id] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('governorate_enabled_$id', enabled);
  }

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    selectedGovernorateId = prefs.getString('location_governorate') ?? selectedGovernorateId;
    selectedCenter = prefs.getString('location_center') ?? selectedCenter;
    currentLatitude = prefs.getDouble('location_latitude');
    currentLongitude = prefs.getDouble('location_longitude');
    currentAddress = prefs.getString('location_address') ?? '';
    isGpsSynced = currentLatitude != null && currentLongitude != null;
    for (final gov in governorates) {
      final saved = prefs.getBool('governorate_enabled_${gov.id}');
      if (saved != null) availabilityOverrides[gov.id] = saved;
    }
    for (final key in prefs.getKeys().where((key) => key.startsWith('area_enabled_'))) {
      final value = prefs.getBool(key);
      if (value == null) continue;
      final encoded = key.substring('area_enabled_'.length);
      final splitAt = encoded.indexOf('::');
      if (splitAt <= 0) continue;
      final govId = encoded.substring(0, splitAt);
      final areaName = encoded.substring(splitAt + 2);
      areaAvailabilityOverrides[govId + '::' + areaName] = value;
    }
  }

  static Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('location_governorate', selectedGovernorateId);
    await prefs.setString('location_center', selectedCenter);
    if (currentLatitude != null) await prefs.setDouble('location_latitude', currentLatitude!);
    if (currentLongitude != null) await prefs.setDouble('location_longitude', currentLongitude!);
    await prefs.setString('location_address', currentAddress);
  }

  static bool get isCurrentAreaAvailable =>
      isGovernorateAvailable(currentGovernorate) && isAreaAvailable(selectedGovernorateId, selectedCenter) ||
      (currentGovernorate.id == 'minya' && isAreaAvailable(selectedGovernorateId, selectedCenter));

  static GovernorateItem get currentGovernorate {
    return governorates.firstWhere(
      (g) => g.id == selectedGovernorateId,
      orElse: () => governorates.first,
    );
  }
}
