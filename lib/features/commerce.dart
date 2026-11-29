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
  final String districtId;
  final String districtName;
  final String areaId;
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
    this.districtId = '', this.districtName = '', this.areaId = '',
    required this.areaName, this.imagePaths = const [],
    this.attributes = const {}, this.status = DughryEntryStatus.pending,
    this.isAvailable = true, required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id, 'ownerId': ownerId, 'kind': kind.name,
    'categoryId': categoryId, 'title': title, 'description': description,
    'price': price, 'offerPrice': offerPrice,
    'governorateId': governorateId, 'districtId': districtId,
    'districtName': districtName, 'areaId': areaId, 'areaName': areaName,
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
        districtId: json['districtId'] as String? ?? '',
        districtName: json['districtName'] as String? ?? '',
        areaId: json['areaId'] as String? ?? '',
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
    double? offerPrice, bool clearOfferPrice = false,
    List<String>? imagePaths, Map<String, String>? attributes,
  }) => DughryManagedEntry(
    id: id, ownerId: ownerId, kind: kind, categoryId: categoryId,
    title: title ?? this.title, description: description ?? this.description,
    price: price ?? this.price, offerPrice: clearOfferPrice ? null : offerPrice ?? this.offerPrice,
    governorateId: governorateId, districtId: districtId,
    districtName: districtName, areaId: areaId, areaName: areaName,
    imagePaths: imagePaths ?? this.imagePaths,
    attributes: attributes ?? this.attributes,
    status: status ?? this.status, isAvailable: isAvailable ?? this.isAvailable,
    createdAt: createdAt,
  );
}

class DughryManagedOrder {
  final String id, entryId, buyerId, sellerId, areaLabel, status, requestDetails;
  final double amount;
  final DateTime createdAt;
  const DughryManagedOrder({
    required this.id, required this.entryId, required this.buyerId,
    required this.sellerId, required this.amount, required this.areaLabel,
    required this.status, required this.createdAt, this.requestDetails = '',
  });
  Map<String, dynamic> toJson() => {
    'id': id, 'entryId': entryId, 'buyerId': buyerId, 'sellerId': sellerId,
    'amount': amount, 'areaLabel': areaLabel, 'status': status,
    'requestDetails': requestDetails, 'createdAt': createdAt.toIso8601String(),
  };
  factory DughryManagedOrder.fromJson(Map<String, dynamic> j) => DughryManagedOrder(
    id: j['id'] as String, entryId: j['entryId'] as String,
    buyerId: j['buyerId'] as String, sellerId: j['sellerId'] as String,
    amount: (j['amount'] as num?)?.toDouble() ?? 0,
    areaLabel: j['areaLabel'] as String? ?? '',
    status: j['status'] as String? ?? 'جديد',
    requestDetails: j['requestDetails'] as String? ?? '',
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
    if (i >= 0 && entries[i].ownerId != actorId) {
      throw StateError('هذا المحتوى مملوك لحساب آخر.');
    }
    if (i < 0) {
      entries.insert(0, entry);
    } else {
      entries[i] = entry.copyWith(
        status: DughryEntryStatus.pending,
        clearOfferPrice: entry.offerPrice == null,
      );
    }
    await persist();
  }

  static Future<void> moderate(String id, DughryEntryStatus status) async {
    final i = entries.indexWhere((v) => v.id == id);
    if (i >= 0) {
      entries[i] = entries[i].copyWith(status: status);
      await DughryNotificationStore.add(
        entries[i].ownerId,
        'قرار الإدارة بشأن المحتوى',
        entries[i].title + ' — ' + _statusLabel(status),
      );
    }
    await persist();
  }

  static Future<void> setAvailability(String id, String actorId, bool enabled) async {
    final i = entries.indexWhere((v) => v.id == id);
    if (i < 0 || entries[i].ownerId != actorId) throw StateError('لا يمكنك تعديل محتوى حساب آخر.');
    entries[i] = entries[i].copyWith(isAvailable: enabled);
    await persist();
  }

