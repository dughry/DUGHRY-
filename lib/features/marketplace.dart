part of dughry;

enum MarketListingStatus {
  pending('بانتظار مراجعة الإدارة'),
  approved('معروض للعملاء'),
  rejected('مرفوض'),
  suspended('مخفي من السوق'),
  sold('تم البيع — مخفي من السوق');

  final String labelAr;
  const MarketListingStatus(this.labelAr);
}

class DughryMarketListing {
  final String id;
  final String title;
  final String description;
  final String category;
  final String governorateAr;
  final double price;
  final String sellerName;
  final String sellerPhone;
  final String? imageUrl;
  final DateTime createdAt;
  final MarketListingStatus status;
  final String paymentStatus;
  final String? paymentProofPath;
  final double paymentFeeAmount;

  const DughryMarketListing({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.governorateAr,
    required this.price,
    required this.sellerName,
    required this.sellerPhone,
    this.imageUrl,
    required this.createdAt,
    required this.status,
    this.paymentStatus = 'pending',
    this.paymentProofPath,
    this.paymentFeeAmount = 10,
  });

  DughryMarketListing copyWith({MarketListingStatus? status}) =>
      DughryMarketListing(
        id: id,
        title: title,
        description: description,
        category: category,
        governorateAr: governorateAr,
        price: price,
        sellerName: sellerName,
        sellerPhone: sellerPhone,
        imageUrl: imageUrl,
        createdAt: createdAt,
        status: status ?? this.status,
        paymentStatus: paymentStatus,
        paymentProofPath: paymentProofPath,
        paymentFeeAmount: paymentFeeAmount,
      );

  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'description': description, 'category': category,
    'governorateAr': governorateAr, 'price': price, 'sellerName': sellerName,
    'sellerPhone': sellerPhone, 'imageUrl': imageUrl, 'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    'paymentStatus': paymentStatus,
    'paymentProofPath': paymentProofPath,
    'paymentFeeAmount': paymentFeeAmount,
  };

  factory DughryMarketListing.fromJson(Map<String, dynamic> json) =>
      DughryMarketListing(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String? ?? '',
        category: json['category'] as String? ?? 'عام',
        governorateAr: json['governorateAr'] as String? ?? '',
        price: (json['price'] as num).toDouble(),
        sellerName: json['sellerName'] as String? ?? '',
        sellerPhone: json['sellerPhone'] as String? ?? '',
        imageUrl: json['imageUrl'] as String?,
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        status: MarketListingStatus.values.firstWhere(
          (value) => value.name == json['status'],
          orElse: () => MarketListingStatus.pending,
        ),
        paymentStatus: json['paymentStatus'] as String? ?? 'pending',
        paymentProofPath: json['paymentProofPath'] as String?,
        paymentFeeAmount: (json['paymentFeeAmount'] as num?)?.toDouble() ?? 10,
      );
}

