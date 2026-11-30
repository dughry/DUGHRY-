part of dughry;

class DughryCategoryItem {
  final String id;
  final String titleAr;
  final IconData icon;
  final Color accentColor;
  final String groupType;

  const DughryCategoryItem({
    required this.id,
    required this.titleAr,
    required this.icon,
    required this.accentColor,
    required this.groupType,
  });
}

class DughryCatalogProduct {
  final String id;
  final String nameAr;
  final String categoryId;
  final String categoryTitleAr;
  final String governorateAr;
  final double price;
  final String unitLabel;
  final IconData icon;
  final String badge;

  const DughryCatalogProduct({
    required this.id,
    required this.nameAr,
    required this.categoryId,
    required this.categoryTitleAr,
    required this.governorateAr,
    required this.price,
    required this.unitLabel,
    required this.icon,
    required this.badge,
  });
}

class DughryCartEntry {
  final DughryCatalogProduct product;
  int quantity;

  DughryCartEntry({
    required this.product,
    this.quantity = 1,
  });

  double get lineTotal => product.price * quantity;
}

class DughryOrderRecord {
  final String orderId;
  final DateTime createdAt;
  final String governorateAr;
  final String summaryText;
  final double totalAmount;
  final String statusText;
  final double? latitude;
  final double? longitude;

  const DughryOrderRecord({
    required this.orderId,
    required this.createdAt,
    required this.governorateAr,
    required this.summaryText,
    required this.totalAmount,
    required this.statusText,
    this.latitude,
    this.longitude,
  });
}

class DughryAppStateStore {
  static final List<DughryCategoryItem> categories = [
    DughryCategoryItem(
      id: 'restaurants',
      titleAr: 'مطاعم',
      icon: Icons.restaurant_rounded,
      accentColor: Color(0xFFE8794A),
      groupType: 'مطاعم',
    ),
    DughryCategoryItem(
      id: 'clothing',
      titleAr: 'ملابس',
      icon: Icons.checkroom_rounded,
      accentColor: Color(0xFFBE123C),
      groupType: 'تسوق',
    ),
    DughryCategoryItem(
      id: 'technicians',
      titleAr: 'عمال فنيين',
      icon: Icons.handyman_rounded,
      accentColor: Color(0xFFB45309),
      groupType: 'خدمات',
    ),
    DughryCategoryItem(
      id: 'electrical_appliances',
      titleAr: 'أجهزة كهربائية',
      icon: Icons.electrical_services_rounded,
      accentColor: Color(0xFFD4AF37),
      groupType: 'تسوق',
    ),
    DughryCategoryItem(
      id: 'spare_parts',
      titleAr: 'قطع غيار',
      icon: Icons.settings_rounded,
      accentColor: Color(0xFF64748B),
      groupType: 'تسوق',
    ),
    DughryCategoryItem(
      id: 'doctor_booking',
      titleAr: 'حجز دكتور',
      icon: Icons.medical_services_rounded,
      accentColor: Color(0xFF0D9488),
      groupType: 'صحة',
    ),
    DughryCategoryItem(
      id: 'hotels',
      titleAr: 'فنادق',
      icon: Icons.hotel_rounded,
      accentColor: Color(0xFF7C3AED),
      groupType: 'حجوزات',
    ),
    DughryCategoryItem(
      id: 'home_tools',
      titleAr: 'أدوات منزلية',
      icon: Icons.kitchen_rounded,
      accentColor: Color(0xFF15803D),
      groupType: 'تسوق',
    ),
    DughryCategoryItem(
      id: 'transport',
      titleAr: 'مواصلات',
      icon: Icons.directions_car_rounded,
      accentColor: Color(0xFF0369A1),
      groupType: 'خدمات',
    ),
    DughryCategoryItem(
      id: 'open_market',
      titleAr: 'سوق دوجري المفتوح',
      icon: Icons.storefront_rounded,
      accentColor: Color(0xFFCA8A04),
      groupType: 'سوق مفتوح',
    ),
  ];