  static Future<void> markSold(String id, String actorId) async {
    final i = entries.indexWhere((v) => v.id == id && v.ownerId == actorId);
    if (i < 0) throw StateError('الإعلان غير موجود أو لا يتبع حسابك.');
    entries[i] = entries[i].copyWith(status: DughryEntryStatus.sold, isAvailable: false);
    await persist();
  }

  static Future<void> deleteOwned(String id, String actorId) async {
    entries.removeWhere((v) => v.id == id && v.ownerId == actorId);
    await persist();
  }

  static Future<DughryManagedOrder?> requestPurchase(DughryManagedEntry entry, String buyerId, {String requestDetails = ''}) async {
    if (entry.ownerId == buyerId || entry.status != DughryEntryStatus.approved || !entry.isAvailable || !DughryPortalStore.isAccountActive(buyerId)) return null;
    final order = DughryManagedOrder(
      id: 'BUY-' + DateTime.now().microsecondsSinceEpoch.toString(),
      entryId: entry.id, buyerId: buyerId, sellerId: entry.ownerId,
      amount: entry.offerPrice ?? entry.price,
      areaLabel: entry.governorateId + ' - ' + entry.areaName,
      status: 'طلب شراء تجريبي جديد', createdAt: DateTime.now(),
      requestDetails: requestDetails,
    );
    orders.insert(0, order);
    await persist();
    await DughryNotificationStore.add(
      entry.ownerId,
      'طلب شراء جديد',
      'وصلك طلب شراء جديد للإعلان: ' + entry.title,
    );
    return order;
  }

  static Future<void> updateOrderStatus(String orderId, String sellerId, String status) async {
    final i = orders.indexWhere((v) => v.id == orderId && v.sellerId == sellerId);
    if (i < 0 || !DughryPortalStore.isAccountActive(sellerId)) throw StateError('الطلب غير موجود أو الحساب غير مفعل.');
    final old = orders[i];
    orders[i] = DughryManagedOrder(
      id: old.id, entryId: old.entryId, buyerId: old.buyerId,
      sellerId: old.sellerId, amount: old.amount, areaLabel: old.areaLabel,
      status: status, createdAt: old.createdAt,
      requestDetails: old.requestDetails,
    );
    await persist();
    await DughryNotificationStore.add(
      old.buyerId,
      'تحديث طلب الشراء',
      'تم تحديث حالة طلبك إلى: ' + status,
    );
  }

  static List<DughryManagedEntry> visibleInArea(String govId, String area) => entries.where((v) =>
    v.status == DughryEntryStatus.approved && v.isAvailable &&
    DughryPortalStore.isAccountActive(v.ownerId) &&
    v.governorateId == govId && (v.areaName == area || v.areaName == 'كل المنطقة')).toList();

  static List<DughryManagedEntry> ownedBy(String ownerId) => entries.where((v) => v.ownerId == ownerId).toList();
}


class DughryMyContentScreen extends StatefulWidget {
  final String ownerId;
  final DughryEntryKind kind;
  const DughryMyContentScreen({super.key, required this.ownerId, required this.kind});

  @override
  State<DughryMyContentScreen> createState() => _DughryMyContentScreenState();
}

class _DughryMyContentScreenState extends State<DughryMyContentScreen> {
  String get _title => switch (widget.kind) {
    DughryEntryKind.merchantProduct => 'إدارة منتجاتي',
    DughryEntryKind.providerService => 'إدارة خدماتي',
    DughryEntryKind.openMarket => 'إعلاناتي في السوق المفتوح',
  };

