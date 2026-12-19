part of dughry;

class _DughryProfessionalDepartmentAdminPanel extends StatefulWidget {
  final UserRoleType role;
  final String categoryKey;
  final String title;
  const _DughryProfessionalDepartmentAdminPanel({
    Key? key,
    required this.role, required this.categoryKey, required this.title,
  }) : super(key: key);
  @override
  State<_DughryProfessionalDepartmentAdminPanel> createState() =>
      _DughryProfessionalDepartmentAdminPanelState();
}

class _DughryProfessionalDepartmentAdminPanelState
    extends State<_DughryProfessionalDepartmentAdminPanel> {
  final _search = TextEditingController();
  final _client = dughryAdminSupabase;
  bool _loading = true;
  bool _closing = false;
  String? _error;
  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _catalogItems = [];
  List<Map<String, dynamic>> _ledger = [];
  List<Map<String, dynamic>> _closings = [];
  Map<String, Map<String, dynamic>> _rates = {};
  final Set<String> _updatingProviderIds = {};

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      setState(() { _loading = false; _error = 'يلزم تسجيل دخول إداري موثق لإدارة هذا القسم.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      const cols = 'id,role,provider_type,full_name,phone,governorate_ar,address_or_center,primary_detail,status,created_at,profile_image_path,accepted_contract,contract_version,accepted_at';
      final byId = <String, Map<String, dynamic>>{};
      final typed = await _client.from('registration_requests').select(cols)
          .eq('provider_type', widget.role.name).order('created_at', ascending: false);
      for (final raw in typed as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        byId[row['id'].toString()] = row;
      }
      final legacy = await _client.from('registration_requests').select(cols)
          .eq('role', widget.role.name).order('created_at', ascending: false);
      for (final raw in legacy as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        byId[row['id'].toString()] = row;
      }
      final directory = await _client.from('provider_directory')
          .select('provider_id,display_name,status,governorate_ar,center_ar,primary_detail,profile_image_path')
          .eq('category_key', widget.categoryKey);
      final directoryRows = (directory as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
      final ids = <String>{...byId.keys, ...directoryRows.map((r) => r['provider_id'].toString())};
      for (final row in directoryRows) {
        final id = row['provider_id'].toString();
        byId.putIfAbsent(id, () => {
          'id': id, 'full_name': row['display_name'] ?? '',
          'status': row['status'] ?? 'active',
          'governorate_ar': row['governorate_ar'] ?? '',
          'address_or_center': row['center_ar'] ?? '',
          'primary_detail': row['primary_detail'] ?? '',
          'profile_image_path': row['profile_image_path'],
        });
      }
      var orders = <Map<String, dynamic>>[];
      var catalogItems = <Map<String, dynamic>>[];
      var ledger = <Map<String, dynamic>>[];
      var closings = <Map<String, dynamic>>[];
      var rates = <String, Map<String, dynamic>>{};
      if (ids.isNotEmpty) {
        final rawCatalog = await _client.from('provider_catalog_items')
            .select('id,provider_id,name,description,price,unit_label,status,image_url')
            .eq('category_key', widget.categoryKey)
            .inFilter('provider_id', ids.toList())
            .order('created_at', ascending: false);
        catalogItems = (rawCatalog as List).map((r) {
          final item = Map<String, dynamic>.from(r as Map);
          final provider = byId[item['provider_id'].toString()];
          item['provider_name'] = provider?['full_name'] ?? provider?['display_name'] ?? '';
          return item;
        }).toList();
        final items = await _client.from('customer_order_items')
            .select('order_id,product_name,category_id,assigned_provider_id')
            .eq('category_id', widget.categoryKey)
            .inFilter('assigned_provider_id', ids.toList());
        final itemRows = (items as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        final orderIds = itemRows.map((r) => r['order_id'].toString()).toSet().toList();
        if (orderIds.isNotEmpty) {
          final rawOrders = await _client.from('customer_orders')
              .select('order_id,created_at,customer_full_name,governorate_ar,summary_text,total_amount,status_text,payment_status,payment_method,customer_paid_at,merchant_paid_at,customer_received_at,commission_rate,commission_amount,service_scheduled_at,service_mode,service_notes,service_booking_status,service_provider_confirmed_at,service_started_at,service_completed_at,customer_service_confirmed_at,service_cancellation_reason')
              .inFilter('order_id', orderIds).order('created_at', ascending: false).limit(200);
          orders = (rawOrders as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        }
        final rawRates = await _client.from('provider_commission_rates')
            .select('provider_id,rate').inFilter('provider_id', ids.toList());
        rates = {for (final r in rawRates as List)
          (r as Map)['provider_id'].toString(): Map<String, dynamic>.from(r as Map)};
        final rawLedger = await _client.from('provider_financial_ledger')
            .select('order_id,provider_id,provider_name,service_summary,service_value,dughry_amount,completed_at,customer_full_name')
            .inFilter('provider_id', ids.toList()).order('completed_at', ascending: false).limit(200);
        ledger = (rawLedger as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        final rawClosings = await _client.from('provider_financial_closings')
            .select('id,period_type,period_start,period_end,provider_id,provider_name,dughry_commission_total,closed_at')
            .inFilter('provider_id', ids.toList()).order('closed_at', ascending: false).limit(80);
        closings = (rawClosings as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
      }
      if (!mounted) return;
      setState(() {
        _providers = byId.values.toList();
        _orders = orders; _catalogItems = catalogItems; _ledger = ledger; _closings = closings; _rates = rates;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = 'تعذر تحميل بيانات القسم: ' + e.toString(); _loading = false; });
    }
  }

  Future<void> _setRate(Map<String, dynamic> provider) async {
    final id = provider['id'].toString();
    final controller = TextEditingController(text: _rates[id]?['rate']?.toString() ?? '');
    final rate = await showDialog<double>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: Text('نسبة دوجري — ' + (provider['full_name'] ?? '').toString(),
          style: const TextStyle(color: DughryColors.inkText)),
      content: TextField(controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'النسبة المئوية', suffixText: '%')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
        FilledButton(onPressed: () {
          final n = double.tryParse(controller.text.trim());
          if (n != null && n.isFinite && n >= 0 && n <= 100) Navigator.pop(ctx, n);
        }, child: const Text('حفظ')),
      ],
    ));
    controller.dispose();
    if (rate == null) return;
    try {
      await _client.from('provider_commission_rates').upsert({
        'provider_id': id, 'rate': rate,
        'updated_by': _client.auth.currentUser?.id,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'provider_id');
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ النسبة: ' + e.toString())));
    }
  }

  Future<void> _changeProviderStatus(Map<String, dynamic> provider, String nextStatus) async {
    final id = provider['id'].toString();
    final currentStatus = (provider['status'] ?? '').toString();
    if (_updatingProviderIds.contains(id) || !DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) return;
    final isApproval = currentStatus == 'pendingAdmin' && nextStatus == 'active';
    if (isApproval &&
        (provider['accepted_contract'] != true ||
         (provider['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
         provider['accepted_at'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('لا يمكن اعتماد مقدم الخدمة قبل التحقق من موافقته على العقد وحفظ نسخته وتاريخها.')));
      return;
    }
    final activating = nextStatus == 'active';
    final title = isApproval ? 'اعتماد مقدم الخدمة؟' :
        activating ? 'إعادة تفعيل مقدم الخدمة؟' :
        nextStatus == 'rejected' ? 'رفض طلب الانضمام؟' : 'إيقاف مقدم الخدمة؟';
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: Text(title, style: const TextStyle(color: DughryColors.inkText)),
      content: Text(
        isApproval ? 'سيتم اعتماد الحساب وإظهاره في دليل هذا القسم.' :
        nextStatus == 'rejected' ? 'سيتم رفض طلب الانضمام مع الاحتفاظ بسجله.' :
        activating ? 'سيعود الحساب للعمل والظهور في دليل هذا القسم.' :
        'سيتم إيقاف الحساب مؤقتًا وإخفاؤه من الدليل مع الاحتفاظ بسجلاته.',
        style: const TextStyle(color: DughryColors.inkText)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true),
          child: Text(isApproval ? 'اعتماد' : nextStatus == 'rejected' ? 'رفض الطلب' : activating ? 'تفعيل' : 'إيقاف')),
      ],
    ));
    if (confirmed != true || !mounted) return;
    setState(() => _updatingProviderIds.add(id));
    try {
      final fresh = await _client.from('registration_requests')
          .select('id,role,provider_type,status,accepted_contract,contract_version,accepted_at')
          .eq('id', id).maybeSingle();
      if (fresh == null || fresh['status'] != currentStatus) {
        throw StateError('تغيرت حالة الحساب بالفعل. حدّث القائمة وحاول مرة أخرى.');
      }
      final currentType = (fresh['provider_type']?.toString().trim().isNotEmpty == true)
          ? fresh['provider_type'].toString() : fresh['role'].toString();
      if (currentType != widget.role.name) {
        throw StateError('الحساب لا يتبع هذا القسم.');
      }
      if (isApproval &&
          (fresh['accepted_contract'] != true ||
           fresh['contract_version'] != provider['contract_version'] ||
           fresh['accepted_at'] != provider['accepted_at'])) {
        throw StateError('بيانات موافقة العقد تغيرت. أعد تحميل الطلب وراجع بياناته.');
      }
      var update = _client.from('registration_requests')
          .update({'status': nextStatus})
          .eq('id', id).eq('role', fresh['role'])
          .eq('status', currentStatus);
      if (fresh['provider_type'] == null) {
        update = update.isFilter('provider_type', null);
      } else {
        update = update.eq('provider_type', fresh['provider_type']);
      }
      if (isApproval) {
        update = update.eq('accepted_contract', true)
            .eq('contract_version', fresh['contract_version'])
            .eq('accepted_at', fresh['accepted_at']);
      }
      final changed = await update.select('id');
      if ((changed as List).isEmpty) {
        throw StateError('لم يتم تغيير الحالة لأن الطلب تغير أثناء المراجعة.');
      }
      await DughryPortalStore.refreshRemoteRequests();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isApproval ? 'تم اعتماد مقدم الخدمة.' :
          nextStatus == 'rejected' ? 'تم رفض طلب الانضمام.' :
          activating ? 'تمت إعادة تفعيل مقدم الخدمة.' : 'تم إيقاف مقدم الخدمة.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تحديث حالة مقدم الخدمة: ' + e.toString())));
    } finally {
      if (mounted) setState(() => _updatingProviderIds.remove(id));
    }
  }

  DateTime _today() { final n = DateTime.now(); return DateTime(n.year, n.month, n.day); }
  DateTime _weekStart() { final d = _today(); return d.subtract(Duration(days: (d.weekday + 1) % 7)); }
  String _date(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '');
    if (d == null) return '—';
    return d.day.toString().padLeft(2, '0') + '/' + d.month.toString().padLeft(2, '0') + '/' + d.year.toString();
  }

  String _dateTime(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (d == null) return '—';
    return d.day.toString().padLeft(2, '0') + '/' +
      d.month.toString().padLeft(2, '0') + '/' + d.year.toString() +
      ' ' + d.hour.toString().padLeft(2, '0') + ':' +
      d.minute.toString().padLeft(2, '0');
  }

  String _serviceModeLabel(String mode) {
    const labels = {
      'clinic': 'في العيادة', 'home_visit': 'زيارة منزلية',
      'online': 'أونلاين', 'workshop': 'في مقر الفني',
      'office': 'في مكتب المحامي', 'phone': 'استشارة هاتفية',
    };
    return labels[mode] ?? 'غير محددة';
  }

  String _bookingStatusLabel(String? status) =>
      DughryProfessionalServiceFlow.bookingStatusLabel(status ?? '');

  Future<void> _close(String type) async {
    if (_closing || !DughryPortalStore.isAdminAuthenticated) return;
    final start = type == 'daily' ? _today() : _weekStart();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: Text('إقفال ' + widget.title, style: const TextStyle(color: DughryColors.inkText)),
      content: Text('سيتم حفظ إقفال ' + (type == 'daily' ? 'اليوم' : 'الأسبوع') +
          ' لهذا القسم فقط. لن يتم إنشاء عمولات جديدة أو تحويل أموال.',
          style: const TextStyle(color: DughryColors.inkText)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تأكيد')),
      ],
    ));
    if (ok != true) return;
    setState(() => _closing = true);
    try {
      final result = await _client.rpc('close_provider_department_financial_period', params: {
        'p_category_key': widget.categoryKey, 'p_period_type': type,
        'p_period_start': start.toIso8601String().substring(0, 10),
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تم تسجيل الإقفال لعدد ' + ((result as num?)?.toInt() ?? 0).toString() + ' من مقدمي الخدمة.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('إجراء الإقفال الخاص بالقسم يحتاج إلى تحديث قاعدة البيانات أولاً: ' + e.toString())));
    } finally { if (mounted) setState(() => _closing = false); }
  }

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(text, style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)));
  Widget _empty(String text) => Card(color: DughryColors.beigeSurface,
    child: Padding(padding: const EdgeInsets.all(13),
      child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: DughryColors.inkText))));
  Widget _metric(String label, String value) => Expanded(child: Card(
    color: DughryColors.beigeSurface,
    child: Padding(padding: const EdgeInsets.all(8), child: Column(children: [
      Text(value, style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: DughryColors.inkText, fontSize: 9)),
    ]))));

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator()));
    if (_error != null) return Column(children: [
      Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed)),
      TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
    ]);
    final q = _search.text.trim().toLowerCase();
    final providers = _providers.where((r) =>
      (r['full_name'] ?? '').toString().toLowerCase().contains(q) ||
      (r['phone'] ?? '').toString().toLowerCase().contains(q) ||
      (r['primary_detail'] ?? '').toString().toLowerCase().contains(q)).toList();
    final total = _ledger.fold<double>(0, (s, r) => s + ((r['service_value'] as num?)?.toDouble() ?? 0));
    final fees = _ledger.fold<double>(0, (s, r) => s + ((r['dughry_amount'] as num?)?.toDouble() ?? 0));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _metric('مقدمو الخدمة', _providers.length.toString()),
        _metric('نشطون', _providers.where((r) => r['status'] == 'active').length.toString()),
        _metric('طلبات معلقة', _providers.where((r) => r['status'] == 'pendingAdmin').length.toString()),
      ]),
      Row(children: [
        _metric('قيمة الخدمات المسجلة', total.toStringAsFixed(2) + ' ج.م'),
        _metric('عمولة دوجري المحفوظة', fees.toStringAsFixed(2) + ' ج.م'),
      ]),
      TextField(controller: _search, onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'بحث بالاسم أو الهاتف أو التخصص', prefixIcon: Icon(Icons.search))),
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _load,
        icon: const Icon(Icons.refresh), label: const Text('تحديث'))),
      _section('مقدمو الخدمة ونسب دوجري'),
      if (providers.isEmpty) _empty('لا توجد حسابات مسجلة في هذا القسم حتى الآن.'),
      ...providers.map((p) {
        final id = p['id'].toString();
        final rate = _rates[id]?['rate'];
        final imagePath = p['profile_image_path']?.toString();
        final imageUrl = imagePath == null || imagePath.isEmpty ? null :
          _client.storage.from('provider-profiles').getPublicUrl(imagePath);
        return Card(color: DughryColors.beigeSurface, child: ListTile(
          leading: CircleAvatar(backgroundImage: imageUrl == null ? null : NetworkImage(imageUrl),
            child: imageUrl == null ? const Icon(Icons.person_outline) : null),
          title: Text((p['full_name'] ?? 'مقدم خدمة').toString(),
            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          subtitle: Text((p['primary_detail'] ?? '').toString() + '\n' +
            (p['governorate_ar'] ?? '').toString() + ' • ' + (p['address_or_center'] ?? '').toString() +
            '\nالحالة: ' + (p['status'] ?? 'غير محددة').toString() +
            '\nنسبة دوجري: ' + (rate == null ? 'لم تحدد' : rate.toString() + '%'),
            style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
          trailing: Wrap(children: [
            IconButton(onPressed: () => _setRate(p),
              tooltip: 'تحديد نسبة دوجري',
              icon: const Icon(Icons.percent_rounded, color: DughryColors.goldBright)),
            if (_updatingProviderIds.contains(id))
              const SizedBox(width: 38, height: 38, child: Padding(
                padding: EdgeInsets.all(9), child: CircularProgressIndicator(strokeWidth: 2)))
            else if (p['status'] == 'pendingAdmin')
              PopupMenuButton<String>(
                tooltip: 'مراجعة طلب الانضمام',
                onSelected: (value) => _changeProviderStatus(p, value),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'active', child: Text('اعتماد الحساب')),
                  PopupMenuItem(value: 'rejected', child: Text('رفض الطلب')),
                ],
              )
            else if (p['status'] == 'active')
              IconButton(tooltip: 'إيقاف الحساب', onPressed: () => _changeProviderStatus(p, 'suspended'),
                icon: const Icon(Icons.pause_circle_outline, color: DughryColors.crimsonRed))
            else if (p['status'] == 'suspended')
              IconButton(tooltip: 'إعادة تفعيل الحساب', onPressed: () => _changeProviderStatus(p, 'active'),
                icon: const Icon(Icons.play_circle_outline, color: DughryColors.goldBright)),
          ]),
          isThreeLine: true,
        ));
      }),
      _section('الخدمات والتخصصات والأسعار المعلنة'),
      if (_catalogItems.isEmpty) _empty('لم يضف مقدمو الخدمة خدمات أو أسعارًا إلى ملفاتهم بعد.'),
      ..._catalogItems.take(100).map((item) => Card(
        color: DughryColors.beigeSurface,
        child: ListTile(
          title: Text((item['name'] ?? 'خدمة').toString(),
            style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          subtitle: Text((item['provider_name'] ?? '').toString() +
            '\\n' + (item['description'] ?? '').toString() +
            '\\n' + (item['unit_label'] ?? '').toString() +
            ' • الحالة: ' + (item['status'] ?? '').toString(),
            style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
          trailing: Text(((item['price'] as num?)?.toStringAsFixed(2) ?? '0.00') + ' ج.م',
            style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900)),
          isThreeLine: true,
        ),
      )),
      _section('الطلبات والحجوزات'),
      if (_orders.isEmpty) _empty('لا توجد طلبات أو حجوزات مسجلة لهذا القسم.'),
      ..._orders.take(50).map((r) => Card(color: DughryColors.beigeSurface, child: ListTile(
        title: Text((r['customer_full_name'] ?? 'عميل').toString() + ' — ' +
          (r['total_amount'] ?? 0).toString() + ' ج.م',
          style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
        subtitle: Text((r['summary_text'] ?? '').toString() + '\n' +
          (r['governorate_ar'] ?? '').toString() + ' • ' + (r['status_text'] ?? '').toString() +
          '\nالدفع: ' + (r['payment_status'] ?? 'غير محدد').toString() +
          (r['service_scheduled_at'] == null ? '' :
            '\nحالة الحجز: ' + _bookingStatusLabel(r['service_booking_status']?.toString()) +
            '\nالموعد المطلوب: ' + _dateTime(r['service_scheduled_at']) +
            ' • ' + _serviceModeLabel(r['service_mode']?.toString() ?? '') +
            ((r['service_notes']?.toString().trim().isNotEmpty ?? false)
              ? '\nملاحظات العميل: ' + r['service_notes'].toString() : '') +
            '\nنسبة دوجري: ' + ((r['commission_rate'] as num?)?.toStringAsFixed(2) ?? '0.00') +
            '% • عمولة دوجري: ' + ((r['commission_amount'] as num?)?.toStringAsFixed(2) ?? '0.00') + ' ج.م'),
          style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
        trailing: Text(_date(r['created_at']), style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 9)),
        isThreeLine: true,
      ))),
      _section('كشف الحساب'),
      if (_ledger.isEmpty) _empty('لا توجد حركات مالية مكتملة محفوظة لهذا القسم.'),
      ..._ledger.take(50).map((r) => Card(color: DughryColors.beigeSurface, child: ListTile(
        title: Text((r['service_summary'] ?? 'خدمة').toString(), style: const TextStyle(color: DughryColors.inkText)),
        subtitle: Text((r['provider_name'] ?? '').toString() + ' • العميل: ' +
          (r['customer_full_name'] ?? '').toString() + '\nقيمة الخدمة: ' +
          (r['service_value'] ?? 0).toString() + ' ج.م — عمولة دوجري: ' +
          (r['dughry_amount'] ?? 0).toString() + ' ج.م',
          style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
        trailing: Text(_date(r['completed_at']), style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 9)),
        isThreeLine: true,
      ))),
      if (_closings.isNotEmpty) ...[
        _section('الإقفالات السابقة'),
        ..._closings.take(20).map((r) => Card(color: DughryColors.beigeSurface, child: ListTile(
          title: Text((r['period_type'] == 'daily' ? 'إقفال يومي' : 'إقفال أسبوعي') +
            ' — ' + (r['provider_name'] ?? '').toString(), style: const TextStyle(color: DughryColors.inkText)),
          subtitle: Text(_date(r['period_start']) + ' إلى ' + _date(r['period_end']) +
            ' • العمولة: ' + (r['dughry_commission_total'] ?? 0).toString() + ' ج.م',
            style: const TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
        ))),
      ],
      _section('إقفال حسابات القسم'),
      Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: _closing ? null : () => _close('daily'),
          icon: const Icon(Icons.today), label: const Text('إقفال اليوم'))),
        const SizedBox(width: 8),
        Expanded(child: OutlinedButton.icon(onPressed: _closing ? null : () => _close('weekly'),
          icon: const Icon(Icons.date_range), label: const Text('إقفال الأسبوع'))),
      ]),
      const Text('الإقفال يحفظ الحركات المسجلة فقط، ولا ينشئ عمولات جديدة ولا ينفذ تحويلات مالية.',
        style: TextStyle(color: DughryColors.royalNavyMid, fontSize: 10)),
    ]);
  }
}
