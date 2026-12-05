part of dughry;

class _DughryAdminFinancePanel extends StatefulWidget {
  const _DughryAdminFinancePanel();

  @override
  State<_DughryAdminFinancePanel> createState() => _DughryAdminFinancePanelState();
}

class _DughryAdminFinancePanelState extends State<_DughryAdminFinancePanel> {
  bool _loading = true;
  bool _closing = false;
  String? _error;
  List<Map<String, dynamic>> _accounts = [];
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weekly = [];
  List<Map<String, dynamic>> _closings = [];

  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'سجّل الدخول بحساب الإدارة المعتمد لعرض الحسابات المالية من الخادم.';
        });
      }
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final accountRows = await _client
          .from('provider_financial_account_totals')
          .select()
          .order('service_value_total', ascending: false);
      final dailyRows = await _client
          .from('provider_financial_daily_reports')
          .select()
          .order('report_date', ascending: false)
          .limit(50);
      final weeklyRows = await _client
          .from('provider_financial_weekly_reports')
          .select()
          .order('week_start', ascending: false)
          .limit(50);
      final closingRows = await _client
          .from('provider_financial_closings')
          .select()
          .order('closed_at', ascending: false)
          .limit(30);
      if (!mounted) return;
      setState(() {
        _accounts = (accountRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _daily = (dailyRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _weekly = (weeklyRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _closings = (closingRows as List)
            .map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل الحسابات المالية من الخادم: $error';
      });
    }
  }

  double _sum(String key) => _accounts.fold<double>(
      0, (sum, row) => sum + ((row[key] as num?)?.toDouble() ?? 0));

  int _count(String key) => _accounts.fold<int>(
      0, (sum, row) => sum + ((row[key] as num?)?.toInt() ?? 0));

  String _money(dynamic value) =>
      '${((value as num?)?.toDouble() ?? 0).toStringAsFixed(2)} ج.م';

  String _date(dynamic value) {
    if (value == null) return '—';
    final parsed = DateTime.tryParse(value.toString());
    if (parsed == null) return value.toString();
    final local = parsed.toLocal();
    return '${local.year.toString().padLeft(4, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.day.toString().padLeft(2, '0')}';
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'doctor': return 'طبيب';
      case 'technician': return 'فني';
      case 'merchant': return 'تاجر';
      default: return role ?? 'مقدم خدمة';
    }
  }

  Future<void> _showProviderDetails(Map<String, dynamic> account) async {
    final providerId = account['provider_id']?.toString();
    if (providerId == null || providerId.isEmpty) return;
    final future = _client
        .from('provider_financial_ledger')
        .select('order_id,provider_name,provider_role,service_summary,governorate_ar,service_value,dughry_rate,dughry_amount,completed_at,customer_full_name,items_snapshot')
        .eq('provider_id', providerId)
        .order('completed_at', ascending: false)
        .limit(100);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: Text(
          'حساب ${account['provider_name'] ?? 'مقدم الخدمة'}',
          style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900),
        ),
        content: SizedBox(
          width: 520,
          height: 460,
          child: FutureBuilder<List<dynamic>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('تعذر تحميل تفاصيل الحركات: ${snapshot.error}',
                    style: const TextStyle(color: Colors.orangeAccent));
              }
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) {
                return const Center(child: Text('لا توجد حركات مالية مسجلة.',
                    style: TextStyle(color: DughryColors.textSecondary)));
              }
              return ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, __) => const Divider(color: DughryColors.borderSubtle),
                itemBuilder: (context, index) {
                  final row = Map<String, dynamic>.from(rows[index] as Map);
                  final items = row['items_snapshot'];
                  final itemsText = items is List
                      ? items.map((item) {
                          if (item is Map) {
                            return '${item['product_name'] ?? 'صنف'} × ${item['quantity'] ?? 1}';
                          }
                          return item.toString();
                        }).join('، ')
                      : '';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('طلب ${row['order_id'] ?? '—'} • ${_date(row['completed_at'])}',
                          style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        '${row['service_summary'] ?? ''}\nالعميل: ${row['customer_full_name'] ?? '—'}'
                        '\n${row['governorate_ar'] ?? ''}'
                        '${itemsText.isEmpty ? '' : '\n$itemsText'}',
                        style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11, height: 1.45),
                      ),
                      const SizedBox(height: 4),
                      Wrap(spacing: 12, children: [
                        Text('قيمة الخدمة: ${_money(row['service_value'])}',
                            style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                        Text('نسبة دوجري: ${((row['dughry_rate'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}%',
                            style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                        Text('العمولة: ${_money(row['dughry_amount'])}',
                            style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900)),
                      ]),
                    ],
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('إغلاق')),
        ],
      ),
    );
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _weekStart() {
    final today = _today();
    final daysSinceSaturday = (today.weekday + 1) % 7;
    return today.subtract(Duration(days: daysSinceSaturday));
  }

  Future<void> _closePeriod(String type) async {
    if (!DughryPortalStore.isAdminAuthenticated || _closing) return;
    final start = type == 'daily' ? _today() : _weekStart();
    final end = type == 'daily' ? start : start.add(const Duration(days: 6));
    final label = type == 'daily'
        ? 'اليوم ${_date(start.toIso8601String())}'
        : 'الأسبوع من ${_date(start.toIso8601String())} إلى ${_date(end.toIso8601String())}';
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('تأكيد التأفيل المالي',
            style: TextStyle(color: DughryColors.silverBright)),
        content: Text(
          'سيتم حفظ تأفيل ${label} لكل مقدم خدمة لديه حركات مكتملة. لا يتم تنفيذ أي تحويل أو دفع أموال.',
          style: const TextStyle(color: DughryColors.textLight),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('تأكيد التأفيل')),
        ],
      ),
    );
    if (approved != true) return;
    setState(() => _closing = true);
    try {
      final result = await _client.rpc('close_provider_financial_period', params: {
        'p_period_type': type,
        'p_period_start': start.toIso8601String().substring(0, 10),
      });
      await _loadReports();
      if (mounted) {
        final count = (result as num?)?.toInt() ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(count > 0
              ? 'تم حفظ التأفيل بنجاح لعدد $count من مقدمي الخدمة.'
              : 'التأفيل محفوظ مسبقًا أو لا توجد حركات في هذه الفترة.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ التأفيل: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Widget _metric(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: DughryColors.royalNavyCard,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: DughryColors.borderSubtle),
      ),
      child: Row(children: [
        Icon(icon, color: DughryColors.goldBright, size: 21),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(color: DughryColors.silverBright,
              fontSize: 15, fontWeight: FontWeight.w900)),
          Text(title, style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        ])),
      ]),
    );
  }

  Widget _reportCard(Map<String, dynamic> row, {required bool weekly}) {
    final period = weekly ? row['week_start'] : row['report_date'];
    return Card(
      color: DughryColors.royalNavyCard,
      margin: const EdgeInsets.only(bottom: 7),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${row['provider_name'] ?? 'مقدم خدمة'} • ${_date(period)}',
              style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text('الطلبات المكتملة: ${row['completed_services'] ?? 0} • قيمة الخدمات: ${_money(row['service_value_total'])}',
              style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
          Text('عمولة دوجري: ${_money(row['dughry_amount_total'])} • مدفوع: ${row['confirmed_paid_orders'] ?? 0} • غير مدفوع: ${row['unpaid_orders'] ?? 0}',
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final serviceTotal = _sum('service_value_total');
    final commissionTotal = _sum('dughry_amount_total');
    final paidCommission = _sum('confirmed_paid_dughry_commission_total');
    final unpaidCommission = _sum('unpaid_dughry_commission_total');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const Expanded(child: Text('الحسابات المالية لمقدمي الخدمة',
              style: TextStyle(color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 14))),
          IconButton(onPressed: _loading ? null : _loadReports,
              tooltip: 'تحديث الحسابات',
              icon: const Icon(Icons.refresh_rounded, color: DughryColors.goldBright)),
        ]),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: DughryColors.royalNavyCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.orangeAccent),
          ),
          child: Text(_error!, style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
        ),
        if (!_loading && _error == null) ...[
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
            childAspectRatio: 2.55,
            children: [
              _metric('إجمالي قيمة الخدمات', _money(serviceTotal), Icons.receipt_long_rounded),
              _metric('إجمالي عمولة دوجري', _money(commissionTotal), Icons.payments_rounded),
              _metric('عمولة على مدفوع مؤكد', _money(paidCommission), Icons.verified_rounded),
              _metric('عمولة على غير مدفوع', _money(unpaidCommission), Icons.pending_actions_rounded),
            ],
          ),
          const SizedBox(height: 12),
          _sectionTitle('حساب كل مقدم خدمة'),
          if (_accounts.isEmpty)
            const Text('لا توجد حسابات مالية مسجلة حتى الآن.',
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          ..._accounts.map((account) => Card(
            color: DughryColors.royalNavyCard,
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(account['provider_name']?.toString() ?? 'مقدم خدمة',
                      style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900))),
                  Text(_roleLabel(account['provider_role']?.toString()),
                      style: const TextStyle(color: DughryColors.goldBright, fontSize: 10)),
                ]),
                const SizedBox(height: 5),
                Text('الخدمات المكتملة: ${account['completed_services'] ?? 0} • إجمالي القيمة: ${_money(account['service_value_total'])}',
                    style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
                Text('عمولة دوجري: ${_money(account['dughry_amount_total'])}',
                    style: const TextStyle(color: DughryColors.goldBright, fontSize: 11, fontWeight: FontWeight.w900)),
                Text('عمولة مدفوعة: ${_money(account['confirmed_paid_dughry_commission_total'])} • غير مدفوعة: ${_money(account['unpaid_dughry_commission_total'])}',
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                  onPressed: () => _showProviderDetails(account),
                  icon: const Icon(Icons.receipt_long_rounded, size: 17),
                  label: const Text('تفاصيل الحركات والطلبات'),
                )),
              ]),
            ),
          )),
          const SizedBox(height: 8),
          _sectionTitle('التأفيل اليومي والأسبوعي'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _closing ? null : () => _closePeriod('daily'),
              icon: const Icon(Icons.today_rounded),
              label: const Text('تأفيل اليوم'),
            ),
            OutlinedButton.icon(
              onPressed: _closing ? null : () => _closePeriod('weekly'),
              icon: const Icon(Icons.date_range_rounded),
              label: const Text('تأفيل الأسبوع'),
            ),
          ]),
          if (_closing) const LinearProgressIndicator(),
          if (_closings.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('لا توجد تأفيلات محفوظة بعد. استخدم زر التأفيل بعد مراجعة الحسابات.',
                  style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
            ),
          ..._closings.take(12).map((row) => Card(
            color: DughryColors.royalNavyCard,
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              title: Text('${row['provider_name'] ?? 'مقدم خدمة'} • ${row['period_type'] == 'daily' ? 'يومي' : 'أسبوعي'}',
                  style: const TextStyle(color: DughryColors.silverBright, fontSize: 11, fontWeight: FontWeight.w800)),
              subtitle: Text('${_date(row['period_start'])} إلى ${_date(row['period_end'])} • ${row['completed_orders'] ?? 0} طلب • عمولة ${_money(row['dughry_commission_total'])}',
                  style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
            ),
          )),
          const SizedBox(height: 8),
          _sectionTitle('التقارير اليومية'),
          if (_daily.isEmpty) const Text('لا توجد تقارير يومية.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          ..._daily.take(20).map((row) => _reportCard(row, weekly: false)),
          const SizedBox(height: 8),
          _sectionTitle('التقارير الأسبوعية'),
          if (_weekly.isEmpty) const Text('لا توجد تقارير أسبوعية.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          ..._weekly.take(20).map((row) => _reportCard(row, weekly: true)),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 12),
            child: Text('الأرقام تعرض قيمة الطلبات والعمولات المسجلة. لا تعني أن المبالغ غير المؤكدة تم تحصيلها أو دفعها.',
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 10, height: 1.4)),
          ),
        ],
      ],
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(top: 5, bottom: 8),
    child: Text(title, style: const TextStyle(
        color: DughryColors.goldBright, fontWeight: FontWeight.w900, fontSize: 13)),
  );
}