  Future<void> _edit([DughryManagedEntry? entry]) async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(
      builder: (_) => DughryEntryEditor(ownerId: widget.ownerId, kind: widget.kind, existing: entry),
    ));
    if (changed == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = DughryCommerceStore.ownedBy(widget.ownerId)
        .where((v) => v.kind == widget.kind).toList();
    return Scaffold(
      appBar: AppBar(title: Text(_title), actions: [IconButton(tooltip: 'طلبات العملاء', icon: const Icon(Icons.receipt_long_rounded), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DughryManagedOrdersScreen(userId: widget.ownerId, sellerMode: true))))]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(), icon: const Icon(Icons.add),
        label: const Text('إضافة جديد'),
      ),
      body: items.isEmpty
          ? const Center(child: Text('لا يوجد محتوى مضاف حتى الآن'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Card(
                  child: ListTile(
                    leading: item.imagePaths.isNotEmpty && File(item.imagePaths.first).existsSync()
                        ? Image.file(File(item.imagePaths.first), width: 54, height: 54, fit: BoxFit.cover)
                        : const Icon(Icons.inventory_2_outlined, size: 36),
                    title: Text(item.title),
                    subtitle: Text(
                      item.price.toStringAsFixed(0) + ' ج.م • ' + item.areaName +
                      ' • ' + _statusLabel(item.status),
                    ),
                    onTap: () => _edit(item),
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _edit(item);
                        } else if (action == 'toggle') {
                          await DughryCommerceStore.setAvailability(item.id, widget.ownerId, !item.isAvailable);
                        } else if (action == 'sold') {
                          await DughryCommerceStore.markSold(item.id, widget.ownerId);
                        } else if (action == 'delete') {
                          await DughryCommerceStore.deleteOwned(item.id, widget.ownerId);
                        }
                        if (mounted) setState(() {});
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('تعديل')),
                        const PopupMenuItem(value: 'toggle', child: Text('تغيير الإتاحة')),
                        if (widget.kind == DughryEntryKind.openMarket)
                          const PopupMenuItem(value: 'sold', child: Text('تم البيع')),
                        const PopupMenuItem(value: 'delete', child: Text('حذف')),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

String _statusLabel(DughryEntryStatus status) => switch (status) {
  DughryEntryStatus.pending => 'بانتظار مراجعة الإدارة',
  DughryEntryStatus.approved => 'منشور',
  DughryEntryStatus.rejected => 'مرفوض',
  DughryEntryStatus.hidden => 'مخفي',
  DughryEntryStatus.sold => 'تم البيع',
};

class DughryEntryEditor extends StatefulWidget {
  final String ownerId;
  final DughryEntryKind kind;
  final DughryManagedEntry? existing;
  const DughryEntryEditor({super.key, required this.ownerId, required this.kind, this.existing});
  @override
  State<DughryEntryEditor> createState() => _DughryEntryEditorState();
}

class _DughryEntryEditorState extends State<DughryEntryEditor> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _offer = TextEditingController();
  final _details = TextEditingController();
  final _condition = TextEditingController();
  final _picker = ImagePicker();
  String _category = 'open_market';
  String _gov = DughryLocationStore.selectedGovernorateId;
  String _districtId = '';
  String _districtName = '';
  String _areaId = '';
  String _area = DughryLocationStore.selectedCenter;
  List<String> _images = [];

  List<DughryCategoryItem> get _categories {
    final available = DughryAppStateStore.categories.where((v) {
      if (widget.kind == DughryEntryKind.openMarket) return v.id == 'open_market' && DughryAppStateStore.isCategoryAvailable(v.id);
      if (widget.kind == DughryEntryKind.providerService) {
        return ['technicians', 'doctor_booking', 'transport'].contains(v.id) && DughryAppStateStore.isCategoryAvailable(v.id);
      }
      return !['open_market', 'technicians', 'doctor_booking', 'transport'].contains(v.id) && DughryAppStateStore.isCategoryAvailable(v.id);
    }).toList();
    final existingId = widget.existing?.categoryId;
    if (existingId != null && !available.any((v) => v.id == existingId)) {
      final existingCategory = DughryAppStateStore.categories.where((v) => v.id == existingId).toList();
      if (existingCategory.isNotEmpty) available.add(existingCategory.first);
    }
    return available;
  }

  String get _detailsLabel {
    if (_category == 'restaurants') return 'الأحجام والإضافات';
    if (_category == 'clothing') return 'المقاسات والألوان';
    if (_category == 'electrical_appliances') return 'الموديل والمواصفات';
    if (_category == 'spare_parts') return 'رقم القطعة والتوافق';
    if (_category == 'hotels') return 'نوع الغرفة والمرافق';
    if (widget.kind == DughryEntryKind.providerService) return 'نطاق الخدمة والخبرة';
    return 'تفاصيل إضافية أو حالة المنتج';
  }

  @override
  void initState() {
    super.initState();
    final old = widget.existing;
    if (old != null) {
      _title.text = old.title;
      _description.text = old.description;
      _price.text = old.price.toString();
      _offer.text = old.offerPrice?.toString() ?? '';
      _category = old.categoryId;
      _gov = old.governorateId;
      _districtId = old.districtId;
      _districtName = old.districtName;
      _areaId = old.areaId;
      _area = old.areaName;
      _images = List.of(old.imagePaths);
      _details.text = old.attributes.entries.where((v) => v.key != 'حالة المنتج').map((v) => v.value).join('، ');
      _condition.text = old.attributes['حالة المنتج'] ?? '';
    } else {
      _category = _categories.isEmpty ? '' : _categories.first.id;
      final districts = DughryGeoCatalog.districtsForGovernorate(_gov);
      if (districts.isNotEmpty) {
        _districtId = districts.first.id;
        _districtName = districts.first.nameAr;
        final areas = DughryGeoCatalog.shiyakhasForDistrict(_districtId);
        if (areas.isNotEmpty) {
          _areaId = areas.first.id;
          _area = areas.first.nameAr;
        }
      }
    }
  }

  @override
  void dispose() {
    _title.dispose(); _description.dispose(); _price.dispose();
    _offer.dispose(); _details.dispose(); _condition.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final files = await _picker.pickMultiImage(imageQuality: 82, maxWidth: 1400);
    if (files.isNotEmpty && mounted) setState(() => _images = files.map((v) => v.path).toList());
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final old = widget.existing;
    final item = DughryManagedEntry(
      id: old?.id ?? 'ENT-' + DateTime.now().microsecondsSinceEpoch.toString(),
      ownerId: widget.ownerId, kind: widget.kind, categoryId: _category,
      title: _title.text.trim(), description: _description.text.trim(),
      price: double.parse(_price.text.trim()),
      offerPrice: _offer.text.trim().isEmpty ? null : double.tryParse(_offer.text.trim()),
      governorateId: _gov, districtId: _districtId,
      districtName: _districtName, areaId: _areaId, areaName: _area,
      imagePaths: _images,
      attributes: {_detailsLabel: _details.text.trim(), if (_condition.text.trim().isNotEmpty) 'حالة المنتج': _condition.text.trim()},
      status: DughryEntryStatus.pending, isAvailable: old?.isAvailable ?? true,
      createdAt: old?.createdAt ?? DateTime.now(),
    );
    await DughryCommerceStore.saveEntry(item, actorId: widget.ownerId);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final districts = DughryGeoCatalog.districtsForGovernorate(_gov);
    final areas = DughryGeoCatalog.shiyakhasForDistrict(_districtId);
    final fallbackAreas = DughryLocationStore.majorCities[_gov] ?? <String>[];
    if (_categories.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('إضافة محتوى جديد')),
        body: const Center(child: Text('لا توجد أقسام مفعلة لهذا النوع حالياً. راجع الإدارة.')),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'إضافة محتوى جديد' : 'تعديل المحتوى')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'الاسم أو العنوان'),
            validator: (v) => v == null || v.trim().isEmpty ? 'اكتب الاسم' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _description, maxLines: 3, decoration: const InputDecoration(labelText: 'الوصف والتفاصيل')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _category, decoration: const InputDecoration(labelText: 'القسم'),
            items: _categories.map((v) => DropdownMenuItem(value: v.id, child: Text(v.titleAr))).toList(),
            onChanged: (v) { if (v != null) setState(() => _category = v); },
          ),
          const SizedBox(height: 10),
          if (widget.kind == DughryEntryKind.openMarket)
            TextFormField(controller: _condition, decoration: const InputDecoration(labelText: 'حالة المنتج: جديد أم مستعمل')),
          if (widget.kind == DughryEntryKind.openMarket) const SizedBox(height: 10),
          TextFormField(controller: _price, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'السعر بالجنيه المصري'),
            validator: (v) => double.tryParse(v ?? '') == null || double.parse(v!) <= 0 ? 'أدخل سعراً صحيحاً' : null),
          const SizedBox(height: 10),
          TextFormField(controller: _offer, keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'سعر العرض (اختياري)')),
          const SizedBox(height: 10),
          TextFormField(controller: _details, decoration: InputDecoration(labelText: _detailsLabel)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _gov, decoration: const InputDecoration(labelText: 'المحافظة'),
            items: DughryLocationStore.governorates.map((v) => DropdownMenuItem(value: v.id, child: Text(v.nameAr))).toList(),
            onChanged: (v) { if (v != null) setState(() {
              _gov = v;
              final list = DughryGeoCatalog.districtsForGovernorate(v);
              _districtId = list.isEmpty ? '' : list.first.id;
              _districtName = list.isEmpty ? '' : list.first.nameAr;
              final localAreas = DughryGeoCatalog.shiyakhasForDistrict(_districtId);
              _areaId = localAreas.isEmpty ? '' : localAreas.first.id;
              _area = localAreas.isEmpty ? 'كل المنطقة' : localAreas.first.nameAr;
            }); },
          ),
          const SizedBox(height: 10),
          if (districts.isNotEmpty)
            DropdownButtonFormField<String>(
              value: districts.any((v) => v.id == _districtId) ? _districtId : districts.first.id,
              decoration: const InputDecoration(labelText: 'المركز أو الحي / القسم'),
              items: districts.map((v) => DropdownMenuItem(value: v.id, child: Text(v.nameAr))).toList(),
              onChanged: (v) { if (v != null) setState(() {
                _districtId = v;
                _districtName = DughryGeoCatalog.findDistrict(v)?.nameAr ?? '';
                final localAreas = DughryGeoCatalog.shiyakhasForDistrict(v);
                _areaId = localAreas.isEmpty ? '' : localAreas.first.id;
                _area = localAreas.isEmpty ? _districtName : localAreas.first.nameAr;
              }); },
            )
          else
            const Text('لا توجد تقسيمات تفصيلية مسجلة لهذه المحافظة بعد.'),
          const SizedBox(height: 10),
          if (areas.isNotEmpty)
            DropdownButtonFormField<String>(
              value: areas.any((v) => v.id == _areaId) ? _areaId : areas.first.id,
              decoration: const InputDecoration(labelText: 'القرية أو الشياخة أو المنطقة'),
              items: areas.map((v) => DropdownMenuItem(value: v.id, child: Text(v.nameAr))).toList(),
              onChanged: (v) { if (v != null) setState(() {
                _areaId = v;
                _area = DughryGeoCatalog.shiyakhas.where((item) => item.id == v).first.nameAr;
              }); },
            )
          else
            DropdownButtonFormField<String>(
              value: fallbackAreas.contains(_area) ? _area : (fallbackAreas.isEmpty ? null : fallbackAreas.first),
              decoration: const InputDecoration(labelText: 'المدينة أو المنطقة'),
              items: fallbackAreas.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) { if (v != null) setState(() => _area = v); },
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: _pickImages, icon: const Icon(Icons.photo_library_outlined),
            label: Text('اختيار صور متعددة (' + _images.length.toString() + ')')),
          if (_images.isNotEmpty)
            SizedBox(height: 86, child: ListView(scrollDirection: Axis.horizontal, children: _images.map((path) =>
              Padding(padding: const EdgeInsets.only(left: 7), child: File(path).existsSync()
                ? Image.file(File(path), width: 82, height: 82, fit: BoxFit.cover)
                : const Icon(Icons.broken_image_outlined))).toList())),
          const SizedBox(height: 18),
          FilledButton(onPressed: _save, child: const Text('حفظ وإرسال للمراجعة')),
          const SizedBox(height: 12),
          const Text('سيظل المحتوى غير منشور حتى توافق عليه الإدارة. الحفظ الحالي محلي على هذا الجهاز.',
            style: TextStyle(fontSize: 11, color: DughryColors.textSecondary)),
        ]),
      ),
    );
  }
}

