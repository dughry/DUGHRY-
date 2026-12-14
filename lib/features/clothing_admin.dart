part of dughry;

class _DughryClothingAdminPanel extends StatefulWidget {
  const _DughryClothingAdminPanel();

  @override
  State<_DughryClothingAdminPanel> createState() => _DughryClothingAdminPanelState();
}

class _DughryClothingAdminPanelState extends State<_DughryClothingAdminPanel> {
  final _search = TextEditingController();
  SupabaseClient get _client => dughryAdminSupabase;
  bool _loading = true;
  String? _error;
  String? _ordersError;
  String _statusFilter = 'الكل';
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _orders = [];
  final Set<String> _busyIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'إدارة الملابس تحتاج إلى تسجيل دخول إداري موثق.';
      });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; _ordersError = null; });
    try {
      final rows = await _client.from('registration_requests')
          .select('id,full_name,store_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,status,created_at,accepted_contract,contract_version,accepted_at')
          .eq('role', 'merchant')
          .eq('provider_type', 'clothingShopOwner')
          .order('created_at', ascending: false);
      final accounts = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
      final ids = accounts.map((row) => row['id']?.toString() ?? '').where((id) => id.isNotEmpty).toList();
      var orders = <Map<String, dynamic>>[];
      String? ordersError;
      if (ids.isNotEmpty) {
        try {
          final orderRows = await _client.from('customer_orders')
              .select('order_id,created_at,customer_full_name,customer_phone,address_text,governorate_ar,summary_text,total_amount,status_text,payment_status,commission_rate,commission_amount,assigned_provider_id,customer_paid_at,merchant_paid_at,delivery_status,customer_order_items(product_name,quantity,unit_price)')
              .inFilter('assigned_provider_id', ids)
              .order('created_at', ascending: false)
              .limit(200);
          orders = (orderRows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        } catch (error) {
          ordersError = 'تعذر تحميل طلبات الملابس: $error';
        }
      }
      if (!mounted) return;
      setState(() { _accounts = accounts; _orders = orders; _ordersError = ordersError; _loading = false; });
    } catch (error) {
      if (mounted) setState(() { _error = 'تعذر تحميل إدارة الملابس: $error'; _loading = false; });
    }
  }

  Future<void> _setAccountStatus(Map<String, dynamic> account, String next) async {
    final id = account['id']?.toString() ?? '';
    final current = account['status']?.toString() ?? '';
    if (id.isEmpty || _busyIds.contains(id)) return;
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) return;
    if (next == 'active' &&
        (account['accepted_contract'] != true ||
         (account['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
         account['accepted_at'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لا يمكن اعتماد المتجر قبل تسجيل موافقته على العقد وإصداره وتاريخه.')));
      return;
    }
    setState(() => _busyIds.add(id));
    try {
      final changed = await _client.from('registration_requests').update({'status': next})
          .eq('id', id).eq('role', 'merchant').eq('provider_type', 'clothingShopOwner')
          .eq('status', current).select('id');
      if ((changed as List).isEmpty) throw StateError('تغيرت حالة المتجر. حدّث القائمة وحاول مرة أخرى.');
      if (next == 'active') {
        final storeName = account['store_name']?.toString().trim() ?? '';
        if (storeName.isNotEmpty) {
          await _client.from('provider_directory').update({'display_name': storeName})
              .eq('provider_id', id).eq('category_key', 'clothing');
        }
      }
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث حالة المتجر: $error')));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _setProductStatus(String providerId, String productId, String status) async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) return;
    try {
      final changed = await _client.from('provider_catalog_items')
          .update({'status': status, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', productId).eq('provider_id', providerId).eq('category_key', 'clothing').select('id');
      if ((changed as List).isEmpty) throw StateError('لم يتم تحديث المنتج.');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث حالة المنتج.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث المنتج: $error')));
    }
  }

  Future<void> _showCatalog(Map<String, dynamic> account) async {
    final providerId = account['id']?.toString() ?? '';
    if (providerId.isEmpty) return;
    try {
      final rows = await _client.from('provider_catalog_items')
          .select('id,name,description,price,unit_label,image_url,status,created_at')
          .eq('provider_id', providerId).eq('category_key', 'clothing')
          .order('created_at', ascending: false);
      if (!mounted) return;
      final items = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, backgroundColor: DughryColors.beigeSurface,
        builder: (sheetContext) => SafeArea(child: FractionallySizedBox(heightFactor: 0.86,
          child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: Text('بضاعة متجر الملابس', style: TextStyle(
                  color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 16))),
                IconButton(onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close, color: DughryColors.inkText)),
              ]),
              Text(account['store_name']?.toString().trim().isNotEmpty == true
                  ? account['store_name'].toString()
                  : account['full_name']?.toString() ?? 'متجر ملابس',
                style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
              Text('عدد المنتجات: ${items.length}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
              const Divider(),
              Expanded(child: items.isEmpty
                ? const Center(child: Text('لم يضف المتجر منتجات حتى الآن.', style: TextStyle(color: DughryColors.inkText)))
                : ListView.builder(itemCount: items.length, itemBuilder: (_, index) {
                    final item = items[index];
                    final status = item['status']?.toString() ?? 'pending';
                    final price = (item['price'] as num?)?.toDouble() ?? 0;
                    return Card(color: Colors.white, child: ListTile(
                      dense: true,
                      leading: item['image_url']?.toString().isNotEmpty == true
                        ? ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(
                            item['image_url'].toString(), width: 46, height: 46, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(Icons.checkroom_rounded)))
                        : const Icon(Icons.checkroom_rounded),
                      title: Text(item['name']?.toString() ?? 'منتج ملابس',
                        style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
                      subtitle: Text('${price.toStringAsFixed(2)} ج.م • ${item['unit_label'] ?? 'للقطعة'} • $status',
                        style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) => _setProductStatus(providerId, item['id'].toString(), value),
                        itemBuilder: (_) => [
                          if (status != 'active') const PopupMenuItem(value: 'active', child: Text('إظهار المنتج')),
                          if (status == 'active') const PopupMenuItem(value: 'suspended', child: Text('إيقاف مؤقت')),
                          if (status != 'rejected') const PopupMenuItem(value: 'rejected', child: Text('رفض المنتج')),
                        ]),
                    ));
                  })),
            ],
          )),
        )),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحميل بضاعة المتجر: $error')));
    }
  }

  Widget _countCard(String label, int value) => Card(
    color: DughryColors.beigeSurface,
    child: Padding(padding: const EdgeInsets.all(9), child: Column(children: [
      Text(value.toString(), style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 18)),
      Text(label, style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
    ])),
  );

  Widget _moneyCard(String label, double value) => Card(
    color: DughryColors.beigeSurface,
    child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
      Text('${value.toStringAsFixed(2)} ج.م', style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
      Text(label, style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
    ])),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
    if (_error != null) return Column(children: [
      Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed)),
      TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
    ]);

    final query = _search.text.trim().toLowerCase();
    final filtered = _accounts.where((account) {
      final name = (account['full_name'] ?? '').toString().toLowerCase();
      final store = (account['store_name'] ?? '').toString().toLowerCase();
      final phone = (account['phone'] ?? '').toString().toLowerCase();
      final status = account['status']?.toString() ?? '';
      final statusOk = _statusFilter == 'الكل' ||
        (_statusFilter == 'نشط' && status == 'active') ||
        (_statusFilter == 'بانتظار المراجعة' && status == 'pendingAdmin') ||
        (_statusFilter == 'موقوف' && status == 'suspended') ||
        (_statusFilter == 'مرفوض' && status == 'rejected');
      return statusOk && (query.isEmpty || name.contains(query) || store.contains(query) || phone.contains(query));
    }).toList();
    final active = _accounts.where((a) => a['status'] == 'active').length;
    final pending = _accounts.where((a) => a['status'] == 'pendingAdmin').length;
    final suspended = _accounts.where((a) => a['status'] == 'suspended').length;
    final sales = _orders.fold<double>(0, (sum, row) => sum + ((row['total_amount'] as num?)?.toDouble() ?? 0));
    final commission = _orders.fold<double>(0, (sum, row) => sum + ((row['commission_amount'] as num?)?.toDouble() ?? 0));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _countCard('كل المتاجر', _accounts.length)),
        const SizedBox(width: 5),
        Expanded(child: _countCard('نشطة', active)),
        const SizedBox(width: 5),
        Expanded(child: _countCard('معلقة', pending)),
        const SizedBox(width: 5),
        Expanded(child: _countCard('موقوفة', suspended)),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _moneyCard('قيمة الطلبات', sales)),
        const SizedBox(width: 8),
        Expanded(child: _moneyCard('عمولة دوجري المسجلة', commission)),
      ]),
      if (_ordersError != null) Padding(padding: const EdgeInsets.only(top: 6),
        child: Text(_ordersError!, style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 10))),
      Row(children: [
        Expanded(child: Text('طلبات الملابس: ${_orders.length}', style: const TextStyle(
          color: DughryColors.inkText, fontWeight: FontWeight.w900))),
        TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث')),
      ]),
      ..._orders.take(30).map((order) {
        final items = (order['customer_order_items'] as List? ?? const [])
            .map((item) => Map<String, dynamic>.from(item as Map)).toList();
        final summary = items.map((item) => '${item['product_name'] ?? 'منتج'} × ${item['quantity'] ?? 1}').join('، ');
        return Card(color: DughryColors.beigeSurface, child: ListTile(
          title: Text('طلب ${order['order_id'] ?? '—'} • ${(order['total_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'} ج.م',
            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          subtitle: Text('العميل: ${order['customer_full_name'] ?? '—'} • ${order['customer_phone'] ?? '—'}\n'
            'الأصناف: ${summary.isEmpty ? order['summary_text'] ?? '—' : summary}\n'
            'الحالة: ${order['status_text'] ?? '—'} • الدفع: ${order['payment_status'] ?? '—'}\n'
            'عمولة دوجري: ${(order['commission_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'} ج.م',
            style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
          isThreeLine: true,
        ));
      }),
      const SizedBox(height: 10),
      Row(children: [
        const Expanded(child: Text('متاجر الملابس ومؤدو الخدمة', style: TextStyle(
          color: DughryColors.inkText, fontWeight: FontWeight.w900))),
        TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث')),
      ]),
      TextField(controller: _search, onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'بحث باسم المتجر أو مقدم الخدمة أو الهاتف', prefixIcon: Icon(Icons.search), isDense: true)),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        value: _statusFilter,
        decoration: const InputDecoration(labelText: 'حالة المتجر', isDense: true),
        items: const ['الكل','نشط','بانتظار المراجعة','موقوف','مرفوض']
          .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
        onChanged: (value) => setState(() => _statusFilter = value ?? 'الكل')),
      const SizedBox(height: 8),
      if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(12),
        child: Text('لا توجد متاجر ملابس مطابقة للبحث أو الفلاتر.', style: TextStyle(color: DughryColors.inkText))),
      ...filtered.map((account) {
        final id = account['id']?.toString() ?? '';
        final status = account['status']?.toString() ?? '';
        final busy = _busyIds.contains(id);
        final storeName = account['store_name']?.toString().trim().isNotEmpty == true
          ? account['store_name'].toString() : account['full_name']?.toString() ?? 'متجر ملابس';
        return Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(storeName, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
            Text('صاحب النشاط: ${account['full_name'] ?? '—'} • الهاتف: ${account['phone'] ?? '—'}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Text('المحافظة: ${account['governorate_ar'] ?? '—'} • العنوان: ${account['address_or_center'] ?? '—'}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Text('النشاط: ${account['secondary_detail'] ?? account['primary_detail'] ?? 'ملابس'} • الحالة: $status',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            if (busy) const LinearProgressIndicator(),
            Wrap(spacing: 6, children: [
              TextButton.icon(onPressed: busy ? null : () => _showCatalog(account),
                icon: const Icon(Icons.inventory_2_outlined), label: const Text('البضاعة')),
              if (status == 'pendingAdmin') ...[
                TextButton(onPressed: busy ? null : () => _setAccountStatus(account, 'rejected'), child: const Text('رفض')),
                FilledButton(onPressed: busy ? null : () => _setAccountStatus(account, 'active'), child: const Text('اعتماد')),
              ],
              if (status == 'active') TextButton(onPressed: busy ? null : () => _setAccountStatus(account, 'suspended'), child: const Text('إيقاف مؤقت')),
              if (status == 'suspended') FilledButton(onPressed: busy ? null : () => _setAccountStatus(account, 'active'), child: const Text('إعادة تفعيل')),
            ]),
          ]),
        ));
      }),
    ]);
  }
}
