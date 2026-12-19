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
  final String centerAr;
  final String description;
  final String? imageUrl;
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
    this.centerAr = '',
    this.description = '',
    this.imageUrl,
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
  final String paymentMethod;
  final DateTime? customerPaidAt;
  final DateTime? merchantPaidAt;
  final double commissionRate;
  final double commissionAmount;
  final DateTime? customerReceivedAt;
  final DateTime? serviceScheduledAt;
  final String serviceMode;
  final String serviceNotes;
  final String categoryId;
  final String serviceBookingStatus;
  final DateTime? serviceProviderConfirmedAt;
  final DateTime? serviceStartedAt;
  final DateTime? serviceCompletedAt;
  final DateTime? customerServiceConfirmedAt;
  final String serviceCancellationReason;

  bool get isProfessionalService =>
      DughryProfessionalServiceFlow.isProfessionalCategory(categoryId) ||
      serviceScheduledAt != null ||
      serviceMode.isNotEmpty;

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
    this.paymentMethod = 'cash_on_delivery',
    this.customerPaidAt,
    this.merchantPaidAt,
    this.commissionRate = 0,
    this.commissionAmount = 0,
    this.customerReceivedAt,
    this.serviceScheduledAt,
    this.serviceMode = '',
    this.serviceNotes = '',
    this.categoryId = '',
    this.serviceBookingStatus = '',
    this.serviceProviderConfirmedAt,
    this.serviceStartedAt,
    this.serviceCompletedAt,
    this.customerServiceConfirmedAt,
    this.serviceCancellationReason = '',
  });
}

class DughryProfessionalServiceFlow {
  static const Set<String> categoryIds = {
    'doctor_booking', 'technicians', 'lawyers',
  };

  static bool isProfessionalCategory(String categoryId) =>
      categoryIds.contains(categoryId);

  static String departmentLabel(String categoryId) => switch (categoryId) {
    'doctor_booking' => 'حجز الدكتور',
    'technicians' => 'خدمات الفني',
    'lawyers' => 'الاستشارات القانونية',
    _ => 'الخدمة',
  };