class DughryAdminContentReviewScreen extends StatefulWidget {
  const DughryAdminContentReviewScreen({super.key});
  @override
  State<DughryAdminContentReviewScreen> createState() => _DughryAdminContentReviewScreenState();
}

class _DughryAdminContentReviewScreenState extends State<DughryAdminContentReviewScreen> {
  @override
  Widget build(BuildContext context) {
    final pending = DughryCommerceStore.entries.where((v) => v.status == DughryEntryStatus.pending).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('مراجعة المنتجات والخدمات وإعلانات السوق')),
      body: pending.isEmpty
        ? const Center(child: Text('لا توجد عناصر بانتظار المراجعة'))
        : ListView.builder(padding: const EdgeInsets.all(12), itemCount: pending.length,
          itemBuilder: (context, index) {
            final item = pending[index];
            return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(item.categoryId + ' • ' + item.governorateId + ' • ' + item.areaName),
                Text(item.description),
                Text(item.price.toStringAsFixed(0) + ' ج.م'),
                if (item.imagePaths.isNotEmpty && File(item.imagePaths.first).existsSync())
                  Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Image.file(File(item.imagePaths.first), height: 100)),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: () async {
                    await DughryCommerceStore.moderate(item.id, DughryEntryStatus.approved);
                    if (mounted) setState(() {});
                  }, child: const Text('موافقة ونشر'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () async {
                    await DughryCommerceStore.moderate(item.id, DughryEntryStatus.rejected);
                    if (mounted) setState(() {});
                  }, child: const Text('رفض'))),
                ]),
              ],
            )));
          }),
    );
  }
}


