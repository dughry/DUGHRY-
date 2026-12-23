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
  final String? imageUrl2;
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
    this.imageUrl2,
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
        imageUrl2: imageUrl2,
        createdAt: createdAt,
        status: status ?? this.status,
        paymentStatus: paymentStatus,
        paymentProofPath: paymentProofPath,
        paymentFeeAmount: paymentFeeAmount,
      );

  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'description': description, 'category': category,
    'governorateAr': governorateAr, 'price': price, 'sellerName': sellerName,
    'sellerPhone': sellerPhone, 'imageUrl': imageUrl, 'imageUrl2': imageUrl2, 'createdAt': createdAt.toIso8601String(),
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
        imageUrl2: json['imageUrl2'] as String?,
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
          .select('id,title,description,category,governorate_ar,price,seller_name,seller_phone,image_url,image_url_2,created_at,status,payment_status,payment_fee_amount')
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
          imageUrl2: value['image_url_2'] as String?,
          createdAt: DateTime.tryParse(value['created_at'] as String? ?? '') ?? DateTime.now(),
          status: MarketListingStatus.approved,
          paymentStatus: value['payment_status'] as String? ?? 'pending',
          paymentFeeAmount: (value['payment_fee_amount'] as num?)?.toDouble() ?? 10,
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
        .select('id,title,description,category,governorate_ar,price,seller_name,seller_phone,image_url,image_url_2,created_at,status,payment_status,payment_proof_path,payment_fee_amount')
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
        imageUrl2: value['image_url_2'] as String?,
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
    String? imagePath2,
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
    String? imageUrl2;
    if (imagePath2 != null && imagePath2.isNotEmpty) {
      final extension2 = imagePath2.toLowerCase().split('.').last;
      final mimeType2 = extension2 == 'png' ? 'image/png' : (extension2 == 'webp' ? 'image/webp' : 'image/jpeg');
      final objectPath2 = '${user.id}/$listingId-2.$extension2';
      final bytes2 = await File(imagePath2).readAsBytes();
      await dughrySupabase.storage.from('market-listings').uploadBinary(objectPath2, bytes2, fileOptions: FileOptions(contentType: mimeType2));
      imageUrl2 = dughrySupabase.storage.from('market-listings').getPublicUrl(objectPath2);
    }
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
      'image_url_2': imageUrl2,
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
      imageUrl2: imageUrl2,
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
      updatePayload.addAll({'payment_status': 'verified', 'payment_reviewed_at': DateTime.now().toUtc().toIso8601String(), 'payment_reviewed_by': dughryAdminSupabase.auth.currentUser?.id});
    } else if (status == MarketListingStatus.rejected) {
      updatePayload.addAll({'payment_status': 'rejected', 'payment_reviewed_at': DateTime.now().toUtc().toIso8601String(), 'payment_reviewed_by': dughryAdminSupabase.auth.currentUser?.id});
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
  List<Map<String, dynamic>> _myRequests = [];
  Set<String> _myListingIds = {};
  bool _loadingRequests = false;

  @override
  void initState() {
    super.initState();
    _refreshMyRequests();
    _refreshMyListingIds();
  }

  Future<void> _refreshMyListingIds() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _myListingIds = {});
      return;
    }
    try {
      final rows = await dughrySupabase
          .from('market_listings')
          .select('id')
          .eq('owner_user_id', user.id)
          .eq('status', 'approved');
      if (mounted) {
        setState(() => _myListingIds = (rows as List)
            .map((row) => (row as Map)['id'].toString()).toSet());
      }
    } catch (_) {
      // Keep the market usable if ownership lookup is temporarily unavailable.
    }
  }

  Future<void> _openListingDetails(DughryMarketListing item) async {
    final isMine = _myListingIds.contains(item.id);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _MarketplaceListingDetailsPage(
        item: item,
        isMine: isMine,
        onBuy: isMine ? null : () {
          Navigator.of(context).pop();
          _requestPurchase(item);
        },
        onReport: isMine ? null : () {
          Navigator.of(context).pop();
          _reportListing(item);
        },
      ),
    ));
  }

  Future<void> _refreshMyRequests() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _myRequests = []);
      return;
    }
    if (mounted) setState(() => _loadingRequests = true);
    try {
      final rows = await dughrySupabase
          .from('marketplace_purchase_requests')
          .select('id,listing_id,buyer_user_id,seller_user_id,status,created_at,buyer_confirmed_at,seller_confirmed_at,market_listings(title,price)')
          .or('buyer_user_id.eq.${user.id},seller_user_id.eq.${user.id}')
          .order('created_at', ascending: false);
      if (mounted) setState(() => _myRequests = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تعذر تحميل طلبات السوق المفتوح. حاول تحديث القائمة.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _loadingRequests = false);
    }
  }

  Future<void> _requestPurchase(DughryMarketListing item) async {
    try {
      final user = dughrySupabase.auth.currentUser;
      if (user == null) throw StateError('سجل الدخول أولاً حتى نرسل طلب الشراء باسمك.');
      await dughrySupabase.rpc('marketplace_create_purchase_request',
          params: {'p_listing_id': item.id});
      await _refreshMyRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم إرسال طلب الشراء للبائع. ستصلك رسالة عند الرد.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إرسال الطلب: $error')),
      );
    }
  }

  Future<void> _reportListing(DughryMarketListing item) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('الإبلاغ عن الإعلان', style: TextStyle(color: DughryColors.inkText)),
        content: TextField(
          controller: controller,
          maxLength: 120,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'اكتب سبب البلاغ'),
          style: const TextStyle(color: DughryColors.inkText),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إلغاء')),
          FilledButton(onPressed: () {
            final value = controller.text.trim();
            if (value.length >= 3) Navigator.pop(dialogContext, value);
          }, child: const Text('إرسال البلاغ')),
        ],
      ),
    );
    controller.dispose();
    if (reason == null) return;
    try {
      final user = dughrySupabase.auth.currentUser;
      if (user == null) throw StateError('سجل الدخول أولاً لإرسال البلاغ.');
      await dughrySupabase.from('marketplace_reports').insert({
        'listing_id': item.id,
        'reporter_user_id': user.id,
        'reason': reason,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم إرسال البلاغ للإدارة لمراجعته.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر إرسال البلاغ: $error')),
      );
    }
  }

  Future<void> _respondToPurchase(String requestId, bool accept) async {
    try {
      await dughrySupabase.rpc('marketplace_respond_purchase_request',
          params: {'p_request_id': requestId, 'p_accept': accept});
      await _refreshMyRequests();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ رد البائع: $error')),
      );
    }
  }

  Future<void> _confirmPurchase(String requestId) async {
    try {
      final result = await dughrySupabase.rpc(
          'marketplace_confirm_purchase_completion',
          params: {'p_request_id': requestId});
      await _refreshMyRequests();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result == 'completed'
            ? 'أكد الطرفان إتمام البيع. تم إخفاء الإعلان من السوق.'
            : 'تم تسجيل تأكيدك، وننتظر تأكيد الطرف الآخر.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تسجيل التأكيد: $error')),
      );
    }
  }

  Future<void> _openMarketplaceChat(Map<String, dynamic> request) async {
    final requestId = request['id']?.toString() ?? '';
    final user = dughrySupabase.auth.currentUser;
    if (requestId.isEmpty || user == null) return;
    final controller = TextEditingController();
    List<Map<String, dynamic>> messages = [];
    Future<void> loadMessages() async {
      final rows = await dughrySupabase.from('marketplace_messages')
          .select('id,sender_user_id,body,created_at')
          .eq('request_id', requestId).order('created_at');
      messages = (rows as List).map((row) =>
          Map<String, dynamic>.from(row as Map)).toList();
    }
    try {
      await loadMessages();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            backgroundColor: DughryColors.beigeSurface,
            title: const Text('محادثة البائع والمشتري',
                style: TextStyle(color: DughryColors.inkText)),
            content: SizedBox(
              width: double.maxFinite,
              height: 360,
              child: Column(children: [
                Expanded(child: ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (_, index) {
                    final message = messages[index];
                    final mine = message['sender_user_id'] == user.id;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: mine ? DughryColors.beigeRaised : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(message['body']?.toString() ?? '',
                            style: const TextStyle(color: DughryColors.inkText)),
                      ),
                    );
                  },
                )),
                Row(children: [
                  Expanded(child: TextField(controller: controller,
                    maxLength: 3000, decoration: const InputDecoration(
                      hintText: 'اكتب رسالتك', counterText: ''))),
                  IconButton(icon: const Icon(Icons.send_rounded),
                    onPressed: () async {
                      final body = controller.text.trim();
                      if (body.isEmpty) return;
                      try {
                        await dughrySupabase.from('marketplace_messages').insert({
                          'request_id': requestId, 'sender_user_id': user.id, 'body': body,
                        });
                        controller.clear();
                        await loadMessages();
                        setDialogState(() {});
                      } catch (error) {
                        if (dialogContext.mounted) ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('تعذر إرسال الرسالة: $error')));
                      }
                    }),
                ]),
              ]),
            ),
            actions: [
              TextButton(onPressed: () async {
                await loadMessages();
                setDialogState(() {});
              }, child: const Text('تحديث')),
              TextButton(onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('إغلاق')),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح المحادثة: $error')),
      );
    } finally {
      controller.dispose();
    }
  }

  Widget _myMarketplaceRequests() {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Text('طلبات البيع والشراء الخاصة بي',
            style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
        IconButton(onPressed: _loadingRequests ? null : _refreshMyRequests,
            icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright)),
      ]),
      if (_loadingRequests && _myRequests.isEmpty)
        const Center(child: CircularProgressIndicator()),
      if (!_loadingRequests && _myRequests.isEmpty)
        const Padding(padding: EdgeInsets.all(8), child: Text(
          'لا توجد طلبات شراء أو بيع حتى الآن.',
          style: TextStyle(color: DughryColors.inkText))),
      ..._myRequests.map((request) {
        final buyer = request['buyer_user_id'] == user.id;
        final status = request['status']?.toString() ?? 'pending';
        final listing = request['market_listings'] is Map
            ? Map<String, dynamic>.from(request['market_listings'] as Map) : <String, dynamic>{};
        final title = listing['title']?.toString() ?? 'إعلان السوق';
        final requestId = request['id']?.toString() ?? '';
        final buyerConfirmed = request['buyer_confirmed_at'] != null;
        final sellerConfirmed = request['seller_confirmed_at'] != null;
        return Card(
          color: DughryColors.beigeSurface,
          child: Padding(padding: const EdgeInsets.all(10), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              Text(buyer ? 'أنت المشتري' : 'أنت صاحب الإعلان',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
              Text('الحالة: ${status == 'pending' ? 'بانتظار رد البائع' : status == 'accepted' ? 'تم القبول' : status == 'rejected' ? 'مرفوض' : status == 'completed' ? 'تم البيع' : status}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
              if (status == 'accepted') Text(
                'تأكيد المشتري: ${buyerConfirmed ? 'تم' : 'بانتظار'} • تأكيد البائع: ${sellerConfirmed ? 'تم' : 'بانتظار'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Wrap(spacing: 6, children: [
                if (!buyer && status == 'pending') ...[
                  TextButton(onPressed: () => _respondToPurchase(requestId, false),
                      child: const Text('رفض الطلب')),
                  FilledButton(onPressed: () => _respondToPurchase(requestId, true),
                      child: const Text('قبول الطلب')),
                ],
                if (status == 'pending' || status == 'accepted' || status == 'completed')
                  OutlinedButton(
                    onPressed: () => _openMarketplaceChat(request),
                    child: const Text('محادثة صاحب الإعلان'),
                  ),
                if (status == 'accepted')
                  TextButton(
                    onPressed: (buyer ? buyerConfirmed : sellerConfirmed)
                        ? null
                        : () => _confirmPurchase(requestId),
                    child: const Text('تأكيد إتمام البيع'),
                  ),
              ]),
            ],
          )),
        );
      }),
    ]);
  }
  Future<void> _showListingForm() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final category = TextEditingController(text: 'عام');
    final price = TextEditingController();
    final seller = TextEditingController();
    final phone = TextEditingController();
    XFile? pickedImage;
    XFile? pickedImage2;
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
                label: Text(pickedImage == null ? 'إضافة صورة للسلعة (مطلوبة)' : 'تم اختيار الصورة الأولى • تغيير الصورة'),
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
              OutlinedButton.icon(
                onPressed: () async {
                  final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1600);
                  if (file != null) setFormState(() => pickedImage2 = file);
                },
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(pickedImage2 == null ? 'إضافة صورة ثانية (اختياري)' : 'تم اختيار الصورة الثانية • تغيير'),
              ),
              if (pickedImage2 != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.file(File(pickedImage2!.path), height: 90, fit: BoxFit.cover))),
              _field(title, 'اسم السلعة أو الإعلان', requiredField: true),
              _field(description, 'الوصف والتفاصيل', maxLines: 3, requiredField: true),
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
              if (pickedImage == null) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(const SnackBar(content: Text('أضف صورة واحدة على الأقل للسلعة.')));
                return;
              }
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
          imagePath2: pickedImage2?.path,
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
        _myMarketplaceRequests(),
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
        ...visible.map((item) {
          final isMine = _myListingIds.contains(item.id);
          return Card(
            color: DughryColors.beigeSurface,
            child: ListTile(
              minLeadingWidth: 88,
              leading: Row(mainAxisSize: MainAxisSize.min, children: [
                if (item.imageUrl != null && item.imageUrl!.isNotEmpty)
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(item.imageUrl!, width: 54, height: 54, fit: BoxFit.cover))
                else
                  const CircleAvatar(child: Icon(Icons.sell_outlined)),
                if (item.imageUrl2 != null && item.imageUrl2!.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(item.imageUrl2!, width: 30, height: 54, fit: BoxFit.cover)),
                ],
              ]),
              title: Text(item.title, style: const TextStyle(color: DughryColors.inkText)),
              subtitle: Text('${item.description}\n${item.sellerName}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
              isThreeLine: true,
              onTap: () => _openListingDetails(item),
              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${item.price.toStringAsFixed(0)} ج.م',
                  style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
                if (isMine)
                  const Text('إعلانك', style: TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900))
                else
                  const Text('عرض التفاصيل', style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
              ]),
            ),
          );
        }),
      ],
    );
  }
}
 
