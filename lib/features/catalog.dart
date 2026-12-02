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
  final String? providerId;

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
    this.providerId,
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
  final String customerFullName;
  final String customerPhone;
  final String addressText;
  final String itemsSummary;
  final String adminApprovalStatus;
  final String preparationStatus;
  final String deliveryStatus;
  final String paymentStatus;
  final double commissionRate;
  final double commissionAmount;
  final DateTime? customerReceivedAt;

  const DughryOrderRecord({
    required this.orderId,
    required this.createdAt,
    required this.governorateAr,
    required this.summaryText,
    required this.totalAmount,
    required this.statusText,
    this.latitude,
    this.longitude,
    this.customerFullName = '',
    this.customerPhone = '',
    this.addressText = '',
    this.itemsSummary = '',
    this.adminApprovalStatus = 'pending',
    this.preparationStatus = 'not_started',
    this.deliveryStatus = 'not_started',
    this.paymentStatus = 'unpaid',
    this.commissionRate = 0,
    this.commissionAmount = 0,
    this.customerReceivedAt,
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
      id: 'supermarkets',
      titleAr: 'سوبر ماركت',
      icon: Icons.shopping_basket_rounded,
      accentColor: Color(0xFF16A34A),
      groupType: 'تسوق',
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
        final defaults = List<DughryCategoryItem>.from(categories);
        final restoredById = {for (final item in restored) item.id: item};
        final defaultIds = defaults.map((item) => item.id).toSet();
        categories
          ..clear()
          ..addAll(defaults.map((item) => restoredById[item.id] ?? item))
          ..addAll(restored.where((item) => !defaultIds.contains(item.id)));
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

  // Optional test seam; production uses the Supabase insert below.
  static Future<void> Function(Map<String, dynamic>)? submitOrderOverride;
  static bool _checkoutInProgress = false;

  static final List<DughryCartEntry> cartItems = [];
  static final List<DughryOrderRecord> orders = [];
  static final List<DughryCatalogProduct> providerCatalogProducts = [];
  static List<DughryCatalogProduct> get catalogProducts => [
    ...providerCatalogProducts,
    ...sampleProducts,
  ];

  static Future<void> refreshProviderCatalog() async {
    final rows = await dughrySupabase
        .from('provider_catalog_items')
        .select('id,provider_id,name,category_key,price,unit_label')
        .eq('status', 'active')
        .order('created_at', ascending: false);
    final providers = {for (final p in DughryPortalStore.publicProviders) p.id: p};
    final loaded = <DughryCatalogProduct>[];
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final providerId = row['provider_id'] as String;
      final provider = providers[providerId];
      if (provider == null || provider.role != UserRoleType.merchant) continue;
      final categoryId = row['category_key'] as String? ?? '';
      final category = categories.firstWhere(
        (item) => item.id == categoryId,
        orElse: () => categories.first,
      );
      loaded.add(DughryCatalogProduct(
        id: row['id'] as String,
        nameAr: row['name'] as String? ?? 'منتج',
        categoryId: categoryId,
        categoryTitleAr: category.titleAr,
        governorateAr: provider.governorateAr,
        price: (row['price'] as num).toDouble(),
        unitLabel: row['unit_label'] as String? ?? 'لكل قطعة',
        icon: category.icon,
        badge: 'من تاجر معتمد',
        providerId: providerId,
      ));
    }
    providerCatalogProducts
      ..clear()
      ..addAll(loaded);
  }

  static Future<void> restoreCommerceState() async {
    final prefs = await SharedPreferences.getInstance();
    final productById = {for (final product in catalogProducts) product.id: product};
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
            customerFullName: value['customerFullName'] as String? ?? '',
            customerPhone: value['customerPhone'] as String? ?? '',
            addressText: value['addressText'] as String? ?? '',
            itemsSummary: value['itemsSummary'] as String? ?? '',
            adminApprovalStatus: value['adminApprovalStatus'] as String? ?? 'pending',
            preparationStatus: value['preparationStatus'] as String? ?? 'not_started',
            deliveryStatus: value['deliveryStatus'] as String? ?? 'not_started',
            paymentStatus: value['paymentStatus'] as String? ?? 'unpaid',
            commissionRate: (value['commissionRate'] as num?)?.toDouble() ?? 0,
            commissionAmount: (value['commissionAmount'] as num?)?.toDouble() ?? 0,
            customerReceivedAt: DateTime.tryParse(value['customerReceivedAt'] as String? ?? ''),
          );
        }));
    } catch (_) {
      orders.clear();
    }
    if (DughryCustomerAuthStore.isSignedIn) {
      // A signed-in account must never inherit another account's device cache.
      // The authenticated server rows are the sole source of truth.
      cartItems.clear();
      orders.clear();
      await _persistOrders();
      try {
        await syncCustomerCart();
        await refreshCustomerOrders();
      } catch (_) {
        // Keep the account isolated; retry cloud loading when connectivity returns.
      }
    }
  }

  static Future<void> _persistCart() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart_items_v1', jsonEncode(cartItems.map((entry) => {
      'productId': entry.product.id,
      'quantity': entry.quantity,
    }).toList()));

    final userId = DughryCustomerAuthStore.userId;
    if (userId == null) return;
    for (final entry in cartItems) {
      await dughrySupabase.from('customer_cart_items').upsert({
        'user_id': userId,
        'product_id': entry.product.id,
        'product_name': entry.product.nameAr,
        'category_id': entry.product.categoryId,
        'unit_price': entry.product.price,
        'quantity': entry.quantity,
        'product_snapshot': {
          'categoryTitleAr': entry.product.categoryTitleAr,
          'governorateAr': entry.product.governorateAr,
          'unitLabel': entry.product.unitLabel,
          'badge': entry.product.badge,
          'providerId': entry.product.providerId,
        },
      }, onConflict: 'user_id,product_id');
    }
    final remoteRows = await dughrySupabase
        .from('customer_cart_items')
        .select('product_id')
        .eq('user_id', userId);
    final keepIds = cartItems.map((entry) => entry.product.id).toSet();
    for (final raw in remoteRows as List) {
      final id = (raw as Map)['product_id'] as String;
      if (!keepIds.contains(id)) {
        await dughrySupabase.from('customer_cart_items')
            .delete().eq('user_id', userId).eq('product_id', id);
      }
    }
  }

  static Future<void> syncCustomerCart() async {
    final userId = DughryCustomerAuthStore.userId;
    if (userId == null) return;
    final rows = await dughrySupabase
        .from('customer_cart_items')
        .select()
        .eq('user_id', userId)
        .order('created_at');
    final productById = {for (final product in catalogProducts) product.id: product};
    cartItems.clear();
    for (final raw in rows as List) {
      final row = Map<String, dynamic>.from(raw as Map);
      final id = row['product_id'] as String;
      final snapshot = Map<String, dynamic>.from(row['product_snapshot'] as Map? ?? const {});
      final product = productById[id] ?? DughryCatalogProduct(
        id: id,
        nameAr: row['product_name'] as String? ?? 'منتج محفوظ',
        categoryId: row['category_id'] as String? ?? '',
        categoryTitleAr: snapshot['categoryTitleAr'] as String? ?? 'منتجات',
        governorateAr: snapshot['governorateAr'] as String? ?? '',
        price: (row['unit_price'] as num).toDouble(),
        unitLabel: snapshot['unitLabel'] as String? ?? 'للقطعة',
        icon: Icons.shopping_bag_rounded,
        badge: snapshot['badge'] as String? ?? 'محفوظ',
        providerId: snapshot['providerId'] as String?,
      );
      cartItems.add(DughryCartEntry(
        product: product,
        quantity: (row['quantity'] as num?)?.toInt() ?? 1,
      ));
    }
    // Do not merge anonymous or previous-account device data into this account.
    await _persistCart();
  }

  static Future<void> clearLocalCartAfterSignOut() async {
    cartItems.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cart_items_v1', '[]');
  }

  static Future<void> refreshRemoteOrders() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final rows = await dughrySupabase
        .from('customer_orders')
        .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,commission_rate,commission_amount,customer_received_at,customer_order_items(product_name,quantity,unit_price)')
        .order('created_at', ascending: false);
    final remoteOrders = (rows as List).map((raw) {
      final row = Map<String, dynamic>.from(raw as Map);
      return _orderFromRemote(row);
    }).toList();
    orders
      ..clear()
      ..addAll(remoteOrders);
    await _persistOrders();
  }

  static DughryOrderRecord _orderFromRemote(Map<String, dynamic> row) {
    final rawItems = row['customer_order_items'] as List? ?? const [];
    final itemsSummary = rawItems.map((raw) {
      final item = Map<String, dynamic>.from(raw as Map);
      final quantity = (item['quantity'] as num?)?.toInt() ?? 1;
      final price = (item['unit_price'] as num?)?.toDouble() ?? 0;
      return '${item['product_name']} × $quantity (${(price * quantity).toStringAsFixed(2)} ج.م)';
    }).join('، ');
    return DughryOrderRecord(
      orderId: row['order_id'] as String,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      governorateAr: row['governorate_ar'] as String? ?? '',
      summaryText: row['summary_text'] as String? ?? '',
      totalAmount: (row['total_amount'] as num).toDouble(),
      statusText: row['status_text'] as String? ?? 'بانتظار الموافقة',
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      customerFullName: row['customer_full_name'] as String? ?? '',
      customerPhone: row['customer_phone'] as String? ?? '',
      addressText: row['address_text'] as String? ?? '',
      itemsSummary: itemsSummary,
      adminApprovalStatus: row['admin_approval_status'] as String? ?? 'pending',
      preparationStatus: row['preparation_status'] as String? ?? 'not_started',
      deliveryStatus: row['delivery_status'] as String? ?? 'not_started',
      paymentStatus: row['payment_status'] as String? ?? 'unpaid',
      commissionRate: (row['commission_rate'] as num?)?.toDouble() ?? 0,
      commissionAmount: (row['commission_amount'] as num?)?.toDouble() ?? 0,
      customerReceivedAt: DateTime.tryParse(row['customer_received_at'] as String? ?? ''),
    );
  }

  static Future<void> refreshCustomerOrders() async {
    final userId = DughryCustomerAuthStore.userId;
    if (userId == null) return;
    final rows = await dughrySupabase
        .from('customer_orders')
        .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,commission_rate,commission_amount,customer_received_at,customer_order_items(product_name,quantity,unit_price)')
        .eq('customer_user_id', userId)
        .order('created_at', ascending: false);
    orders
      ..clear()
      ..addAll((rows as List).map((raw) =>
          _orderFromRemote(Map<String, dynamic>.from(raw as Map))));
    await _persistOrders();
  }

  static Future<void> deleteRemoteOrder(String orderId) async {
    if (DughryPortalStore.isAdminPreviewSession) {
      orders.removeWhere((order) => order.orderId == orderId);
      await _persistOrders();
      return;
    }
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب الإدارة المعتمد.');
    }
    final deleted = await dughrySupabase
        .from('customer_orders')
        .delete()
        .eq('order_id', orderId)
        .select('order_id');
    if ((deleted as List).isEmpty) {
      throw StateError('لم يتم حذف الطلب من خادم دوجري.');
    }
    orders.removeWhere((order) => order.orderId == orderId);
    await _persistOrders();
  }

  static Future<void> updateOrderWorkflow(
    String orderId,
    Map<String, dynamic> changes,
  ) async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب الإدارة المعتمد.');
    }
    final updated = await dughrySupabase
        .from('customer_orders')
        .update(changes)
        .eq('order_id', orderId)
        .select('order_id');
    if ((updated as List).isEmpty) {
      throw StateError('لم يتم حفظ تحديث الطلب على الخادم.');
    }
    await refreshRemoteOrders();
  }

  static Future<void> updateOrderStatus(String orderId, String status) async {
    if (DughryPortalStore.isAdminPreviewSession) {
      // Local preview only; it never changes server data.
    } else {
      if (!DughryPortalStore.isAdminAuthenticated) {
        throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
      }
      final updated = await dughrySupabase
          .from('customer_orders')
          .update({'status_text': status})
          .eq('order_id', orderId)
          .select('order_id');
      if ((updated as List).isEmpty) {
        throw StateError('لم يتم تحديث حالة الطلب على الخادم.');
      }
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
      customerFullName: old.customerFullName,
      customerPhone: old.customerPhone,
      addressText: old.addressText,
      itemsSummary: old.itemsSummary,
      adminApprovalStatus: old.adminApprovalStatus,
      preparationStatus: old.preparationStatus,
      deliveryStatus: old.deliveryStatus,
      paymentStatus: old.paymentStatus,
      commissionRate: old.commissionRate,
      commissionAmount: old.commissionAmount,
      customerReceivedAt: old.customerReceivedAt,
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
      'customerFullName': order.customerFullName,
      'customerPhone': order.customerPhone,
      'addressText': order.addressText,
      'itemsSummary': order.itemsSummary,
      'adminApprovalStatus': order.adminApprovalStatus,
      'preparationStatus': order.preparationStatus,
      'deliveryStatus': order.deliveryStatus,
      'paymentStatus': order.paymentStatus,
      'commissionRate': order.commissionRate,
      'commissionAmount': order.commissionAmount,
      'customerReceivedAt': order.customerReceivedAt?.toIso8601String(),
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

  static Future<List<DughryOrderRecord>?> checkoutCart(String locationLabel) async {
    if (_checkoutInProgress) return null;
    _checkoutInProgress = true;
    try {
      if (cartItems.isEmpty) return null;
      if (!DughryLocationStore.isCurrentAreaAvailable) return null;
      final selectedGovernorate = DughryLocationStore.currentGovernorate.nameAr;
      if (cartItems.any((entry) => entry.product.governorateAr != selectedGovernorate)) return null;
      if (submitOrderOverride == null && !DughryCustomerAuthStore.isSignedIn) {
        throw StateError('أنشئ حساب عميل أو سجل الدخول أولاً لحفظ الطلب باسمك.');
      }

      final orderPrefix = 'ORD-${DateTime.now().microsecondsSinceEpoch}';
      final createdAt = DateTime.now();
      final count = totalCartCount;
      final latitude = DughryLocationStore.currentLatitude;
      final longitude = DughryLocationStore.currentLongitude;
      final testSubmitter = submitOrderOverride;
      final createdRecords = <DughryOrderRecord>[];
      if (testSubmitter != null) {
        final orderId = orderPrefix;
        await testSubmitter({
          'order_id': orderId,
          'governorate_ar': locationLabel,
          'summary_text': 'طلب يحتوي على $count عنصر من دوجري',
          'total_amount': cartSubtotal,
          'items': cartItems.map((entry) => {
            'product_id': entry.product.id,
            'product_name': entry.product.nameAr,
            'category_id': entry.product.categoryId,
            'unit_price': entry.product.price,
            'quantity': entry.quantity,
          }).toList(),
        });
        createdRecords.add(DughryOrderRecord(
          orderId: orderId,
          createdAt: createdAt,
          governorateAr: selectedGovernorate,
          summaryText: 'طلب يحتوي على $count عنصر من دوجري',
          totalAmount: cartSubtotal,
          statusText: 'بانتظار الاستلام',
          latitude: latitude,
          longitude: longitude,
          customerFullName: DughryCustomerAuthStore.profile?['full_name'] as String? ?? '',
          customerPhone: DughryCustomerAuthStore.profile?['phone'] as String? ?? '',
          addressText: locationLabel,
          itemsSummary: cartItems.map((entry) => '${entry.product.nameAr} × ${entry.quantity} (${entry.lineTotal.toStringAsFixed(2)} ج.م)').join('، '),
        ));
      } else {
        final itemsPayload = cartItems.map((entry) {
          final product = entry.product;
          if (product.providerId == null) {
            throw StateError('هذا الصنف تجريبي أو غير مرتبط بتاجر معتمد، لذلك لا يمكن إرسال طلب حقيقي عليه.');
          }
          return {
            'product_id': product.id,
            'quantity': entry.quantity,
          };
        }).toList();
        final response = await dughrySupabase.rpc('create_customer_orders_for_providers', params: {
          'p_order_id_prefix': orderPrefix,
          'p_governorate_ar': selectedGovernorate,
          'p_latitude': latitude,
          'p_longitude': longitude,
          'p_address_text': locationLabel,
          'p_items': itemsPayload,
        });
        final result = Map<String, dynamic>.from(response as Map);
        final remoteOrders = (result['orders'] as List? ?? const []);
        if (remoteOrders.isEmpty) throw StateError('لم ينشئ الخادم أي طلب.');
        for (final raw in remoteOrders) {
          final row = Map<String, dynamic>.from(raw as Map);
          final providerId = row['provider_id'] as String;
          final providerItems = cartItems.where((entry) => entry.product.providerId == providerId).toList();
          final total = (row['total_amount'] as num).toDouble();
          createdRecords.add(DughryOrderRecord(
            orderId: row['order_id'] as String,
            createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? createdAt,
            governorateAr: selectedGovernorate,
            summaryText: 'طلب من تاجر دوجري',
            totalAmount: total,
            statusText: 'بانتظار الاستلام',
            latitude: latitude,
            longitude: longitude,
            customerFullName: DughryCustomerAuthStore.profile?['full_name'] as String? ?? '',
            customerPhone: DughryCustomerAuthStore.profile?['phone'] as String? ?? '',
            addressText: locationLabel,
            itemsSummary: providerItems.map((entry) => '${entry.product.nameAr} × ${entry.quantity} (${entry.lineTotal.toStringAsFixed(2)} ج.م)').join('، '),
          ));
        }
      }

      orders.insertAll(0, createdRecords);
      cartItems.clear();
      await _persistCart();
      await _persistOrders();
      return createdRecords;
    } finally {
      _checkoutInProgress = false;
    }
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