class DughryManagedOrdersScreen extends StatefulWidget {
  final String userId;
  final bool sellerMode;
  const DughryManagedOrdersScreen({super.key, required this.userId, required this.sellerMode});
  @override
  State<DughryManagedOrdersScreen> createState() => _DughryManagedOrdersScreenState();
}

class _DughryManagedOrdersScreenState extends State<DughryManagedOrdersScreen> {
  @override
  Widget build(BuildContext context) {
    final orders = DughryCommerceStore.orders.where((v) =>
      widget.sellerMode ? v.sellerId == widget.userId : v.buyerId == widget.userId).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.sellerMode ? 'طلبات العملاء الواردة' : 'طلبات الشراء الخاصة بي')),
      body: orders.isEmpty
        ? const Center(child: Text('لا توجد طلبات حتى الآن'))
        : ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: orders.length,
          itemBuilder: (context, index) {
            final order = orders[index];
            final matches = DughryCommerceStore.entries.where((v) => v.id == order.entryId).toList();
            final DughryManagedEntry? entry = matches.isEmpty ? null : matches.first;
            return Card(child: ListTile(
              title: Text(entry?.title ?? 'إعلان محذوف'),
              subtitle: Text(order.id + ' • ' + order.status + ' • ' + order.areaLabel + (order.requestDetails.isEmpty ? '' : ' • ' + order.requestDetails)),
              trailing: widget.sellerMode
                ? PopupMenuButton<String>(
                    onSelected: (status) async {
                      await DughryCommerceStore.updateOrderStatus(order.id, widget.userId, status);
                      if (mounted) setState(() {});
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'تم قبول الطلب', child: Text('قبول الطلب')),
                      PopupMenuItem(value: 'جارٍ التجهيز', child: Text('جارٍ التجهيز')),
                      PopupMenuItem(value: 'جاهز للتسليم', child: Text('جاهز للتسليم')),
                      PopupMenuItem(value: 'تم التسليم', child: Text('تم التسليم')),
                      PopupMenuItem(value: 'مرفوض / ملغي', child: Text('رفض / إلغاء')),
                    ],
                  )
                : Text(order.amount.toStringAsFixed(0) + ' ج.م'),
            ));
          },
        ),
    );
  }
}


