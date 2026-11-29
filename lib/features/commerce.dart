part of dughry;

enum DughryEntryKind { merchantProduct, providerService, openMarket }
enum DughryEntryStatus { pending, approved, rejected, hidden, sold }

class DughryManagedEntry {
  final String id;
  final String ownerId;
  final DughryEntryKind kind;
  final String categoryId;
  final String title;
  final String description;
  final double price;
  final double? offerPrice;
  final String governorateId;
  final String areaName;
  final List<String> imagePaths;
  final Map<String, String> attributes;
  final DughryEntryStatus status;
  final bool isAvailable;
  final DateTime createdAt;

  const DughryManagedEntry({
    required this.id, required this.ownerId, required this.kind,
    required this.categoryId, required this.title, required this.description,
    required this.price, this.offerPrice, required this.governorateId,
    required this.areaName, this.imagePaths = const [],
    this.attributes = const {}, this.status = DughryEntryStatus.pending,
    this.isAvailable = true, required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id, 'ownerId': ownerId, 'kind': kind.name,
    'categoryId': categoryId, 'title': title, 'description': description,
    'price': price, 'offerPrice': offerPrice,
    'governorateId': governorateId, 'areaName': areaName,
    'imagePaths': imagePaths, 'attributes': attributes,
    'status': status.name, 'isAvailable': isAvailable,
    'createdAt': createdAt.toIso8601String(),
  };

  factory DughryManagedEntry.fromJson(Map<String, dynamic> json) =>
      DughryManagedEntry(
        id: json['id'] as String,
        ownerId: json['ownerId'] as String,
        kind: DughryEntryKind.values.firstWhere(
          (v) => v.name == json['kind'],
          orElse: () => DughryEntryKind.openMarket,
        ),
        categoryId: json['categoryId'] as String? ?? 'open_market',
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        price: (json['price'] as num?)?.toDouble() ?? 0,
        offerPrice: (json['offerPrice'] as num?)?.toDouble(),
        governorateId: json['governorateId'] as String? ?? 'cairo',
        areaName: json['areaName'] as String? ?? '',
        imagePaths: (json['imagePaths'] as List<dynamic>? ?? const []).whereType<String>().toList(),
        attributes: (json['attributes'] as Map<String, dynamic>? ?? const {}).map((k, v) => MapEntry(k, v.toString())),
        status: DughryEntryStatus.values.firstWhere(
          (v) => v.name == json['status'],
          orElse: () => DughryEntryStatus.pending,
        ),
        isAvailable: json['isAvailable'] as bool? ?? true,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      );

  DughryManagedEntry copyWith({
    DughryEntryStatus? status, bool? isAvailable,
    String? title, String? description, double? price,
    double? offerPrice, List<String>? imagePaths,
    Map<String, String>? attributes,
  }) => DughryManagedEntry(
    id: id, ownerId: ownerId, kind: kind, categoryId: categoryId,
    title: title ?? this.title, description: description ?? this.description,
    price: price ?? this.price, offerPrice: offerPrice ?? this.offerPrice,
    governorateId: governorateId, areaName: areaName,
    imagePaths: imagePaths ?? this.imagePaths,
    attributes: attributes ?? this.attributes,
    status: status ?? this.status, isAvailable: isAvailable ?? this.isAvailable,
    createdAt: createdAt,
  );
}

class DughryManagedOrder {
  final String id, entryId, buyerId, sellerId, areaLabel, status;
  final double amount;
  final DateTime createdAt;
  const DughryManagedOrder({
    required this.id, required this.entryId, required this.buyerId,
    required this.sellerId, required this.amount, required this.areaLabel,
    required this.status, required this.createdAt,
  });
  Map<String, dynamic> toJson() => {
    'id': id, 'entryId': entryId, 'buyerId': buyerId, 'sellerId': sellerId,
    'amount': amount, 'areaLabel': areaLabel, 'status': status,
    'createdAt': createdAt.toIso8601String(),
  };
  factory DughryManagedOrder.fromJson(Map<String, dynamic> j) => DughryManagedOrder(
    id: j['id'] as String, entryId: j['entryId'] as String,
    buyerId: j['buyerId'] as String, sellerId: j['sellerId'] as String,
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    areaLabel: j['areaLabel'] as String? ?? '',
    status: j['status'] as String? ?? 'جديد',
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
  );
}

class DughryCommerceStore {
  static const _entriesKey = 'dughry_managed_entries_v1';
  static const _ordersKey = 'dughry_managed_orders_v1';
  static final List<DughryManagedEntry> entries = [];
  static final List<DughryManagedOrder> orders = [];

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final rawEntries = jsonDecode(prefs.getString(_entriesKey) ?? '[]') as List;
    final rawOrders = jsonDecode(prefs.getString(_ordersKey) ?? '[]') as List;
    entries..clear()..addAll(rawEntries.map((v) => DughryManagedEntry.fromJson(Map<String, dynamic>.from(v as Map))));
    orders..clear()..addAll(rawOrders.map((v) => DughryManagedOrder.fromJson(Map<String, dynamic>.from(v as Map))));
  }