class DughryMarketplaceStore {
  static final List<DughryMarketListing> listings = [];

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = jsonDecode(prefs.getString('market_listings_v1') ?? '[]') as List<dynamic>;
      listings
        ..clear()
        ..addAll(raw.map((item) => DughryMarketListing.fromJson(
          Map<String, dynamic>.from(item as Map),
        )));
    } catch (_) {
      listings.clear();
    }

    try {
      final remote = await dughrySupabase
          .from('market_listings')
          .select('id,title,description,category,governorate_ar,price,seller_name,seller_phone,image_url,created_at,status')
          .eq('status', 'approved')
          .order('created_at', ascending: false);
      final approved = (remote as List).map((row) {
        final value = Map<String, dynamic>.from(row as Map);
        return DughryMarketListing(
          id: value['id'] as String,
          title: value['title'] as String,
          description: value['description'] as String? ?? '',
          category: value['category'] as String? ?? 'عام',
          governorateAr: value['governorate_ar'] as String? ?? '',
          price: (value['price'] as num).toDouble(),
          sellerName: value['seller_name'] as String? ?? '',
          sellerPhone: '',
          imageUrl: value['image_url'] as String?,
          createdAt: DateTime.tryParse(value['created_at'] as String? ?? '') ?? DateTime.now(),
          status: MarketListingStatus.approved,
        );
      }).toList();
      final localPending = listings.where((item) => item.status != MarketListingStatus.approved).toList();
      listings
        ..clear()
        ..addAll(localPending)
        ..addAll(approved.where((remoteItem) =>
            !localPending.any((localItem) => localItem.id == remoteItem.id)));
    } catch (_) {
      // Keep locally cached items available if the network is unavailable.
    }
  }

  static Future<void> refreshRemoteAdminListings() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final remote = await dughryAdminSupabase
        .from('market_listings')
        .select('id,title,description,category,governorate_ar,price,seller_name,seller_phone,image_url,created_at,status,payment_status,payment_proof_path,payment_fee_amount')
        .order('created_at', ascending: false);
    final remoteListings = (remote as List).map((row) {
      final value = Map<String, dynamic>.from(row as Map);
      return DughryMarketListing(
        id: value['id'] as String,
        title: value['title'] as String,
        description: value['description'] as String? ?? '',
        category: value['category'] as String? ?? 'عام',
        governorateAr: value['governorate_ar'] as String? ?? '',
        price: (value['price'] as num).toDouble(),
        sellerName: value['seller_name'] as String? ?? '',
        // لا نقرأ رقم الهاتف هنا؛ صلاحية القراءة العامة لا تسمح بكشفه.
        sellerPhone: value['seller_phone'] as String? ?? '',
        imageUrl: value['image_url'] as String?,
        createdAt: DateTime.tryParse(value['created_at'] as String? ?? '') ?? DateTime.now(),
        status: MarketListingStatus.values.firstWhere(
          (status) => status.name == (value['status'] as String? ?? 'pending'),
          orElse: () => MarketListingStatus.pending,
        ),
        paymentStatus: value['payment_status'] as String? ?? 'pending',
        paymentProofPath: value['payment_proof_path'] as String?,
        paymentFeeAmount: (value['payment_fee_amount'] as num?)?.toDouble() ?? 10,
      );
    }).toList();
    final remoteIds = remoteListings.map((item) => item.id).toSet();
    listings.removeWhere((item) => remoteIds.contains(item.id));
    listings.addAll(remoteListings);
    listings.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    await _persist();
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('market_listings_v1',
      jsonEncode(listings.map((item) => item.toJson()).toList()));
  }

  static Future<void> submit({
    required String title,
    required String description,
    required String category,
    required String governorateAr,
    required double price,
    required String sellerName,
    required String sellerPhone,
    String? imagePath,
    required String paymentProofImagePath,
  }) async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || user.appMetadata['role'] == 'admin') {
      throw StateError('أنشئ حسابك أولاً قبل إضافة إعلان للسوق.');
    }
    final listingId = 'MKT-${DateTime.now().microsecondsSinceEpoch}';
    String? imageUrl;
    final proofExtension = paymentProofImagePath.toLowerCase().split('.').last;
    final proofMimeType = proofExtension == 'png' ? 'image/png' : (proofExtension == 'webp' ? 'image/webp' : 'image/jpeg');
    final proofPath = '${user.id}/$listingId-proof.$proofExtension';
    final proofBytes = await File(paymentProofImagePath).readAsBytes();
    await dughrySupabase.storage.from('market-payment-proofs').uploadBinary(
      proofPath, proofBytes, fileOptions: FileOptions(contentType: proofMimeType),
    );
    if (imagePath != null && imagePath.isNotEmpty) {
      final extension = imagePath.toLowerCase().split('.').last;
      final mimeType = extension == 'png' ? 'image/png' : (extension == 'webp' ? 'image/webp' : 'image/jpeg');
      final objectPath = '${user.id}/$listingId.$extension';
      final bytes = await File(imagePath).readAsBytes();
      await dughrySupabase.storage.from('market-listings').uploadBinary(
        objectPath, bytes, fileOptions: FileOptions(contentType: mimeType),
      );
      imageUrl = dughrySupabase.storage.from('market-listings').getPublicUrl(objectPath);
    }
    await dughrySupabase.from('market_listings').insert({
      'id': listingId,
      'owner_user_id': user.id,
      'title': title,
      'description': description,
      'category': category,
      'governorate_ar': governorateAr,
      'price': price,
      'seller_name': sellerName,
      'seller_phone': sellerPhone,
      'image_url': imageUrl,
      'status': 'pending',
      'payment_fee_amount': 10,
      'payment_status': 'pending',
      'payment_proof_path': proofPath,
    });
    listings.insert(0, DughryMarketListing(
      id: listingId,
      title: title,
      description: description,
      category: category,
      governorateAr: governorateAr,
      price: price,
      sellerName: sellerName,
      sellerPhone: sellerPhone,
      imageUrl: imageUrl,
      createdAt: DateTime.now(),
      status: MarketListingStatus.pending,
      paymentStatus: 'pending',
      paymentProofPath: proofPath,
      paymentFeeAmount: 10,
    ));
    await _persist();
  }

  static Future<void> setStatus(String id, MarketListingStatus status) async {
    if (DughryPortalStore.isAdminPreviewSession) {
      final index = listings.indexWhere((item) => item.id == id);
      if (index >= 0) {
        listings[index] = listings[index].copyWith(status: status);
        await _persist();
      }
      return;
    }
    if (!DughryPortalStore.isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final updatePayload = <String, dynamic>{'status': status.name};
    if (status == MarketListingStatus.approved) {
      updatePayload.addAll({'payment_status': 'verified', 'payment_reviewed_at': DateTime.now().toUtc().toIso8601String()});
    } else if (status == MarketListingStatus.rejected) {
      updatePayload.addAll({'payment_status': 'rejected', 'payment_reviewed_at': DateTime.now().toUtc().toIso8601String()});
    }
    final updated = await dughryAdminSupabase
        .from('market_listings')
        .update(updatePayload)
        .eq('id', id)
        .select('id');
    if ((updated as List).isEmpty) {
      throw StateError('لم يتم تحديث الإعلان على الخادم.');
    }
    final index = listings.indexWhere((item) => item.id == id);
    if (index >= 0) {
      listings[index] = listings[index].copyWith(status: status);
      await _persist();
    }
  }

  static Future<String?> paymentProofSignedUrl(String? path) async {
    if (path == null || path.isEmpty || !DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) return null;
    return dughryAdminSupabase.storage.from('market-payment-proofs').createSignedUrl(path, 300);
  }

  static Future<void> delete(String id) async {
    // Keep the listing history; removal from the public market is a status change.
    await setStatus(id, MarketListingStatus.suspended);
  }
}