class DughryAdminCategoriesScreen extends StatefulWidget {
  const DughryAdminCategoriesScreen({super.key});
  @override
  State<DughryAdminCategoriesScreen> createState() => _DughryAdminCategoriesScreenState();
}

class _DughryAdminCategoriesScreenState extends State<DughryAdminCategoriesScreen> {
  final _title = TextEditingController();
  final _group = TextEditingController(text: 'عام');

  @override
  void dispose() {
    _title.dispose();
    _group.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    try {
      await DughryAppStateStore.addCustomCategory(_title.text, _group.text);
      _title.clear();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = DughryAppStateStore.categories;
    return Scaffold(
      appBar: AppBar(title: const Text('إدارة أقسام دوجري')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        const Text('إظهار أو إخفاء الأقسام للعملاء', style: TextStyle(fontWeight: FontWeight.bold)),
        ...categories.map((category) => Card(
          child: SwitchListTile(
            value: DughryAppStateStore.isCategoryAvailable(category.id),
            title: Text(category.titleAr),
            subtitle: Text(category.groupType),
            onChanged: (enabled) async {
              await DughryAppStateStore.setCategoryAvailability(category.id, enabled);
              if (mounted) setState(() {});
            },
            secondary: category.id.startsWith('custom_')
              ? IconButton(
                  tooltip: 'حذف القسم',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    await DughryAppStateStore.removeCustomCategory(category.id);
                    if (mounted) setState(() {});
                  },
                )
              : const Icon(Icons.category_outlined),
          ),
        )),
        const Divider(),
        const Text('إضافة قسم جديد', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'اسم القسم')),
        const SizedBox(height: 8),
        TextField(controller: _group, decoration: const InputDecoration(labelText: 'المجموعة / نوع النشاط')),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('إضافة القسم')),
      ]),
    );
  }
}