  static String bookingStatusLabel(String status) => switch (status) {
    'pending_provider' => 'بانتظار تأكيد مقدم الخدمة',
    'confirmed' => 'تم تأكيد الموعد',
    'declined' => 'اعتذر مقدم الخدمة عن الموعد',
    'in_progress' => 'الخدمة قيد التنفيذ',
    'awaiting_customer_confirmation' => 'بانتظار تأكيد العميل إتمام الخدمة',
    'customer_confirmed' => 'العميل أكد إتمام الخدمة',
    'cancelled' => 'تم إلغاء الحجز',
    _ => 'حالة الحجز غير محددة',
  };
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
    DughryCategoryItem(
      id: 'lawyers',
      titleAr: 'محامون واستشارات قانونية',
      icon: Icons.gavel_rounded,
      accentColor: Color(0xFF7C5A31),
      groupType: 'خدمات قانونية',
    ),
  ];

  static final Set<String> hiddenCategoryIds = {};

  static bool isCategoryVisible(String id) => id != 'hotels' && !hiddenCategoryIds.contains(id);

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

  // Orders that still need the customer's attention. Delivered orders remain
  // visible until the customer confirms receipt; rejected/cancelled orders do
  // not keep a badge alive.
  static int get pendingCustomerOrderCount => orders.where((order) {
    final approval = order.adminApprovalStatus.toLowerCase();
    final delivery = order.deliveryStatus.toLowerCase();
    final status = order.statusText.toLowerCase();
    final isRejectedOrCancelled =
        approval == 'rejected' ||
        approval == 'cancelled' ||
        approval == 'canceled' ||
        delivery == 'cancelled' ||
        delivery == 'canceled' ||
        status.contains('ملغي') ||
        status.contains('ملغى') ||
        status.toLowerCase().contains('cancel');
    return !isRejectedOrCancelled && order.customerReceivedAt == null;
  }).length;
  static final List<DughryCatalogProduct> providerCatalogProducts = [];
  static List<DughryCatalogProduct> get catalogProducts => [
    ...providerCatalogProducts,
    ...sampleProducts,
  ];

  static const int _providerCatalogPageSize = 500;
  static const Duration _providerCatalogCacheDuration = Duration(seconds: 30);
  static DateTime? _providerCatalogLoadedAt;
  static Future<void>? _providerCatalogRefreshInFlight;
  static final Map<String, List<DughryCatalogProduct>> _providerItemsCache = {};
  static final Map<String, DateTime> _providerItemsLoadedAt = {};
  static final Map<String, Future<List<DughryCatalogProduct>>> _providerItemsInFlight = {};

  static DughryCatalogProduct? _catalogProductFromRow(
    Map<String, dynamic> row,
    ProviderDirectoryRecord provider,
  ) {
    if (!provider.role.isProvider) return null;
    final categoryId = UserRoleType.normalizeCategoryKey(
      row['category_key'] as String? ?? '',
    );
    final price = (row['price'] as num?)?.toDouble() ?? 0;
    // Supermarket availability is price-driven: a blank/zero price must never
    // leak into customer-facing catalogues, even if a stale row says "active".
    if (categoryId == 'supermarkets' && (!price.isFinite || price <= 0)) {
      return null;
    }
    final category = categories.firstWhere(
      (item) => item.id == categoryId,
      orElse: () => categories.first,
    );
    return DughryCatalogProduct(
      id: row['id'] as String,
      nameAr: row['name'] as String? ?? 'منتج',
      categoryId: categoryId,
      categoryTitleAr: category.titleAr,
      governorateAr: provider.governorateAr,
      centerAr: provider.addressOrCenter,
      description: row['description'] as String? ?? '',
      imageUrl: row['image_url'] as String?,
      price: price,
      unitLabel: row['unit_label'] as String? ?? 'لكل قطعة',
      icon: category.icon,
      badge: 'من مقدم خدمة معتمد',
      providerId: provider.id,
    );
  }

  static Future<void> refreshProviderCatalog({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _providerCatalogLoadedAt != null &&
        now.difference(_providerCatalogLoadedAt!) < _providerCatalogCacheDuration) {
      return;
    }
    final pending = _providerCatalogRefreshInFlight;
    if (pending != null) return pending;

    final refresh = () async {
      final rows = <Map<String, dynamic>>[];
      for (var offset = 0; ; offset += _providerCatalogPageSize) {
        final page = await dughrySupabase
            .from('provider_catalog_items')
            .select('id,provider_id,name,description,category_key,price,unit_label,image_url')
            .eq('status', 'active')
            .order('created_at', ascending: false)
            .order('id', ascending: true)
            .range(offset, offset + _providerCatalogPageSize - 1);
        final pageRows = page as List<dynamic>;
        rows.addAll(
          pageRows.map((row) => Map<String, dynamic>.from(row as Map)),
        );
        if (pageRows.length < _providerCatalogPageSize) break;
      }

      final providers = {
        for (final provider in DughryPortalStore.publicProviders)
          provider.id: provider,
      };
      final loaded = <DughryCatalogProduct>[];
      for (final row in rows) {
        final provider = providers[row['provider_id'] as String];
        if (provider == null) continue;
        final product = _catalogProductFromRow(row, provider);
        if (product != null) loaded.add(product);
      }
      providerCatalogProducts
        ..clear()
        ..addAll(loaded);
      _providerCatalogLoadedAt = DateTime.now();
    }();

    _providerCatalogRefreshInFlight = refresh;
    try {
      await refresh;
    } finally {
      _providerCatalogRefreshInFlight = null;
    }
  }

  // A provider page fetches only that provider's active items. It never
  // downloads the entire marketplace catalogue just to open one shop.
  static Future<List<DughryCatalogProduct>> loadProviderCatalog(
    ProviderDirectoryRecord provider,
    String categoryId,
  ) async {
    final key = '${provider.id}:$categoryId';
    final now = DateTime.now();
    final cachedAt = _providerItemsLoadedAt[key];
    final cached = _providerItemsCache[key];
    if (cached != null &&
        cachedAt != null &&
        now.difference(cachedAt) < _providerCatalogCacheDuration) {
      return List<DughryCatalogProduct>.unmodifiable(cached);
    }
    final pending = _providerItemsInFlight[key];
    if (pending != null) return pending;

    final load = () async {
      final rows = await dughrySupabase
          .from('provider_catalog_items')
          .select('id,provider_id,name,description,category_key,price,unit_label,image_url')
          .eq('provider_id', provider.id)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .order('id', ascending: true);
      final items = (rows as List<dynamic>)
          .map((raw) => _catalogProductFromRow(
                Map<String, dynamic>.from(raw as Map),
                provider,
              ))
          .whereType<DughryCatalogProduct>()
          .where((item) => item.categoryId == categoryId)
          .toList(growable: false);
      _providerItemsCache[key] = items;
      _providerItemsLoadedAt[key] = DateTime.now();
      return List<DughryCatalogProduct>.unmodifiable(items);
    }();

    _providerItemsInFlight[key] = load;
    try {
      return await load;
    } finally {
      _providerItemsInFlight.remove(key);
    }
  }

  static Future<void> restoreCommerceState() async {
    final prefs = await SharedPreferences.getInstance();
    final productById = {for (final product in catalogProducts) product.id: product};
    try {
      final savedCart = jsonDecode(prefs.getString('cart_items_v2') ?? '[]') as List<dynamic>;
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
      final savedOrders = jsonDecode(prefs.getString('orders_v2') ?? '[]') as List<dynamic>;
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
            paymentMethod: value['paymentMethod'] as String? ?? 'cash_on_delivery',
            customerPaidAt: DateTime.tryParse(value['customerPaidAt'] as String? ?? ''),
            merchantPaidAt: DateTime.tryParse(value['merchantPaidAt'] as String? ?? ''),
            commissionRate: (value['commissionRate'] as num?)?.toDouble() ?? 0,
            commissionAmount: (value['commissionAmount'] as num?)?.toDouble() ?? 0,
            customerReceivedAt: DateTime.tryParse(value['customerReceivedAt'] as String? ?? ''),
            serviceScheduledAt: DateTime.tryParse(value['serviceScheduledAt'] as String? ?? ''),
            serviceMode: value['serviceMode'] as String? ?? '',
            serviceNotes: value['serviceNotes'] as String? ?? '',
            categoryId: value['categoryId'] as String? ?? '',
            serviceBookingStatus: value['serviceBookingStatus'] as String? ?? '',
            serviceProviderConfirmedAt: DateTime.tryParse(value['serviceProviderConfirmedAt'] as String? ?? ''),
            serviceStartedAt: DateTime.tryParse(value['serviceStartedAt'] as String? ?? ''),
            serviceCompletedAt: DateTime.tryParse(value['serviceCompletedAt'] as String? ?? ''),
            customerServiceConfirmedAt: DateTime.tryParse(value['customerServiceConfirmedAt'] as String? ?? ''),
            serviceCancellationReason: value['serviceCancellationReason'] as String? ?? '',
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
    await prefs.setString('cart_items_v2', jsonEncode(cartItems.map((entry) => {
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
          'centerAr': entry.product.centerAr,
          'description': entry.product.description,
          'imageUrl': entry.product.imageUrl,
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
        centerAr: snapshot['centerAr'] as String? ?? '',
        description: snapshot['description'] as String? ?? '',
        imageUrl: snapshot['imageUrl'] as String?,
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
    await prefs.setString('cart_items_v2', '[]');
  }

  static Future<void> refreshRemoteOrders() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final rows = await dughryAdminSupabase
        .from('customer_orders')
        .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,payment_method,customer_paid_at,merchant_paid_at,commission_rate,commission_amount,customer_received_at,service_scheduled_at,service_mode,service_notes,service_booking_status,service_provider_confirmed_at,service_started_at,service_completed_at,customer_service_confirmed_at,service_cancellation_reason,customer_order_items(product_name,quantity,unit_price,category_id)')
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
    final categoryId = rawItems.isEmpty
        ? ''
        : (Map<String, dynamic>.from(rawItems.first as Map)['category_id'] as String? ?? '');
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
      paymentMethod: row['payment_method'] as String? ?? 'cash_on_delivery',
      customerPaidAt: DateTime.tryParse(row['customer_paid_at'] as String? ?? ''),
      merchantPaidAt: DateTime.tryParse(row['merchant_paid_at'] as String? ?? ''),
      commissionRate: (row['commission_rate'] as num?)?.toDouble() ?? 0,
      commissionAmount: (row['commission_amount'] as num?)?.toDouble() ?? 0,
      customerReceivedAt: DateTime.tryParse(row['customer_received_at'] as String? ?? ''),
      serviceScheduledAt: DateTime.tryParse(row['service_scheduled_at'] as String? ?? ''),
      serviceMode: row['service_mode'] as String? ?? '',
      serviceNotes: row['service_notes'] as String? ?? '',
      categoryId: categoryId,
      serviceBookingStatus: row['service_booking_status'] as String? ?? '',
      serviceProviderConfirmedAt: DateTime.tryParse(row['service_provider_confirmed_at'] as String? ?? ''),
      serviceStartedAt: DateTime.tryParse(row['service_started_at'] as String? ?? ''),
      serviceCompletedAt: DateTime.tryParse(row['service_completed_at'] as String? ?? ''),
      customerServiceConfirmedAt: DateTime.tryParse(row['customer_service_confirmed_at'] as String? ?? ''),
      serviceCancellationReason: row['service_cancellation_reason'] as String? ?? '',
    );
  }

  static Future<void> refreshCustomerOrders() async {
    final userId = DughryCustomerAuthStore.userId;
    if (userId == null) return;
    final rows = await dughrySupabase
        .from('customer_orders')
        .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,latitude,longitude,customer_full_name,customer_phone,address_text,admin_approval_status,preparation_status,delivery_status,payment_status,payment_method,customer_paid_at,merchant_paid_at,commission_rate,commission_amount,customer_received_at,service_scheduled_at,service_mode,service_notes,service_booking_status,service_provider_confirmed_at,service_started_at,service_completed_at,customer_service_confirmed_at,service_cancellation_reason,customer_order_items(product_name,quantity,unit_price,category_id)')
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
    final deleted = await dughryAdminSupabase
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
    final updated = await dughryAdminSupabase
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
      final updated = await dughryAdminSupabase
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
      paymentMethod: old.paymentMethod,
      customerPaidAt: old.customerPaidAt,
      merchantPaidAt: old.merchantPaidAt,
      commissionRate: old.commissionRate,
      commissionAmount: old.commissionAmount,
      customerReceivedAt: old.customerReceivedAt,
      serviceScheduledAt: old.serviceScheduledAt,
      serviceMode: old.serviceMode,
      serviceNotes: old.serviceNotes,
      categoryId: old.categoryId,
      serviceBookingStatus: old.serviceBookingStatus,
      serviceProviderConfirmedAt: old.serviceProviderConfirmedAt,
      serviceStartedAt: old.serviceStartedAt,
      serviceCompletedAt: old.serviceCompletedAt,
      customerServiceConfirmedAt: old.customerServiceConfirmedAt,
      serviceCancellationReason: old.serviceCancellationReason,
    );
    await _persistOrders();
  }

  static Future<void> _persistOrders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('orders_v2', jsonEncode(orders.map((order) => {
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
      'paymentMethod': order.paymentMethod,
      'customerPaidAt': order.customerPaidAt?.toIso8601String(),
      'merchantPaidAt': order.merchantPaidAt?.toIso8601String(),
      'commissionRate': order.commissionRate,
      'commissionAmount': order.commissionAmount,
      'customerReceivedAt': order.customerReceivedAt?.toIso8601String(),
      'serviceScheduledAt': order.serviceScheduledAt?.toIso8601String(),
      'serviceMode': order.serviceMode,
      'serviceNotes': order.serviceNotes,
      'categoryId': order.categoryId,
      'serviceBookingStatus': order.serviceBookingStatus,
      'serviceProviderConfirmedAt': order.serviceProviderConfirmedAt?.toIso8601String(),
      'serviceStartedAt': order.serviceStartedAt?.toIso8601String(),
      'serviceCompletedAt': order.serviceCompletedAt?.toIso8601String(),
      'customerServiceConfirmedAt': order.customerServiceConfirmedAt?.toIso8601String(),
      'serviceCancellationReason': order.serviceCancellationReason,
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

  static Future<List<DughryOrderRecord>?> checkoutCart(String locationLabel, {Map<String, dynamic>? serviceSchedule}) async {
    if (_checkoutInProgress) return null;
    _checkoutInProgress = true;
    try {
      if (cartItems.isEmpty) return null;
      final professionalEntries = cartItems.where((entry) =>
          DughryProfessionalServiceFlow.isProfessionalCategory(entry.product.categoryId)).toList();
      final professionalCategories = professionalEntries.map((entry) => entry.product.categoryId).toSet();
      final professionalProviders = professionalEntries.map((entry) => entry.product.providerId).whereType<String>().toSet();
      if (professionalCategories.length > 1 || professionalProviders.length > 1) {
        throw StateError('كل حجز مهني يتم في عملية مستقلة: احجز طبيبًا أو فنيًا أو محاميًا واحدًا في كل مرة.');
      }
      if (professionalEntries.isNotEmpty && serviceSchedule == null) {
        throw StateError('حدد موعد الخدمة وطريقة تقديمها قبل تأكيد الحجز.');
      }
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
        final hasProfessionalBooking = professionalEntries.isNotEmpty;
        final response = await dughrySupabase.rpc(
          hasProfessionalBooking
              ? 'create_customer_professional_bookings'
              : 'create_customer_orders_for_providers',
          params: {
            'p_order_id_prefix': orderPrefix,
            'p_governorate_ar': selectedGovernorate,
            'p_latitude': latitude,
            'p_longitude': longitude,
            'p_address_text': locationLabel,
            'p_items': itemsPayload,
            if (hasProfessionalBooking) ...{
              'p_scheduled_at': (serviceSchedule!['scheduledAt'] as DateTime).toUtc().toIso8601String(),
              'p_modes': serviceSchedule!['modes'],
              'p_notes': serviceSchedule!['notes']?.toString() ?? '',
            },
          },
        );
        final result = Map<String, dynamic>.from(response as Map);
        final remoteOrders = (result['orders'] as List? ?? const []);
        if (remoteOrders.isEmpty) throw StateError('لم ينشئ الخادم أي طلب.');
        final scheduledAt = serviceSchedule?['scheduledAt'] as DateTime?;
        final modes = serviceSchedule?['modes'] as Map<String, dynamic>? ?? const {};
        final notes = serviceSchedule?['notes']?.toString() ?? '';
        for (final raw in remoteOrders) {
          final row = Map<String, dynamic>.from(raw as Map);
          final providerId = row['provider_id'] as String;
          final providerItems = cartItems.where((entry) => entry.product.providerId == providerId).toList();
          final total = (row['total_amount'] as num).toDouble();
          final categoryId = providerItems.isEmpty ? '' : providerItems.first.product.categoryId;
          final mode = modes[categoryId]?.toString() ?? '';
          final orderId = row['order_id'] as String;
          final isProfessional = DughryProfessionalServiceFlow.isProfessionalCategory(categoryId);
          createdRecords.add(DughryOrderRecord(
            orderId: orderId,
            createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? createdAt,
            governorateAr: selectedGovernorate,
            summaryText: 'طلب من تاجر دوجري',
            totalAmount: total,
            statusText: isProfessional ? 'بانتظار تأكيد الموعد من مقدم الخدمة' : 'بانتظار الاستلام',
            latitude: latitude,
            longitude: longitude,
            customerFullName: DughryCustomerAuthStore.profile?['full_name'] as String? ?? '',
            customerPhone: DughryCustomerAuthStore.profile?['phone'] as String? ?? '',
            addressText: locationLabel,
            itemsSummary: providerItems.map((entry) => '${entry.product.nameAr} × ${entry.quantity} (${entry.lineTotal.toStringAsFixed(2)} ج.م)').join('، '),
            commissionRate: (row['commission_rate'] as num?)?.toDouble() ?? 0,
            commissionAmount: (row['commission_amount'] as num?)?.toDouble() ?? 0,
            serviceScheduledAt: isProfessional ? scheduledAt : null,
            serviceMode: isProfessional ? mode : '',
            serviceNotes: isProfessional ? notes : '',
            categoryId: categoryId,
            serviceBookingStatus: isProfessional ? 'pending_provider' : '',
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

  // Products must come from approved provider_catalog_items on the server.
  // Demo products are seeded as real provider-linked rows, never hard-coded here.
  static const List<DughryCatalogProduct> sampleProducts = [];
}
