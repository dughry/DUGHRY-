part of dughry;

class _AdminFinancePanel extends StatefulWidget {
  const _AdminFinancePanel();
  @override
  State<_AdminFinancePanel> createState() => _AdminFinancePanelState();
}

class _AdminFinancePanelState extends State<_AdminFinancePanel> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weekly = [];
  List<Map<String, dynamic>> _totals = [];

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    if (!DughryPortalStore.isAdminAuthenticated) return;
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final now = DateTime.now();
      final today = now.toIso8601String().split('T').first;
      final daysSinceSaturday = (now.weekday + 1) % 7;
      final weekStart = DateTime(now.year, now.month, now.day - daysSinceSaturday)
          .toIso8601String().split('T').first;
      final results = await Future.wait([
        dughryAdminSupabase.from('registration_requests')
          .select('id,full_name,role,provider_type,governorate_ar')
          .inFilter('status', ['active', 'suspended'])
          .inFilter('role', ['merchant', 'doctor', 'technician'])
          .order('full_name').limit(1000),
        dughryAdminSupabase.from('provider_financial_daily_reports')
          .select().eq('report_date', today).limit(1000),
        dughryAdminSupabase.from('provider_financial_weekly_reports')
          .select().eq('week_start', weekStart).limit(1000),
        dughryAdminSupabase.from('provider_financial_account_totals')
          .select().limit(1000),
      ]);
      if (!mounted) return;
      setState(() {
        _providers = (results[0] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _daily = (results[1] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _weekly = (results[2] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _totals = (results[3] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل الحسابات: ' + error.toString(); });
    }
  }

  double _sum(List<Map<String, dynamic>> rows, String key) =>
    rows.fold<double>(0, (s, r) => s + (double.tryParse(r[key]?.toString() ?? '') ?? 0));

  String _money(double n) => n.toStringAsFixed(2) + ' ج.م';

  String _role(Map<String, dynamic> p) {
    final role = p['provider_type']?.toString().isNotEmpty == true
      ? p['provider_type'].toString() : p['role']?.toString() ?? '';
    if (role == 'doctor') return 'طبيب';
    if (role == 'technician') return 'فني';
    return 'تاجر / مقدم خدمة';
  }

  Future<void> _open(Map<String, dynamic> p) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: DughryColors.royalNavyCard,
        insetPadding: const EdgeInsets.all(12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .88, maxWidth: 620),
          child: _ProviderAccountDetails(
            providerId: p['id'].toString(),
            providerName: p['full_name']?.toString() ?? 'مقدم خدمة',
            client: dughryAdminSupabase,
            isAdmin: true,
          ),
        ),
      ),
    );
  }

  Widget _metric(String label, String value) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
      decoration: BoxDecoration(color: DughryColors.royalNavyDeep,
        borderRadius: BorderRadius.circular(10), border: Border.all(color: DughryColors.borderSubtle)),
      child: Column(children: [
        Text(value, textAlign: TextAlign.center, style: const TextStyle(
          color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(
          color: DughryColors.textSecondary, fontSize: 9)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().toIso8601String().split('T').first;
    final todayRows = _daily.where((r) => r['report_date']?.toString() == today).toList();
    final todayCount = todayRows.fold<int>(0, (s, r) => s + (int.tryParse(r['completed_services']?.toString() ?? '') ?? 0));
    return Card(
      color: DughryColors.royalNavyCard,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('حسابات مقدمي الخدمات', style: TextStyle(
              color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 15))),
            IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
          ]),
          const Text('كل مقدم خدمة له حساب مستقل. تُحتسب عمولة دوجري على الطلب المكتمل والمؤكد استلامه فقط.',
            style: TextStyle(color: DughryColors.textSecondary, fontSize: 10, height: 1.5)),
          const SizedBox(height: 10),
          if (_loading) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (_error != null) Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed))
          else ...[
            Row(children: [
              _metric('طلبات مكتملة اليوم', todayCount.toString()),
              _metric('قيمة الطلبات اليوم', _money(_sum(todayRows, 'service_value_total'))),
              _metric('عمولة دوجري اليوم', _money(_sum(todayRows, 'dughry_amount_total'))),
            ]),
            const SizedBox(height: 12),
            const Text('الحسابات المستقلة', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
            if (_providers.isEmpty) const Text('لا يوجد مقدمو خدمات معتمدون حاليًا.', style: TextStyle(color: DughryColors.textSecondary))
            else ..._providers.map((p) {
              final id = p['id']?.toString() ?? '';
              final weeks = _weekly.where((r) => r['provider_id']?.toString() == id).toList();
              Map<String, dynamic>? todayRow;
              Map<String, dynamic>? totalRow;
              for (final r in todayRows) {
                if (r['provider_id']?.toString() == id) { todayRow = r; break; }
              }
              for (final r in _totals) {
                if (r['provider_id']?.toString() == id) { totalRow = r; break; }
              }
              final due = double.tryParse(totalRow?['dughry_amount_total']?.toString() ?? '') ?? 0;
              final count = int.tryParse(totalRow?['completed_services']?.toString() ?? '') ?? 0;
              final weekDue = _sum(weeks, 'dughry_amount_total');
              return Card(
                color: DughryColors.royalNavyDeep,
                margin: const EdgeInsets.only(top: 7),
                child: ListTile(
                  onTap: () => _open(p),
                  title: Text(p['full_name']?.toString() ?? 'مقدم خدمة',
                    style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.w800)),
                  subtitle: Text(_role(p) + ' • ' + (p['governorate_ar']?.toString() ?? '') + '\n'
                    'مكتمل: ' + count.toString() + ' طلب • المستحق منذ البداية: ' + _money(due) + '\n'
                    'اليوم: ' + (todayRow?['completed_services']?.toString() ?? '0') + ' طلب • الأسبوع الأخير: ' + _money(weekDue),
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10, height: 1.5)),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right_rounded, color: DughryColors.goldBright),
                ),
              );
            }),
            const SizedBox(height: 8),
            const Text('قيمة الطلبات للتوثيق، وعمولة دوجري هي المبلغ المستحق على مقدم الخدمة. لا يوجد تسجيل سداد أو تسوية داخل التطبيق حاليًا.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 10, height: 1.5)),
          ],
        ]),
      ),
    );
  }
}