class DughryLocalNotification {
  final String id, userId, title, body;
  final DateTime createdAt;
  final bool isRead;
  const DughryLocalNotification({
    required this.id, required this.userId, required this.title,
    required this.body, required this.createdAt, this.isRead = false,
  });
  Map<String, dynamic> toJson() => {
    'id': id, 'userId': userId, 'title': title, 'body': body,
    'createdAt': createdAt.toIso8601String(), 'isRead': isRead,
  };
  factory DughryLocalNotification.fromJson(Map<String, dynamic> j) =>
      DughryLocalNotification(
        id: j['id'] as String, userId: j['userId'] as String,
        title: j['title'] as String? ?? '', body: j['body'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        isRead: j['isRead'] as bool? ?? false,
      );
}

class DughryNotificationStore {
  static const _key = 'dughry_local_notifications_v1';
  static final List<DughryLocalNotification> items = [];

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonDecode(prefs.getString(_key) ?? '[]') as List;
    items
      ..clear()
      ..addAll(raw.map((v) => DughryLocalNotification.fromJson(Map<String, dynamic>.from(v as Map))));
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(items.map((v) => v.toJson()).toList()));
  }

  static Future<void> add(String userId, String title, String body) async {
    items.insert(0, DughryLocalNotification(
      id: 'NTF-' + DateTime.now().microsecondsSinceEpoch.toString(),
      userId: userId, title: title, body: body, createdAt: DateTime.now(),
    ));
    await _persist();
  }

  static Future<void> markRead(String id, String userId) async {
    final index = items.indexWhere((v) => v.id == id && v.userId == userId);
    if (index < 0) return;
    final old = items[index];
    items[index] = DughryLocalNotification(
      id: old.id, userId: old.userId, title: old.title, body: old.body,
      createdAt: old.createdAt, isRead: true,
    );
    await _persist();
  }

  static List<DughryLocalNotification> forUser(String userId) =>
      items.where((v) => v.userId == userId).toList();

  static int unreadCount(String userId) =>
      items.where((v) => v.userId == userId && !v.isRead).length;
}