class DughryMarketplaceTabView extends StatefulWidget {
  const DughryMarketplaceTabView({super.key});

  @override
  State<DughryMarketplaceTabView> createState() => _DughryMarketplaceTabViewState();
}

class _DughryMarketplaceTabViewState extends State<DughryMarketplaceTabView> {
  Future<void> _showListingForm() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final category = TextEditingController(text: 'عام');
    final price = TextEditingController();
    final seller = TextEditingController();
    final phone = TextEditingController();
    XFile? pickedImage;
    XFile? pickedPaymentProof;
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('أضف إعلانك للسوق المفتوح',
          style: TextStyle(color: DughryColors.inkText)),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: StatefulBuilder(builder: (dialogContext, setFormState) => Column(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
                  if (file != null) setFormState(() => pickedImage = file);
                },
                icon: const Icon(Icons.add_photo_alternate_rounded),
                label: Text(pickedImage == null ? 'إضافة صورة للسلعة (اختياري)' : 'تم اختيار صورة • تغيير الصورة'),
              ),
              if (pickedImage != null) Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(pickedImage!.path), height: 120, fit: BoxFit.cover)),
              ),
              const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('رسوم الإعلان التجريبية: 10 جنيهات. حوّل المبلغ إلى محفظة 01142722493 ثم أرفق صورة التحويل. لن يظهر الإعلان قبل مراجعة الإدارة.', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w700))),
              OutlinedButton.icon(
                onPressed: () async {
                  final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
                  if (file != null) setFormState(() => pickedPaymentProof = file);
                },
                icon: const Icon(Icons.receipt_long_rounded),
                label: Text(pickedPaymentProof == null ? 'إرفاق صورة إثبات التحويل (إجباري)' : 'تم اختيار إثبات التحويل • تغيير'),
              ),
              if (pickedPaymentProof != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('تم إرفاق صورة الإثبات: ${pickedPaymentProof!.name}', style: const TextStyle(color: DughryColors.inkText))),
              _field(title, 'اسم السلعة أو الإعلان', requiredField: true),
              _field(description, 'الوصف والتفاصيل', maxLines: 3),
              _field(category, 'التصنيف'),
              _field(price, 'السعر بالجنيه', numeric: true, requiredField: true),
              _field(seller, 'اسم صاحب الإعلان', requiredField: true),
              _field(phone, 'رقم الهاتف', numeric: true, requiredField: true),
            ])),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              if (pickedPaymentProof == null) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('أرفق صورة إثبات التحويل أولاً.')));
                return;
              }
              Navigator.pop(dialogContext, true);
            }
          }, child: const Text('إرسال للمراجعة')),
        ],
      ),
    );
    if (saved == true) {
      try {
        await DughryMarketplaceStore.submit(
          title: title.text.trim(),
          description: description.text.trim(),
          category: category.text.trim().isEmpty ? 'عام' : category.text.trim(),
          governorateAr: DughryLocationStore.currentGovernorate.nameAr,
          price: double.parse(price.text.trim()),
          sellerName: seller.text.trim(),
          sellerPhone: phone.text.trim(),
          imagePath: pickedImage?.path,
          paymentProofImagePath: pickedPaymentProof!.path,
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('تعذر إرسال الإعلان إلى خادم دوجري. تحقق من الاتصال وحاول مرة أخرى.'),
          ));
        }
        title.dispose(); description.dispose(); category.dispose();
        price.dispose(); seller.dispose(); phone.dispose();
        return;
      }
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تم استلام إعلانك. سيظهر بعد موافقة الإدارة.'),
        ));
      }
    }
    title.dispose(); description.dispose(); category.dispose();
    price.dispose(); seller.dispose(); phone.dispose();
  }

  Widget _field(TextEditingController controller, String label, {
    bool numeric = false, bool requiredField = false, int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: numeric ? TextInputType.number : TextInputType.text,
      style: const TextStyle(color: DughryColors.inkText),
      decoration: InputDecoration(labelText: label),
      validator: requiredField
          ? (value) {
              if (value == null || value.trim().isEmpty) return 'هذا الحقل مطلوب';
              if (numeric && (double.tryParse(value.trim()) == null ||
                  double.parse(value.trim()) <= 0)) return 'أدخل رقماً صحيحاً أكبر من صفر';
              return null;
            }
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final visible = DughryMarketplaceStore.listings
        .where((item) => item.status == MarketListingStatus.approved &&
            item.governorateAr == DughryLocationStore.currentGovernorate.nameAr)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: DughryColors.beigeSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: DughryColors.goldPrimary),
          ),
          child: Column(children: [
            const Icon(Icons.storefront_rounded, color: DughryColors.goldBright, size: 42),
            const SizedBox(height: 8),
            const Text('سوق دوجري المفتوح',
              style: TextStyle(color: DughryColors.inkText,
                fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('رسوم الإعلان التجريبية 10 جنيهات. أرفق إثبات التحويل، ثم يظهر إعلانك بعد مراجعة الإدارة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: DughryColors.inkText, fontSize: 12)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: _showListingForm,
              icon: const Icon(Icons.add),
              label: const Text('إضافة إعلان • 10 جنيهات'),
            )),
          ]),
        ),
        const SizedBox(height: 14),
        const Text('الإعلانات المعتمدة في منطقتك',
          style: TextStyle(color: DughryColors.inkText,
            fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 8),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text('لا توجد إعلانات معتمدة في منطقتك حالياً.',
              textAlign: TextAlign.center,
              style: TextStyle(color: DughryColors.inkText)),
          ),
        ...visible.map((item) => Card(
          color: DughryColors.beigeSurface,
          child: ListTile(
            leading: item.imageUrl == null || item.imageUrl!.isEmpty
                ? const CircleAvatar(child: Icon(Icons.sell_outlined))
                : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(item.imageUrl!, width: 54, height: 54, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const CircleAvatar(child: Icon(Icons.sell_outlined))),),
            title: Text(item.title, style: const TextStyle(color: DughryColors.inkText)),
            subtitle: Text('${item.description}\n${item.sellerName} • ${item.sellerPhone}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
            isThreeLine: true,
            onTap: () async {
              await DughryAppStateStore.addToCart(DughryCatalogProduct(
                id: item.id, nameAr: item.title, categoryId: 'open_market',
                categoryTitleAr: 'سوق دوجري المفتوح', governorateAr: item.governorateAr,
                price: item.price, unitLabel: 'للقطعة', icon: Icons.storefront_rounded,
                badge: 'إعلان سوق معتمد',
              ));
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت إضافة السلعة إلى السلة')));
            },
            trailing: Text('${item.price.toStringAsFixed(0)} ج.م',
              style: const TextStyle(color: DughryColors.goldBright,
                fontWeight: FontWeight.w900)),
          ),
        )),
      ],
    );
  }
}
