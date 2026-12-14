part of dughry;

class _DughryElectricalAppliancesAdminPanel extends StatefulWidget {
  const _DughryElectricalAppliancesAdminPanel();

  @override
  State<_DughryElectricalAppliancesAdminPanel> createState() => _DughryElectricalAppliancesAdminPanelState();
}

class _DughryElectricalAppliancesAdminPanelState extends State<_DughryElectricalAppliancesAdminPanel> {
  final _search = TextEditingController();
  SupabaseClient get _client => dughryAdminSupabase;
  bool _loading = true;
  String? _error;
  String? _ordersError;
  String _statusFilter = 'الكل';
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _ledger = [];
  List<Map<String, dynamic>> _closings = [];
  Set<String> _electrical_appliancesProviderIds = {};
  bool _electrical_appliancesCommissionEnabled = false;
  double _electrical_appliancesDefaultRate = 0;
  Map<String, Map<String, dynamic>> _electrical_appliancesProviderCommissionRates = {};
  String? _financeError;
  bool _closing = false;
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
        _error = 'إدارة الأجهزة الكهربائية تحتاج إلى تسجيل دخول إداري موثق.';
      });
      return;
    }
    if (mounted) setState(() {
      _loading = true; _error = null; _ordersError = null; _financeError = null;
    });
    try {
      // Active electrical_appliances providers are identified by provider_directory.category_key.
      // Pending applications have no directory row yet, so include their explicit type.
      final directoryRows = await _client.from('provider_directory')
          .select('provider_id').eq('category_key', 'electrical_appliances');
      final directoryIds = (directoryRows as List)
          .map((row) => (row as Map)['provider_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet();
      final typedRows = await _client.from('registration_requests')
          .select('id,role,provider_type,full_name,store_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,status,created_at,accepted_contract,contract_version,accepted_at,accepted_contract_text,profile_image_path,business_image_path')
          .eq('role', 'merchant').eq('provider_type', 'electricalApplianceShopOwner')
          .order('created_at', ascending: false);
      final legacyRows = directoryIds.isEmpty ? <dynamic>[] :
          await _client.from('registration_requests')
              .select('id,role,provider_type,full_name,store_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,status,created_at,accepted_contract,contract_version,accepted_at,accepted_contract_text,profile_image_path,business_image_path')
              .eq('role', 'merchant').inFilter('id', directoryIds.toList())
              .order('created_at', ascending: false);
      final byId = <String, Map<String, dynamic>>{};
      for (final row in legacyRows as List) {
        final account = Map<String, dynamic>.from(row as Map);
        byId[account['id'].toString()] = account;
      }
      for (final row in typedRows as List) {
        final account = Map<String, dynamic>.from(row as Map);
        byId[account['id'].toString()] = account;
      }
      final accounts = byId.values.toList()
        ..sort((a, b) => (b['created_at']?.toString() ?? '').compareTo(a['created_at']?.toString() ?? ''));
      final ids = <String>{
        ...directoryIds,
        ...accounts.map((row) => row['id']?.toString() ?? '').where((id) => id.isNotEmpty),
      }.toList();
      final electrical_appliancesSettings = await _client.from('electrical_appliances_commission_settings')
          .select('commission_enabled,commission_rate')
          .eq('singleton', true).maybeSingle();
      var electrical_appliancesProviderRates = <String, Map<String, dynamic>>{};
      if (ids.isNotEmpty) {
        final rateRows = await _client.from('electrical_appliances_provider_commission_rates')
            .select('provider_id,commission_enabled,commission_rate')
            .inFilter('provider_id', ids);
        electrical_appliancesProviderRates = {
          for (final row in rateRows as List)
            (row as Map)['provider_id'].toString(): Map<String, dynamic>.from(row as Map),
        };
      }
      var orders = <Map<String, dynamic>>[];
      var ledger = <Map<String, dynamic>>[];
      var closings = <Map<String, dynamic>>[];
      String? ordersError;
      String? financeError;
      if (ids.isNotEmpty) {
        try {
          final orderRows = await _client.from('customer_orders')
              .select('order_id,created_at,customer_full_name,customer_phone,address_text,governorate_ar,summary_text,total_amount,status_text,admin_approval_status,provider_confirmation_status,preparation_status,payment_status,payment_method,commission_rate,commission_amount,assigned_provider_id,customer_paid_at,merchant_paid_at,customer_received_at,delivery_status,customer_order_items(product_name,quantity,unit_price)')
              .inFilter('assigned_provider_id', ids)
              .order('created_at', ascending: false).limit(300);
          orders = (orderRows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        } catch (error) {
          ordersError = 'تعذر تحميل طلبات الأجهزة الكهربائية: $error';
        }
        try {
          final ledgerRows = await _client.from('provider_financial_ledger')
              .select('order_id,provider_id,provider_name,service_summary,governorate_ar,service_value,dughry_rate,dughry_amount,completed_at,customer_full_name,items_snapshot')
              .inFilter('provider_id', ids).order('completed_at', ascending: false).limit(300);
          ledger = (ledgerRows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
          final closingRows = await _client.from('provider_financial_closings')
              .select('id,period_type,period_start,period_end,provider_id,provider_name,completed_orders,service_value_total,dughry_commission_total,confirmed_paid_orders,confirmed_paid_dughry_commission_total,unpaid_orders,unpaid_dughry_commission_total,closed_at')
              .inFilter('provider_id', ids).order('closed_at', ascending: false).limit(100);
          closings = (closingRows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        } catch (error) {
          financeError = 'تعذر تحميل سجل الأجهزة الكهربائية المالي: $error';
        }
      }
      if (!mounted) return;
      setState(() {
        _accounts = accounts; _electrical_appliancesProviderIds = ids.toSet();
        _orders = orders; _ledger = ledger; _closings = closings;
        _electrical_appliancesCommissionEnabled = electrical_appliancesSettings?['commission_enabled'] == true;
        _electrical_appliancesDefaultRate = (electrical_appliancesSettings?['commission_rate'] as num?)?.toDouble() ?? 0;
        _electrical_appliancesProviderCommissionRates = electrical_appliancesProviderRates;
        _ordersError = ordersError; _financeError = financeError; _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _error = 'تعذر تحميل إدارة الأجهزة الكهربائية: $error'; _loading = false; });
    }
  }


  Future<void> _editElectricalAppliancesDepartmentCommission() async {
    final controller = TextEditingController(text: _electrical_appliancesDefaultRate.toStringAsFixed(2));
    var enabled = _electrical_appliancesCommissionEnabled;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) =>
        AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: const Text('إعدادات عمولة إدارة الأجهزة الكهربائية',
              style: TextStyle(color: DughryColors.inkText)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل عمولة الأجهزة الكهربائية'),
              subtitle: Text(enabled ? 'تُطبق النسبة على المتاجر التي لا تملك استثناءً خاصًا' : 'العمولة متوقفة عن إدارة الأجهزة الكهربائية بالكامل'),
              value: enabled,
              onChanged: (value) => setDialogState(() => enabled = value),
            ),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'النسبة الافتراضية لإدارة الأجهزة الكهربائية',
                suffixText: '%',
                helperText: 'من 0 إلى 100%. يمكن إعفاء متجر بعينه من إعدادات المتجر.',
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('إلغاء')),
            FilledButton(onPressed: () {
              final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
              if (rate != null && rate >= 0 && rate <= 100) {
                Navigator.pop(dialogContext, true);
              }
            }, child: const Text('حفظ إعدادات الأجهزة الكهربائية')),
          ],
        ),
      ),
    );
    final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (save != true || rate == null || rate < 0 || rate > 100) return;
    try {
      await _client.from('electrical_appliances_commission_settings').upsert({
        'singleton': true,
        'commission_enabled': enabled,
        'commission_rate': rate,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': _client.auth.currentUser?.id,
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(enabled ? 'تم حفظ نسبة الأجهزة الكهربائية الافتراضية: $rate%.' : 'تم إيقاف عمولة إدارة الأجهزة الكهربائية بالكامل.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ إعدادات عمولة الأجهزة الكهربائية: $error')));
    }
  }

  Future<void> _editElectricalAppliancesCommission(Map<String, dynamic> account) async {
    final id = account['id']?.toString() ?? '';
    if (id.isEmpty || !_electrical_appliancesProviderIds.contains(id)) return;
    final name = account['store_name']?.toString().trim().isNotEmpty == true
        ? account['store_name'].toString().trim()
        : account['full_name']?.toString() ?? 'متجر الأجهزة الكهربائية';
    final current = _electrical_appliancesProviderCommissionRates[id];
    final hasOverride = current != null;
    final controller = TextEditingController(
      text: ((current?['commission_rate'] as num?)?.toDouble() ?? _electrical_appliancesDefaultRate).toStringAsFixed(2));
    var enabled = current?['commission_enabled'] as bool? ?? _electrical_appliancesCommissionEnabled;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) =>
        AlertDialog(
          backgroundColor: DughryColors.beigeSurface,
          title: Text('عمولة دوجري — $name',
              style: const TextStyle(color: DughryColors.inkText)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('تفعيل العمولة لهذا المتجر'),
              subtitle: Text(enabled ? 'تُحسب العمولة على طلبات المتجر الجديدة' : 'المتجر معفى من عمولة دوجري'),
              value: enabled,
              onChanged: (value) => setDialogState(() => enabled = value),
            ),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'النسبة الخاصة بالمتجر',
                suffixText: '%',
                helperText: 'من 0 إلى 100%. يمكنك إيقاف العمولة تمامًا.',
              ),
            ),
            if (hasOverride)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'inherit'),
                child: const Text('إرجاع المتجر لإعدادات إدارة الأجهزة الكهربائية'),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, 'cancel'),
                child: const Text('إلغاء')),
            FilledButton(onPressed: () {
              final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
              if (rate != null && rate >= 0 && rate <= 100) {
                Navigator.pop(dialogContext, 'save');
              }
            }, child: const Text('حفظ نسبة المتجر')),
          ],
        ),
      ),
    );
    final rate = double.tryParse(controller.text.trim().replaceAll(',', '.'));
    controller.dispose();
    if (action == 'cancel' || action == null) return;
    try {
      if (action == 'inherit') {
        await _client.from('electrical_appliances_provider_commission_rates').delete().eq('provider_id', id);
      } else if (action == 'save' && rate != null && rate >= 0 && rate <= 100) {
        await _client.from('electrical_appliances_provider_commission_rates').upsert({
          'provider_id': id,
          'commission_enabled': enabled,
          'commission_rate': rate,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
          'updated_by': _client.auth.currentUser?.id,
        });
      } else {
        return;
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'inherit'
            ? 'عاد $name إلى إعدادات إدارة الأجهزة الكهربائية.'
            : enabled ? 'تم حفظ نسبة $rate% لمتجر $name.'
            : 'تم إعفاء $name من عمولة دوجري.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ نسبة متجر الأجهزة الكهربائية: $error')));
    }
  }

  Future<void> _setAccountStatus(Map<String, dynamic> account, String next) async {
    final id = account['id']?.toString() ?? '';
    final current = account['status']?.toString() ?? '';
    if (id.isEmpty || _busyIds.contains(id) || !_electrical_appliancesProviderIds.contains(id)) return;
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) return;
    if (next == 'active' &&
        (account['accepted_contract'] != true ||
         (account['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
         account['accepted_at'] == null ||
         (current == 'pendingAdmin' &&
          (account['accepted_contract_text']?.toString().trim().isNotEmpty ?? false) == false))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لا يمكن اعتماد المتجر قبل تسجيل موافقته على العقد وإصداره وتاريخه.')));
      return;
    }
    setState(() => _busyIds.add(id));
    try {
      // Persist the category on legacy electrical_appliances records before changing status;
      // the registration trigger can then restore the correct directory entry.
      final patch = <String, dynamic>{'status': next};
      if ((account['provider_type']?.toString().isNotEmpty ?? false) == false) {
        patch['provider_type'] = 'electricalApplianceShopOwner';
      }
      final changed = await _client.from('registration_requests').update(patch)
          .eq('id', id).eq('role', 'merchant').eq('status', current).select('id');
      if ((changed as List).isEmpty) throw StateError('تغيرت حالة المتجر. حدّث القائمة وحاول مرة أخرى.');
      if (next == 'active') {
        final storeName = account['store_name']?.toString().trim().isNotEmpty == true
            ? account['store_name'].toString().trim()
            : account['full_name']?.toString().trim() ?? '';
        if (storeName.isNotEmpty) {
          await _client.from('provider_directory').update({'display_name': storeName})
              .eq('provider_id', id).eq('category_key', 'electrical_appliances');
        }
      }
      await _load();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر تحديث حالة المتجر: $error')));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _setProductStatus(String providerId, String productId, String status) async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) return;
    try {
      final changed = await _client.from('provider_catalog_items')
          .update({'status': status, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .eq('id', productId).eq('provider_id', providerId).eq('category_key', 'electrical_appliances').select('id');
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
          .eq('provider_id', providerId).eq('category_key', 'electrical_appliances')
          .order('created_at', ascending: false);
      if (!mounted) return;
      final items = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true, backgroundColor: DughryColors.beigeSurface,
        builder: (sheetContext) => SafeArea(child: FractionallySizedBox(heightFactor: 0.86,
          child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: Text('بضاعة متجر الأجهزة الكهربائية', style: TextStyle(
                  color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 16))),
                IconButton(onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close, color: DughryColors.inkText)),
              ]),
              Text(account['store_name']?.toString().trim().isNotEmpty == true
                  ? account['store_name'].toString()
                  : account['full_name']?.toString() ?? 'متجر جهاز كهربائي',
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
                      title: Text(item['name']?.toString() ?? 'منتج جهاز كهربائي',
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

  String _money(dynamic value) =>
      '${((value as num?)?.toDouble() ?? 0).toStringAsFixed(2)} ج.م';

  String _date(dynamic value) {
    if (value == null) return '—';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  Future<void> _reviewElectricalAppliancesOrder(Map<String, dynamic> order, String decision) async {
    final orderId = order['order_id']?.toString() ?? '';
    if (orderId.isEmpty || order['admin_approval_status'] != 'pending') return;
    if (decision == 'approved' && order['provider_confirmation_status'] != 'confirmed') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('موافقة الإدارة تكون بعد قبول متجر الأجهزة الكهربائية للطلب أولاً.')));
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text(decision == 'approved' ? 'اعتماد طلب الأجهزة الكهربائية؟' : 'رفض طلب الأجهزة الكهربائية؟',
            style: const TextStyle(color: DughryColors.inkText)),
        content: Text(decision == 'approved'
            ? 'سيتم اعتماد الطلب وإبلاغ العميل والمتجر، ويستطيع المتجر استكمال التجهيز.'
            : 'سيتم رفض الطلب وإبلاغ العميل والمتجر. لا يمكن رفض طلب بدأ تجهيزه أو توصيله.',
            style: const TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(decision == 'approved' ? 'تأكيد الموافقة' : 'تأكيد الرفض')),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await _client.rpc('review_electrical_appliances_order', params: {
        'p_order_id': orderId,
        'p_decision': decision,
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(decision == 'approved'
            ? 'تم اعتماد الطلب وإبلاغ العميل والمتجر.'
            : 'تم رفض الطلب وإبلاغ العميل والمتجر.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر مراجعة طلب الأجهزة الكهربائية: $error')));
    }
  }

  Future<void> _showOrderHistory(String orderId) async {
    final future = _client.from('customer_order_events')
        .select('created_at,actor_role,event_type,note,old_values,new_values')
        .eq('order_id', orderId).order('created_at', ascending: true);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: Text('سجل حركة الطلب $orderId',
            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
        content: SizedBox(width: 520, height: 420,
          child: FutureBuilder<List<dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) return Text('تعذر تحميل سجل الطلب: ${snapshot.error}',
                  style: const TextStyle(color: DughryColors.crimsonRed));
              final rows = snapshot.data ?? const [];
              if (rows.isEmpty) return const Center(child: Text('لا توجد حركات مسجلة لهذا الطلب.',
                  style: TextStyle(color: DughryColors.inkText)));
              return ListView.separated(
                itemCount: rows.length, separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (_, index) {
                  final row = Map<String, dynamic>.from(rows[index] as Map);
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_date(row['created_at'])} • ${row['actor_role'] ?? 'النظام'}',
                        style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w800)),
                    Text(row['note']?.toString().isNotEmpty == true
                        ? row['note'].toString() : row['event_type']?.toString() ?? 'تحديث',
                        style: const TextStyle(color: DughryColors.inkText, fontSize: 12)),
                  ]);
                },
              );
            },
          )),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق'))],
      ),
    );
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _weekStart() {
    final today = _today();
    return today.subtract(Duration(days: (today.weekday + 1) % 7));
  }

  Future<void> _closeElectricalAppliancesPeriod(String type) async {
    if (!DughryPortalStore.isAdminAuthenticated || _closing) return;
    final start = type == 'daily' ? _today() : _weekStart();
    final end = type == 'daily' ? start : start.add(const Duration(days: 6));
    final label = type == 'daily'
        ? 'اليوم ${_date(start.toIso8601String())}'
        : 'الأسبوع من ${_date(start.toIso8601String())} إلى ${_date(end.toIso8601String())}';
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.beigeSurface,
        title: const Text('تأكيد إقفال حسابات الأجهزة الكهربائية',
            style: TextStyle(color: DughryColors.inkText)),
        content: Text('سيتم حفظ إقفال ${label} لمتاجر الأجهزة الكهربائية فقط. لن يتم إقفال أي قسم آخر، ولن يحدث أي تحويل أو دفع أموال.',
            style: const TextStyle(color: DughryColors.inkText)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأكيد الإقفال')),
        ],
      ),
    );
    if (approved != true) return;
    setState(() => _closing = true);
    try {
      final result = await _client.rpc('close_electrical_appliances_financial_period', params: {
        'p_period_type': type,
        'p_period_start': start.toIso8601String().substring(0, 10),
      });
      await _load();
      if (mounted) {
        final count = (result as num?)?.toInt() ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(count > 0
              ? 'تم حفظ الإقفال لمتاجر الأجهزة الكهربائية بعدد $count.'
              : 'لا توجد حركات مالية مكتملة للإقفال في هذه الفترة، أو سبق إقفالها.'),
        ));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر إقفال حسابات الأجهزة الكهربائية: $error')));
    } finally {
      if (mounted) setState(() => _closing = false);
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
    final commissionOrders = _orders.where((row) =>
        row['admin_approval_status'] == 'approved' &&
        row['provider_confirmation_status'] != 'declined' &&
        row['status_text'] != 'رفضت الإدارة الطلب').toList();
    final sales = _orders.fold<double>(0, (sum, row) => sum + ((row['total_amount'] as num?)?.toDouble() ?? 0));
    final commission = commissionOrders.fold<double>(0, (sum, row) => sum + ((row['commission_amount'] as num?)?.toDouble() ?? 0));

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
      const SizedBox(height: 14),
      Card(
        color: DughryColors.beigeSurface,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('نسب وعمولات إدارة الأجهزة الكهربائية',
                style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('العمولة العامة للجهاز كهربائي: ${_electrical_appliancesCommissionEnabled ? _electrical_appliancesDefaultRate.toStringAsFixed(2) + '%' : 'متوقفة'}',
                style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
            const Text('إعداد مستقل للجهاز كهربائي فقط. يمكنك إيقاف العمولة عن الإدارة كلها أو تحديد استثناء ونسبة خاصة لكل متجر.',
                style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _editElectricalAppliancesDepartmentCommission,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('إعدادات عمولة إدارة الأجهزة الكهربائية'),
              ),
            ),
            const Divider(),
            const Text('تظهر نسبة كل متجر بجوار حسابه مرة واحدة فقط بالأسفل.',
              style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      const Text('الحسابات والتسويات المالية للجهاز كهربائي',
          style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
      const SizedBox(height: 7),
      Builder(builder: (context) {
        final salesTotal = _orders.fold<double>(0, (sum, row) =>
            sum + ((row['total_amount'] as num?)?.toDouble() ?? 0));
        final approvedOrders = _orders.where((row) =>
            row['admin_approval_status'] == 'approved' &&
            row['provider_confirmation_status'] != 'declined' &&
            row['status_text'] != 'رفضت الإدارة الطلب').toList();
        final commissionTotal = approvedOrders.fold<double>(0, (sum, row) =>
            sum + ((row['commission_amount'] as num?)?.toDouble() ?? 0));
        final confirmedOrders = approvedOrders.where((row) => row['payment_status'] == 'confirmed').toList();
        final confirmedCommission = confirmedOrders.fold<double>(0, (sum, row) =>
            sum + ((row['commission_amount'] as num?)?.toDouble() ?? 0));
        final providerNetConfirmed = confirmedOrders.fold<double>(0, (sum, row) =>
            sum + (((row['total_amount'] as num?)?.toDouble() ?? 0) -
                ((row['commission_amount'] as num?)?.toDouble() ?? 0)));
        final approvedOrderIds = approvedOrders.map((row) => row['order_id']?.toString() ?? '').toSet();
        final approvedLedger = _ledger.where((row) => approvedOrderIds.contains(row['order_id']?.toString())).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 7, runSpacing: 7, children: [
            _moneyCard('إجمالي قيمة الطلبات', salesTotal),
            _moneyCard('إجمالي العمولة المسجلة', commissionTotal),
            _moneyCard('عمولة طلبات مدفوعة', confirmedCommission),
            _moneyCard('صافي قيمة المتجر بعد العمولة', providerNetConfirmed),
          ]),
          if (_financeError != null) Padding(padding: const EdgeInsets.only(top: 6),
            child: Text(_financeError!, style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 10))),
          const SizedBox(height: 8),
          Text('حركات مالية مؤكدة لطلبات معتمدة: ${approvedLedger.length}',
              style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          ...approvedLedger.take(15).map((row) => Card(
            color: DughryColors.beigeSurface,
            child: ListTile(
              dense: true,
              title: Text('${row['provider_name'] ?? 'متجر جهاز كهربائي'} • طلب ${row['order_id'] ?? '—'}',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11)),
              subtitle: Text('التاريخ: ${_date(row['completed_at'])} • قيمة الطلب: ${_money(row['service_value'])}\n'
                  'نسبة دوجري: ${((row['dughry_rate'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}% • العمولة: ${_money(row['dughry_amount'])} • صافي المتجر: ${_money(((row['service_value'] as num?)?.toDouble() ?? 0) - ((row['dughry_amount'] as num?)?.toDouble() ?? 0))}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            ),
          )),
          const SizedBox(height: 7),
          const Text('إقفال يومي أو أسبوعي — للجهاز كهربائي فقط',
              style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(onPressed: _closing ? null : () => _closeElectricalAppliancesPeriod('daily'),
                icon: const Icon(Icons.today_rounded), label: const Text('إقفال اليوم')),
            OutlinedButton.icon(onPressed: _closing ? null : () => _closeElectricalAppliancesPeriod('weekly'),
                icon: const Icon(Icons.date_range_rounded), label: const Text('إقفال الأسبوع')),
          ]),
          if (_closing) const LinearProgressIndicator(),
          ..._closings.take(12).map((row) => Card(
            color: DughryColors.beigeSurface,
            child: ListTile(
              dense: true,
              title: Text('${row['provider_name'] ?? 'متجر جهاز كهربائي'} • ${row['period_type'] == 'daily' ? 'يومي' : 'أسبوعي'}',
                  style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11)),
              subtitle: Text('${_date(row['period_start'])} إلى ${_date(row['period_end'])} • ${row['completed_orders'] ?? 0} طلب • عمولة ${_money(row['dughry_commission_total'])} • صافي المتاجر ${_money(((row['service_value_total'] as num?)?.toDouble() ?? 0) - ((row['dughry_commission_total'] as num?)?.toDouble() ?? 0))}',
                  style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            ),
          )),
          const Text('إعدادات العمولة مستقلة لكل متجر جهاز كهربائي. نسبة 0% تعني الإعفاء، وتُحفظ النسبة الفعلية على كل طلب جديد.',
              style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
        ]);
      }),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: Text('طلبات الأجهزة الكهربائية: ${_orders.length}', style: const TextStyle(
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
            'العنوان: ${order['governorate_ar'] ?? '—'} • ${order['address_text'] ?? '—'}\n'
            'الأصناف: ${summary.isEmpty ? order['summary_text'] ?? '—' : summary}\n'
            'حالة الطلب: ${order['status_text'] ?? '—'} • موافقة الإدارة: ${order['admin_approval_status'] ?? '—'}\n'
            'تأكيد المتجر: ${order['provider_confirmation_status'] ?? '—'} • التجهيز: ${order['preparation_status'] ?? '—'} • التوصيل: ${order['delivery_status'] ?? '—'}\n'
            'الدفع: ${order['payment_status'] ?? '—'} • استلام العميل: ${order['customer_received_at'] == null ? 'لم يؤكد' : 'مؤكد'}\n'
            'نسبة دوجري وقت الطلب: ${((order['commission_rate'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}% • عمولة دوجري المسجلة: ${(order['commission_amount'] as num?)?.toStringAsFixed(2) ?? '0.00'} ج.م',
            style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
          isThreeLine: true,
          trailing: PopupMenuButton<String>(
            tooltip: 'إجراءات الطلب',
            onSelected: (value) {
              if (value == 'history') _showOrderHistory(order['order_id'].toString());
              if (value == 'approve') _reviewElectricalAppliancesOrder(order, 'approved');
              if (value == 'reject') _reviewElectricalAppliancesOrder(order, 'rejected');
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'history', child: Text('سجل حركة الطلب')),
              if (order['admin_approval_status'] == 'pending' &&
                  order['provider_confirmation_status'] == 'confirmed')
                const PopupMenuItem(value: 'approve', child: Text('موافقة الإدارة')),
              if (order['admin_approval_status'] == 'pending')
                const PopupMenuItem(value: 'reject', child: Text('رفض الطلب')),
            ],
          ),
        ));
      }),
      const SizedBox(height: 10),
      Row(children: [
        const Expanded(child: Text('متاجر الأجهزة الكهربائية ومؤدو الخدمة', style: TextStyle(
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
        child: Text('لا توجد متاجر جهاز كهربائي مطابقة للبحث أو الفلاتر.', style: TextStyle(color: DughryColors.inkText))),
      ...filtered.map((account) {
        final id = account['id']?.toString() ?? '';
        final status = account['status']?.toString() ?? '';
        final busy = _busyIds.contains(id);
        final storeName = account['store_name']?.toString().trim().isNotEmpty == true
          ? account['store_name'].toString() : account['full_name']?.toString() ?? 'متجر جهاز كهربائي';
        return Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(storeName, style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
            Text('صاحب النشاط: ${account['full_name'] ?? '—'} • الهاتف: ${account['phone'] ?? '—'}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Text('المحافظة: ${account['governorate_ar'] ?? '—'} • العنوان: ${account['address_or_center'] ?? '—'}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Text('النشاط: ${account['secondary_detail'] ?? account['primary_detail'] ?? 'جهاز كهربائي'} • الحالة: $status',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Text('العقد: ${account['contract_version'] ?? 'غير محدد'} • ${account['accepted_at'] == null ? 'لا يوجد تاريخ موافقة' : _date(account['accepted_at'])} • ${account['accepted_contract_text']?.toString().trim().isNotEmpty == true ? 'نص الموافقة محفوظ' : 'نص النسخة التاريخية غير محفوظ'}',
              style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
            Builder(builder: (context) {
              final override = _electrical_appliancesProviderCommissionRates[id];
              final commissionEnabled = override?['commission_enabled'] as bool? ?? _electrical_appliancesCommissionEnabled;
              final rate = (override?['commission_rate'] as num?)?.toDouble() ?? _electrical_appliancesDefaultRate;
              final rateLabel = override == null ? 'النسبة الافتراضية' :
                (commissionEnabled ? 'نسبة خاصة' : 'معفى من العمولة');
              return Text('عمولة دوجري: $rateLabel • ${commissionEnabled ? rate.toStringAsFixed(2) + '%' : 'متوقفة'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10, fontWeight: FontWeight.w800));
            }),
            if (busy) const LinearProgressIndicator(),
            Wrap(spacing: 6, runSpacing: 4, children: [
              TextButton.icon(onPressed: busy ? null : () => _showCatalog(account),
                icon: const Icon(Icons.inventory_2_outlined), label: const Text('البضاعة')),
              OutlinedButton.icon(onPressed: busy ? null : () => _editElectricalAppliancesCommission(account),
                icon: const Icon(Icons.percent_rounded), label: const Text('تعديل النسبة')),
              if (status == 'pendingAdmin') ...[
                TextButton(onPressed: busy ? null : () => _setAccountStatus(account, 'rejected'), child: const Text('رفض')),
                FilledButton(onPressed: busy ? null : () => _setAccountStatus(account, 'active'), child: const Text('اعتماد')),
              ],
              if (status == 'active') TextButton.icon(
                onPressed: busy ? null : () => _setAccountStatus(account, 'suspended'),
                icon: const Icon(Icons.pause_circle_outline), label: const Text('إيقاف')),
              if (status == 'suspended') FilledButton.icon(
                onPressed: busy ? null : () => _setAccountStatus(account, 'active'),
                icon: const Icon(Icons.play_circle_outline), label: const Text('تفعيل')),
            ]),
          ]),
        ));
      }),
    ]);
  }
}