class DughryNotificationsScreen extends StatefulWidget {
  final String userId;
  const DughryNotificationsScreen({super.key, required this.userId});
  @override
  State<DughryNotificationsScreen> createState() => _DughryNotificationsScreenState();
}

class _DughryNotificationsScreenState extends State<DughryNotificationsScreen> {
  @override
  Widget build(BuildContext context) {
    final notifications = DughryNotificationStore.forUser(widget.userId);
    return Scaffold(
      appBar: AppBar(title: const Text('إشعارات دوجري')),
      body: notifications.isEmpty
        ? const Center(child: Text('لا توجد إشعارات حتى الآن'))
        : ListView.builder(
          padding: const EdgeInsets.all(12), itemCount: notifications.length,
          itemBuilder: (context, index) {
            final item = notifications[index];
            return Card(
              child: ListTile(
                leading: Icon(item.isRead ? Icons.notifications_none : Icons.notifications_active,
                  color: item.isRead ? DughryColors.silverMuted : DughryColors.goldBright),
                title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(item.body + '\n' + item.createdAt.toString()),
                onTap: () async {
                  await DughryNotificationStore.markRead(item.id, widget.userId);
                  if (mounted) setState(() {});
                },
              ),
            );
          },
        ),
    );
  }
}


class DughryPurchaseRequestScreen extends StatefulWidget {
  final DughryManagedEntry entry;
  final String buyerId;
  const DughryPurchaseRequestScreen({super.key, required this.entry, required this.buyerId});
  @override
  State<DughryPurchaseRequestScreen> createState() => _DughryPurchaseRequestScreenState();
}

class _DughryPurchaseRequestScreenState extends State<DughryPurchaseRequestScreen> {
  final _notes = TextEditingController();
  DateTime? _date;
  TimeOfDay? _time;
  bool _busy = false;

  bool get _needsSchedule => ['doctor_booking', 'hotels', 'transport'].contains(widget.entry.categoryId);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (selected != null && mounted) setState(() => _time = selected);
  }

  Future<void> _submit() async {
    if (_needsSchedule && _date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر تاريخ الموعد أو الحجز أولاً.')),
      );
      return;
    }
    if (['doctor_booking', 'transport'].contains(widget.entry.categoryId) && _time == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر الوقت المناسب أولاً.')),
      );
      return;
    }
    setState(() => _busy = true);
    final details = <String>[
      if (_date != null) 'التاريخ: ' + _date!.toIso8601String().split('T').first,
      if (_time != null) 'الوقت: ' + _time!.format(context),
      if (_notes.text.trim().isNotEmpty) 'ملاحظات: ' + _notes.text.trim(),
    ].join(' • ');
    final order = await DughryCommerceStore.requestPurchase(
      widget.entry, widget.buyerId, requestDetails: details,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (order == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر إرسال الطلب. راجع حالة الحساب وإتاحة العنصر.')),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم تسجيل الطلب التجريبي رقم ' + order.id)),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تأكيد طلبك')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.entry.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text((widget.entry.offerPrice ?? widget.entry.price).toStringAsFixed(0) + ' ج.م'),
        const SizedBox(height: 14),
        if (_needsSchedule) ...[
          const Text('اختيار موعد مبدئي للحجز أو الخدمة'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_month_rounded),
            label: Text(_date == null ? 'اختيار التاريخ' : _date!.toIso8601String().split('T').first),
          ),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.access_time_rounded),
            label: Text(_time == null ? 'اختيار الوقت' : _time!.format(context)),
          ),
        ],
        TextField(
          controller: _notes,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'ملاحظات أو تفاصيل الطلب',
            hintText: 'الكمية، الإضافات، عدد الليالي، العنوان أو أي تفاصيل أخرى',
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'جارٍ إرسال الطلب...' : 'إرسال الطلب'),
        ),
        const SizedBox(height: 10),
        const Text(
          'هذا طلب تجريبي محفوظ على الجهاز، وليس حجزاً أو عملية شراء مؤكدة بين أجهزة مختلفة.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
        ),
      ]),
    );
  }
}