  static final Set<String> hiddenCategoryIds = {};

  static bool isCategoryVisible(String id) => !hiddenCategoryIds.contains(id);

  static Future<void> saveCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = categories.map((category) => {
      'id': category.id,
      'titleAr': category.titleAr,
      'groupType': category.groupType,
      'accentColor': category.accentColor.value,
    }).toList();
    await prefs.setString('custom_categories_v1', jsonEncode(payload));
  }

  static Future<void> restoreCategories() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('custom_categories_v1');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final restored = decoded.map((item) {
        final value = Map<String, dynamic>.from(item as Map);
        return DughryCategoryItem(
          id: value['id'] as String,
          titleAr: value['titleAr'] as String,
          icon: Icons.category_rounded,
          accentColor: Color(value['accentColor'] as int),
          groupType: value['groupType'] as String? ?? 'عام',
        );
      }).toList();
      if (restored.isNotEmpty) {
        categories
          ..clear()
          ..addAll(restored);
      }
    } catch (_) {
      // Keep the built-in catalogue if a saved customization is malformed.
    }
  }

  static Future<void> addCategory(String title, String groupType) async {
    final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
    categories.add(DughryCategoryItem(
      id: id,
      titleAr: title,
      icon: Icons.category_rounded,
      accentColor: const Color(0xFF94A3B8),
      groupType: groupType,
    ));
    await saveCategories();
  }

  static Future<void> renameCategory(String id, String title, String groupType) async {
    final index = categories.indexWhere((category) => category.id == id);
    if (index < 0) return;
    final old = categories[index];
    categories[index] = DughryCategoryItem(
      id: old.id,
      titleAr: title,
      icon: old.icon,
      accentColor: old.accentColor,
      groupType: groupType,
    );
    await saveCategories();
  }

  static Future<void> deleteCategory(String id) async {
    if (categories.length <= 1) return;
    categories.removeWhere((category) => category.id == id);
    hiddenCategoryIds.remove(id);
    await saveCategories();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('hidden_category_ids', hiddenCategoryIds.toList());
  }

  static Future<void> setCategoryVisibility(String id, bool visible) async {
    if (visible) {
      hiddenCategoryIds.remove(id);
    } else {
      hiddenCategoryIds.add(id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('hidden_category_ids', hiddenCategoryIds.toList());
  }

  static Future<void> restoreCategoryVisibility() async {
    final prefs = await SharedPreferences.getInstance();
    hiddenCategoryIds
      ..clear()
      ..addAll(prefs.getStringList('hidden_category_ids') ?? const []);
  }

  static final List<DughryCartEntry> cartItems = [];
  static final List<DughryOrderRecord> orders = [];

  static Future<void> restoreCommerceState() async {
    final prefs = await SharedPreferences.getInstance();
    final productById = {for (final product in sampleProducts) product.id: product};
    try {
      final savedCart = jsonDecode(prefs.getString('cart_items_v1') ?? '[]') as List<dynamic>;
      cartItems
        ..clear()
        ..addAll(savedCart.map((raw) {
          final value = Map<String, dynamic>.from(raw as Map);
          final product = productById[value['productId']];
          final quantity = (value['quantity'] as num?)?.toInt() ?? 1;
          if (product == null || quantity < 1) return null;
          return DughryCartEntry(product: product, quantity: quantity);
        }).whereType<DughryCartEntry>());
    } catch (_) {
      cartItems.clear();
    }
    try {
      final savedOrders = jsonDecode(prefs.getString('orders_v1') ?? '[]') as List<dynamic>;
      orders
        ..clear()
        ..addAll(savedOrders.map((raw) {
          final value = Map<String, dynamic>.from(raw as Map);
          return DughryOrderRecord(
            orderId: value['orderId'] as String,
            createdAt: DateTime.parse(value['createdAt'] as String),
            governorateAr: value['governorateAr'] as String,
            summaryText: value['summaryText'] as String,
            totalAmount: (value['totalAmount'] as num).toDouble(),
            statusText: value['statusText'] as String,
            latitude: (value['latitude'] as num?)?.toDouble(),
            longitude: (value['longitude'] as num?)?.toDouble(),
          );
        }));
    } catch (_) {
      orders.clear();
    }
  }

  static Future<void> _persistCart() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart_items_v1', jsonEncode(cartItems.map((entry) => {
      'productId': entry.product.id,
      'quantity': entry.quantity,
    }).toList()));
  }

  static DughryOrderRecord _orderFromRemote(Map<String, dynamic> row) {
    return DughryOrderRecord(
      orderId: row['order_id'] as String,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      governorateAr: row['governorate_ar'] as String? ?? '',
      summaryText: row['summary_text'] as String? ?? '',
      totalAmount: (row['total_amount'] as num?)?.toDouble() ?? 0,
      statusText: row['status_text'] as String? ?? 'بانتظار الاستلام',
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
    );
  }

  static Future<void> refreshRemoteOrders() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final rows = await dughrySupabase
        .from('customer_orders')
        .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude')
        .order('created_at', ascending: false)
        .limit(500);
    orders
      ..clear()
      ..addAll((rows as List).map((row) =>
          _orderFromRemote(Map<String, dynamic>.from(row as Map))));
    await _persistOrders();
  }

  static Future<void> updateOrderStatus(String orderId, String status) async {
    if (DughryPortalStore.isAdminPreviewSession) {
      final previewIndex = orders.indexWhere((order) => order.orderId == orderId);
      if (previewIndex < 0) return;
      final previewOld = orders[previewIndex];
      orders[previewIndex] = DughryOrderRecord(
        orderId: previewOld.orderId,
        createdAt: previewOld.createdAt,
        governorateAr: previewOld.governorateAr,
        summaryText: previewOld.summaryText,
        totalAmount: previewOld.totalAmount,
        statusText: status,
        latitude: previewOld.latitude,
        longitude: previewOld.longitude,
      );
      await _persistOrders();
      return;
    }
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يلزم تسجيل دخول إداري موثق لتحديث الطلب.');
    }
    final updated = await dughrySupabase
        .from('customer_orders')
        .update({'status_text': status})
        .eq('order_id', orderId)
        .select('order_id');
    if ((updated as List).isEmpty) {
      throw StateError('لم يتم تحديث الطلب على الخادم.');
    }
    final index = orders.indexWhere((order) => order.orderId == orderId);
    if (index < 0) return;
    final old = orders[index];
    orders[index] = DughryOrderRecord(
      orderId: old.orderId,
      createdAt: old.createdAt,
      governorateAr: old.governorateAr,
      summaryText: old.summaryText,
      totalAmount: old.totalAmount,
      statusText: status,
      latitude: old.latitude,
      longitude: old.longitude,
    );
    await _persistOrders();
  }

  static Future<void> _persistOrders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('orders_v1', jsonEncode(orders.map((order) => {
      'orderId': order.orderId,
      'createdAt': order.createdAt.toIso8601String(),
      'governorateAr': order.governorateAr,
      'summaryText': order.summaryText,
      'totalAmount': order.totalAmount,
      'statusText': order.statusText,
      'latitude': order.latitude,
      'longitude': order.longitude,
    }).toList()));
  }

  static int get totalCartCount {
    int total = 0;
    for (final item in cartItems) {
      total += item.quantity;
    }
    return total;
  }

  static double get cartSubtotal {
    double sum = 0;
    for (final item in cartItems) {
      sum += item.lineTotal;
    }
    return sum;
  }

  static Future<void> addToCart(DughryCatalogProduct? product) async {
    if (product == null) return;
    for (final item in cartItems) {
      if (item.product.id == product.id) {
        item.quantity += 1;
        await _persistCart();
        return;
      }
    }
    cartItems.add(DughryCartEntry(product: product, quantity: 1));
    await _persistCart();
  }

  static Future<void> decrementOrRemove(String? productId) async {
    if (productId == null) return;
    for (int i = 0; i < cartItems.length; i++) {
      final item = cartItems[i];
      if (item.product.id == productId) {
        if (item.quantity > 1) {
          item.quantity -= 1;
        } else {
          cartItems.removeAt(i);
        }
        await _persistCart();
        return;
      }
    }
  }

  static Future<DughryOrderRecord?> checkoutCart(String locationLabel) async {
    if (cartItems.isEmpty) return null;
    if (!DughryLocationStore.isCurrentAreaAvailable) return null;
    final selectedGovernorate = DughryLocationStore.currentGovernorate.nameAr;
    if (cartItems.any((entry) => entry.product.governorateAr != selectedGovernorate)) {
      return null;
    }
    final amount = cartSubtotal;
    final count = totalCartCount;
    final record = DughryOrderRecord(
      orderId:
          'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      createdAt: DateTime.now(),
      governorateAr: locationLabel,
      summaryText: 'طلب يحتوي على $count عنصر من دوجري',
      totalAmount: amount,
      statusText: 'بانتظار الاستلام',
      latitude: DughryLocationStore.currentLatitude,
      longitude: DughryLocationStore.currentLongitude,
    );
    await dughrySupabase.from('customer_orders').insert({
      'order_id': record.orderId,
      'created_at': record.createdAt.toUtc().toIso8601String(),
      'governorate_ar': record.governorateAr,
      'summary_text': record.summaryText,
      'total_amount': record.totalAmount,
      'status_text': 'بانتظار الاستلام',
      'latitude': record.latitude,
      'longitude': record.longitude,
    });
    orders.insert(0, record);
    cartItems.clear();
    await _persistCart();
    await _persistOrders();
    return record;
  }

  static const List<DughryCatalogProduct> sampleProducts = [
    DughryCatalogProduct(
      id: 'PRD-1',
      nameAr: 'طقم أدوات مطبخ تجريبي',
      categoryId: 'home_tools',
      categoryTitleAr: 'أدوات منزلية',
      governorateAr: 'القاهرة',
      price: 165.0,
      unitLabel: 'لكل 5 كجم',
      icon: Icons.shopping_bag_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-2',
      nameAr: 'خلاط كهربائي 900 واط',
      categoryId: 'electrical_appliances',
      categoryTitleAr: 'أجهزة كهربائية',
      governorateAr: 'الجيزة',
      price: 2450.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.soup_kitchen_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-3',
      nameAr: 'كشف جراحة وعظام',
      categoryId: 'doctor_booking',
      categoryTitleAr: 'حجز دكتور',
      governorateAr: 'المنيا',
      price: 300.0,
      unitLabel: 'لكل كشف',
      icon: Icons.medical_services_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-4',
      nameAr: 'صيانة وتنظيف تكييف سبليت',
      categoryId: 'technicians',
      categoryTitleAr: 'عمال فنيين',
      governorateAr: 'القاهرة',
      price: 450.0,
      unitLabel: 'لكل زيارة',
      icon: Icons.home_repair_service_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-5',
      nameAr: 'وجبة مشويات مشكلة',
      categoryId: 'restaurants',
      categoryTitleAr: 'مطاعم',
      governorateAr: 'القاهرة',
      price: 185.0,
      unitLabel: 'لكل وجبة',
      icon: Icons.restaurant_menu_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-6',
      nameAr: 'بيتزا خضار وسط',
      categoryId: 'restaurants',
      categoryTitleAr: 'مطاعم',
      governorateAr: 'الجيزة',
      price: 145.0,
      unitLabel: 'لكل بيتزا',
      icon: Icons.local_pizza_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-7',
      nameAr: 'تيشيرت قطني رجالي',
      categoryId: 'clothing',
      categoryTitleAr: 'ملابس',
      governorateAr: 'القاهرة',
      price: 220.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.checkroom_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-8',
      nameAr: 'حذاء رياضي رجالي',
      categoryId: 'clothing',
      categoryTitleAr: 'ملابس',
      governorateAr: 'الجيزة',
      price: 850.0,
      unitLabel: 'لكل زوج',
      icon: Icons.shopping_bag_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-9',
      nameAr: 'مروحة حائط 16 بوصة',
      categoryId: 'electrical_appliances',
      categoryTitleAr: 'أجهزة كهربائية',
      governorateAr: 'القاهرة',
      price: 1290.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.toys_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-10',
      nameAr: 'فلتر زيت سيارة',
      categoryId: 'spare_parts',
      categoryTitleAr: 'قطع غيار',
      governorateAr: 'الجيزة',
      price: 180.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.settings_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-11',
      nameAr: 'بطارية سيارة 70 أمبير',
      categoryId: 'spare_parts',
      categoryTitleAr: 'قطع غيار',
      governorateAr: 'القاهرة',
      price: 2700.0,
      unitLabel: 'لكل بطارية',
      icon: Icons.battery_charging_full_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-12',
      nameAr: 'كشف باطنة تجريبي',
      categoryId: 'doctor_booking',
      categoryTitleAr: 'حجز دكتور',
      governorateAr: 'القاهرة',
      price: 350.0,
      unitLabel: 'لكل كشف',
      icon: Icons.medical_services_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-13',
      nameAr: 'غرفة فندقية لليلة',
      categoryId: 'hotels',
      categoryTitleAr: 'فنادق',
      governorateAr: 'القاهرة',
      price: 1200.0,
      unitLabel: 'لليلة',
      icon: Icons.hotel_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-14',
      nameAr: 'حجز غرفة فندقية',
      categoryId: 'hotels',
      categoryTitleAr: 'فنادق',
      governorateAr: 'الجيزة',
      price: 950.0,
      unitLabel: 'لليلة',
      icon: Icons.bed_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-15',
      nameAr: 'طقم أواني طهي',
      categoryId: 'home_tools',
      categoryTitleAr: 'أدوات منزلية',
      governorateAr: 'القاهرة',
      price: 680.0,
      unitLabel: 'لكل طقم',
      icon: Icons.kitchen_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-16',
      nameAr: 'مشوار داخل القاهرة',
      categoryId: 'transport',
      categoryTitleAr: 'مواصلات',
      governorateAr: 'القاهرة',
      price: 90.0,
      unitLabel: 'لكل مشوار',
      icon: Icons.local_taxi_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-17',
      nameAr: 'مشوار داخل الجيزة',
      categoryId: 'transport',
      categoryTitleAr: 'مواصلات',
      governorateAr: 'الجيزة',
      price: 110.0,
      unitLabel: 'لكل مشوار',
      icon: Icons.directions_car_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-18',
      nameAr: 'سماعة بلوتوث مستعملة',
      categoryId: 'open_market',
      categoryTitleAr: 'سوق دوجري المفتوح',
      governorateAr: 'القاهرة',
      price: 450.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.headphones_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-19',
      nameAr: 'مكتب خشب مستعمل',
      categoryId: 'open_market',
      categoryTitleAr: 'سوق دوجري المفتوح',
      governorateAr: 'الجيزة',
      price: 750.0,
      unitLabel: 'لكل قطعة',
      icon: Icons.chair_rounded,
      badge: 'بيانات تجريبية',
    ),
    DughryCatalogProduct(
      id: 'PRD-20',
      nameAr: 'زيارة سباك منزلية',
      categoryId: 'technicians',
      categoryTitleAr: 'عمال فنيين',
      governorateAr: 'الجيزة',
      price: 300.0,
      unitLabel: 'لكل زيارة',
      icon: Icons.plumbing_rounded,
      badge: 'بيانات تجريبية',
    ),
  ];
}