class _ProviderFinancePanel extends StatelessWidget {
  final String providerId;
  const _ProviderFinancePanel({required this.providerId});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: _ProviderAccountDetails(
      providerId: providerId, providerName: 'حسابك المالي',
      client: dughrySupabase, isAdmin: false, embedded: true,
    ),
  );
}

class _ProviderAccountDetails extends StatefulWidget {
  final String providerId;
  final String providerName;
  final SupabaseClient client;
  final bool isAdmin;
  final bool embedded;
  const _ProviderAccountDetails({
    required this.providerId, required this.providerName,
    required this.client, required this.isAdmin, this.embedded = false,
  });
  @override
  State<_ProviderAccountDetails> createState() => _ProviderAccountDetailsState();
}

class _ProviderAccountDetailsState extends State<_ProviderAccountDetails> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weekly = [];
  Map<String, dynamic>? _totals;

  @override
  void initState() { super.initState(); _refresh(); }

  @override
  void didUpdateWidget(covariant _ProviderAccountDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providerId != widget.providerId) _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        widget.client.from('customer_orders')
          .select('order_id,created_at,governorate_ar,summary_text,total_amount,status_text,customer_full_name,admin_approval_status,preparation_status,delivery_status,customer_received_at,commission_rate,commission_amount,customer_order_items(product_name,quantity,unit_price,line_total)')
          .eq('assigned_provider_id', widget.providerId)
          .order('created_at', ascending: false).limit(500),
        widget.client.from('provider_financial_daily_reports').select()
          .eq('provider_id', widget.providerId)
          .order('report_date', ascending: false).limit(1000),
        widget.client.from('provider_financial_weekly_reports').select()
          .eq('provider_id', widget.providerId)
          .order('week_start', ascending: false).limit(500),
        widget.client.from('provider_financial_ledger')
          .select('order_id,customer_full_name,items_snapshot,service_value,dughry_rate,dughry_amount,order_created_at')
          .eq('provider_id', widget.providerId)
          .order('completed_at', ascending: false).limit(1000),
        widget.client.from('provider_financial_account_totals')
          .select().eq('provider_id', widget.providerId).maybeSingle(),
      ]);
      if (!mounted) return;
      final ledgerRows = (results[3] as List)
          .map((r) => Map<String, dynamic>.from(r as Map)).toList();
      final ledgerByOrder = <String, Map<String, dynamic>>{
        for (final row in ledgerRows) row['order_id'].toString(): row,
      };
      final orderRows = (results[0] as List)
          .map((r) => Map<String, dynamic>.from(r as Map)).toList();
      for (final order in orderRows) {
        final snapshot = ledgerByOrder[order['order_id']?.toString()];
        if (snapshot != null) order['financial_snapshot'] = snapshot;
      }
      setState(() {
        _orders = orderRows;
        _daily = (results[1] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _weekly = (results[2] as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
        _totals = results[4] == null ? null : Map<String, dynamic>.from(results[4] as Map);
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل كشف الحساب: ' + error.toString(); });
    }
  }

  double _sum(List<Map<String, dynamic>> rows, String key) =>
    rows.fold<double>(0, (s, r) => s + (double.tryParse(r[key]?.toString() ?? '') ?? 0));
  String _money(dynamic value) =>
    (double.tryParse(value?.toString() ?? '') ?? 0).toStringAsFixed(2) + ' ج.م';

  String _date(dynamic raw) {
    final value = DateTime.tryParse(raw?.toString() ?? '');
    if (value == null) return '—';
    final d = value.toLocal();
    return d.day.toString().padLeft(2, '0') + '/' +
      d.month.toString().padLeft(2, '0') + '/' + d.year.toString() + ' ' +
      d.hour.toString().padLeft(2, '0') + ':' + d.minute.toString().padLeft(2, '0');
  }

  bool _completed(Map<String, dynamic> o) =>
    o['delivery_status'] == 'delivered' && o['customer_received_at'] != null;

  String _state(Map<String, dynamic> o) {
    if (o['admin_approval_status'] == 'rejected' || o['status_text'] == 'مرفوض') return 'مرفوض';
    if (o['status_text'] == 'ملغي') return 'ملغي';
    if (_completed(o)) return 'مكتمل ومؤكد الاستلام';
    return o['status_text']?.toString() ?? 'قيد التنفيذ';
  }

  Widget _orderCard(Map<String, dynamic> o) {
    final done = _completed(o);
    final snapshot = o['financial_snapshot'] is Map
      ? Map<String, dynamic>.from(o['financial_snapshot'] as Map)
      : <String, dynamic>{};
    final snapshotItems = snapshot['items_snapshot'];
    final items = snapshotItems is List && snapshotItems.isNotEmpty
      ? snapshotItems.map((x) => Map<String, dynamic>.from(x as Map)).toList()
      : ((o['customer_order_items'] as List?)
          ?.map((x) => Map<String, dynamic>.from(x as Map)).toList() ?? []);
    final summary = o['summary_text']?.toString() ?? '';
    final customerName = snapshot['customer_full_name']?.toString().isNotEmpty == true
      ? snapshot['customer_full_name'].toString()
      : (o['customer_full_name']?.toString() ?? 'عميل دوجري');
    final orderValue = snapshot['service_value'] ?? o['total_amount'];
    final commissionValue = snapshot['dughry_amount'] ?? o['commission_amount'];
    final commissionRate = snapshot['dughry_rate'] ?? o['commission_rate'];
    final rejected = o['admin_approval_status'] == 'rejected' || o['status_text'] == 'مرفوض';
    return Container(
      margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: DughryColors.royalNavyDeep,
        borderRadius: BorderRadius.circular(11), border: Border.all(color: DughryColors.borderSubtle)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('طلب رقم ' + (o['order_id']?.toString() ?? ''),
            style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
          Text(_date(o['created_at']), style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
        ]),
        const SizedBox(height: 5),
        Text('العميل: ' + customerName + ' • ' + (o['governorate_ar']?.toString() ?? ''),
          style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
        if (summary.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5),
          child: Text(summary, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10))),
        if (items.isNotEmpty) ...[
          const SizedBox(height: 5),
          ...items.map((item) => Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('• ' + (item['product_name']?.toString() ?? 'صنف') +
              ' × ' + (item['quantity']?.toString() ?? '1') + ' — ' +
              _money(item['line_total'] ?? item['unit_price']),
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          )),
        ],
        const Divider(height: 16, color: DughryColors.borderSubtle),
        Row(children: [
          Expanded(child: Text(_state(o), style: TextStyle(
            color: done ? const Color(0xFF8FE0B8) : (rejected ? DughryColors.crimsonRed : DughryColors.goldBright),
            fontSize: 10, fontWeight: FontWeight.w800))),
          Text('قيمة الطلب: ' + _money(orderValue),
            style: const TextStyle(color: DughryColors.textLight, fontSize: 10, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        Text(done
          ? 'عمولة دوجري المستحقة: ' + _money(commissionValue) + ' (' + (commissionRate?.toString() ?? '0') + '%)'
          : 'عمولة دوجري: 0.00 ج.م — لا تُحتسب قبل اكتمال الطلب وتأكيد الاستلام',
          style: const TextStyle(color: DughryColors.goldBright, fontSize: 10, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _metric(String label, String value) => Container(
    width: 145, padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(color: DughryColors.royalNavyDeep,
      borderRadius: BorderRadius.circular(10), border: Border.all(color: DughryColors.borderSubtle)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 11)),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().toIso8601String().split('T').first;
    final todayRows = _daily.where((r) => r['report_date']?.toString() == today).toList();
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(widget.isAdmin ? 'حساب ' + widget.providerName : 'حسابك المالي',
          style: const TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14))),
        IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded, size: 19)),
      ]),
      if (_loading) const Center(child: Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator()))
      else if (_error != null) Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 11))
      else ...[
        Wrap(spacing: 7, runSpacing: 7, children: [
          _metric('قيمة الطلبات اليوم', _money(_sum(todayRows, 'service_value_total'))),
          _metric('عمولة اليوم', _money(_sum(todayRows, 'dughry_amount_total'))),
          _metric('إجمالي المستحق لدوجري', _money(_totals?['dughry_amount_total'])),
        ]),
        const SizedBox(height: 12),
        const Text('الكشف اليومي', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
        if (_daily.isEmpty) const Text('لا توجد طلبات مكتملة مؤكدة الاستلام حتى الآن.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10))
        else ..._daily.take(14).map((r) => Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(r['report_date'].toString() + ' • ' + (r['completed_services']?.toString() ?? '0') +
            ' طلب مكتمل • القيمة ' + _money(r['service_value_total']) + ' • المستحق ' + _money(r['dughry_amount_total']),
            style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        )),
        const Divider(height: 20, color: DughryColors.borderSubtle),
        const Text('الكشف الأسبوعي (من السبت إلى الجمعة)',
          style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
        if (_weekly.isEmpty) const Text('سيظهر الكشف بعد أول طلب مكتمل.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10))
        else ..._weekly.take(12).map((r) => Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text('بداية ' + r['week_start'].toString() + ' • ' + (r['completed_services']?.toString() ?? '0') +
            ' طلب • القيمة ' + _money(r['service_value_total']) + ' • عمولة مستحقة ' + _money(r['dughry_amount_total']),
            style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        )),
        const Divider(height: 20, color: DughryColors.borderSubtle),
        Text('سجل الطلبات — ' + _orders.length.toString() + ' طلب (يشمل كل الحالات)',
          style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
        if (_orders.isEmpty) const Text('لا توجد طلبات مسجلة لهذا الحساب.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10))
        else ..._orders.map(_orderCard),
        const SizedBox(height: 8),
        const Text('العميل يدفع لمقدم الخدمة مباشرة. إجمالي عمولة دوجري هو المستحق على مقدم الخدمة؛ لا يوجد تسجيل سداد أو تسوية داخل التطبيق حاليًا.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10, height: 1.5)),
      ],
    ]);
    if (widget.embedded) return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(color: DughryColors.royalNavyDeep,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .45))),
      child: body,
    );
    return SingleChildScrollView(padding: const EdgeInsets.all(13), child: body);
  }
}