  static Future<void> persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_entriesKey, jsonEncode(entries.map((v) => v.toJson()).toList()));
    await prefs.setString(_ordersKey, jsonEncode(orders.map((v) => v.toJson()).toList()));
  }

  static Future<void> saveEntry(DughryManagedEntry entry, {required String actorId}) async {
    if (entry.ownerId != actorId) throw StateError('لا يمكنك تعديل محتوى حساب آخر.');
    final i = entries.indexWhere((v) => v.id == entry.id);
    if (i < 0) {
      entries.insert(0, entry);
    } else {
      entries[i] = entry.copyWith(status: DughryEntryStatus.pending);
    }
    await persist();
  }

  static Future<void> moderate(String id, DughryEntryStatus status) async {
    final i = entries.indexWhere((v) => v.id == id);
    if (i >= 0) entries[i] = entries[i].copyWith(status: status);
    await persist();
  }

  static Future<void> setAvailability(String id, String actorId, bool enabled) async {
    final i = entries.indexWhere((v) => v.id == id);
    if (i < 0 || entries[i].ownerId != actorId) throw StateError('لا يمكنك تعديل محتوى حساب آخر.');
    entries[i] = entries[i].copyWith(isAvailable: enabled);
    await persist();
  }

  static Future<void> deleteOwned(String id, String actorId) async {
    entries.removeWhere((v) => v.id == id && v.ownerId == actorId);
    await persist();
  }

  static Future<DughryManagedOrder?> requestPurchase(DughryManagedEntry entry, String buyerId) async {
    if (entry.ownerId == buyerId || entry.status != DughryEntryStatus.approved || !entry.isAvailable) return null;
    final order = DughryManagedOrder(
      id: 'BUY-' + DateTime.now().microsecondsSinceEpoch.toString(),
      entryId: entry.id, buyerId: buyerId, sellerId: entry.ownerId,
      amount: entry.offerPrice ?? entry.price,
      areaLabel: entry.governorateId + ' - ' + entry.areaName,
      status: 'طلب شراء تجريبي جديد', createdAt: DateTime.now(),
    );
    orders.insert(0, order);
    await persist();
    return order;
  }

  static Future<void> updateOrderStatus(String orderId, String sellerId, String status) async {
    final i = orders.indexWhere((v) => v.id == orderId && v.sellerId == sellerId);
    if (i < 0) throw StateError('الطلب غير موجود أو لا يتبع حسابك.');
    final old = orders[i];
    orders[i] = DughryManagedOrder(
      id: old.id, entryId: old.entryId, buyerId: old.buyerId,
      sellerId: old.sellerId, amount: old.amount, areaLabel: old.areaLabel,
      status: status, createdAt: old.createdAt,
    );
    await persist();
  }

  static List<DughryManagedEntry> visibleInArea(String govId, String area) => entries.where((v) =>
    v.status == DughryEntryStatus.approved && v.isAvailable &&
    v.governorateId == govId && (v.areaName == area || v.areaName == 'كل المنطقة')).toList();

  static List<DughryManagedEntry> ownedBy(String ownerId) => entries.where((v) => v.ownerId == ownerId).toList();
}