class _MarketplaceListingDetailsPage extends StatelessWidget {
  final DughryMarketListing item;
  final bool isMine;
  final VoidCallback? onBuy;
  final VoidCallback? onReport;

  const _MarketplaceListingDetailsPage({
    required this.item,
    required this.isMine,
    required this.onBuy,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final images = <String>[
      if (item.imageUrl != null && item.imageUrl!.isNotEmpty) item.imageUrl!,
      if (item.imageUrl2 != null && item.imageUrl2!.isNotEmpty) item.imageUrl2!,
    ];
    return Scaffold(
      backgroundColor: DughryColors.beigeSurface,
      appBar: AppBar(
        title: const Text('تفاصيل الإعلان'),
        backgroundColor: DughryColors.beigeSurface,
        foregroundColor: DughryColors.inkText,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          if (images.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 1,
                child: images.length == 1
                    ? Image.network(images.first, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.broken_image_outlined, size: 56)))
                    : PageView.builder(
                        itemCount: images.length,
                        itemBuilder: (_, index) => Image.network(
                          images[index],
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(Icons.broken_image_outlined, size: 56)),
                        ),
                      ),
              ),
            )
          else
            const AspectRatio(
              aspectRatio: 1,
              child: Center(child: Icon(Icons.sell_outlined, size: 64)),
            ),
          if (images.length > 1)
            const Padding(
              padding: EdgeInsets.only(top: 7),
              child: Text('اسحب لمشاهدة الصورة الأخرى',
                textAlign: TextAlign.center,
                style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
            ),
          const SizedBox(height: 16),
          Text(item.title,
            style: const TextStyle(color: DughryColors.inkText,
              fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('${item.price.toStringAsFixed(0)} جنيه',
            style: const TextStyle(color: DughryColors.goldBright,
              fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          if (isMine)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.beigeRaised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: DughryColors.goldPrimary),
              ),
              child: const Text('ده إعلانك — لا يمكنك طلب شراء إعلانك بنفس الحساب.',
                style: TextStyle(color: DughryColors.inkText,
                  fontWeight: FontWeight.w800)),
            ),
          if (isMine)
            Text('رسوم الإعلان: ${item.paymentFeeAmount.toStringAsFixed(0)} جنيه • ${item.paymentStatus == 'verified' ? 'تم السداد واعتماده' : 'بانتظار مراجعة السداد'}',
              style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Text(item.description,
            style: const TextStyle(color: DughryColors.inkText, fontSize: 15)),
          const SizedBox(height: 12),
          Text('التصنيف: ${item.category}',
            style: const TextStyle(color: DughryColors.inkText)),
          Text('المحافظة: ${item.governorateAr}',
            style: const TextStyle(color: DughryColors.inkText)),
          Text('صاحب الإعلان: ${item.sellerName}',
            style: const TextStyle(color: DughryColors.inkText)),
          const SizedBox(height: 22),
          if (!isMine && onBuy != null)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onBuy,
                icon: const Icon(Icons.shopping_cart_checkout_rounded),
                label: const Text('طلب شراء'),
              ),
            ),
          if (!isMine && onReport != null)
            TextButton.icon(
              onPressed: onReport,
              icon: const Icon(Icons.flag_outlined),
              label: const Text('إبلاغ عن الإعلان'),
            ),
        ],
      ),
    );
  }
}

