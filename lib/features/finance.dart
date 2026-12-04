part of dughry;

class _AdminFinancePanel extends StatefulWidget {
  const _AdminFinancePanel();
  @override
  State<_AdminFinancePanel> createState() => _AdminFinancePanelState();
}

class _AdminFinancePanelState extends State<_AdminFinancePanel> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weekly = [];

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    if (!DughryPortalStore.isAdminAuthenticated) return;
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final today = DateTime.now().toIso8601String().split('T').first;
      final dailyRows = await dughryAdminSupabase
          .from('provider_financial_daily_reports').select()
          .eq('report_date', today)
          .order('dughry_amount_total', ascending: false).limit(100);
      final weeklyRows = await dughryAdminSupabase
          .from('provider_financial_weekly_reports').select()
          .order('week_start', ascending: false).limit(100);
      if (!mounted) return;
      setState(() {
        _daily = (dailyRows as List).map((row) =>
            Map<String, dynamic>.from(row as Map)).toList();
        _weekly = (weeklyRows as List).map((row) =>
            Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'تعذر تحميل تقارير الحسابات: $error'; });
    }
  }

  double _sum(List<Map<String, dynamic>> rows, String key) =>
      rows.fold<double>(0, (total, row) =>
          total + (double.tryParse(row[key]?.toString() ?? '') ?? 0));
  String _money(double value) => '${value.toStringAsFixed(2)} ج.م';

  Widget _metric(String title, String value) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: DughryColors.royalNavyDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DughryColors.borderSubtle),
      ),
      child: Column(children: [
        Text(value, textAlign: TextAlign.center,
          style: const TextStyle(color: DughryColors.goldBright,
            fontSize: 13, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        Text(title, textAlign: TextAlign.center,
          style: const TextStyle(color: DughryColors.textSecondary, fontSize: 9)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final services = _daily.fold<int>(0, (sum, row) =>
        sum + (int.tryParse(row['completed_services']?.toString() ?? '') ?? 0));
    return Card(
      color: DughryColors.royalNavyCard,
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('الحسابات والمستحقات',
              style: TextStyle(color: DughryColors.goldBright,
                fontWeight: FontWeight.w900, fontSize: 15))),
            IconButton(onPressed: _refresh, tooltip: 'تحديث التقارير',
              icon: const Icon(Icons.refresh_rounded)),
          ]),
          const Text('تقارير تسجيلية للخدمات المكتملة ونسبة دوجري — بدون تحصيل أو دفع.',
            style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          const SizedBox(height: 10),
          if (_loading)
            const Center(child: Padding(
              padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed))
          else ...[
            const Text('ملخص اليوم', style: TextStyle(
              color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            Row(children: [
              _metric('الخدمات المكتملة', '$services'),
              _metric('قيمة الخدمات', _money(_sum(_daily, 'service_value_total'))),
              _metric('حصة دوجري', _money(_sum(_daily, 'dughry_amount_total'))),
            ]),
            const SizedBox(height: 12),
            if (_daily.isEmpty)
              const Text('لا توجد خدمات مكتملة مسجلة اليوم حتى الآن.',
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11))
            else
              ..._daily.map((row) => Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(color: DughryColors.royalNavyDeep,
                  borderRadius: BorderRadius.circular(10)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(row['provider_name']?.toString() ?? 'مقدم خدمة',
                    style: const TextStyle(color: DughryColors.textLight,
                      fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text('${row['provider_role'] ?? ''} • ${row['completed_services'] ?? 0} خدمة • نسبة دوجري ${row['dughry_rate'] ?? 0}%',
                    style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
                  Text('قيمة الخدمات: ${_money(double.tryParse(row['service_value_total']?.toString() ?? '') ?? 0)}  |  حصة دوجري: ${_money(double.tryParse(row['dughry_amount_total']?.toString() ?? '') ?? 0)}',
                    style: const TextStyle(color: DughryColors.goldBright, fontSize: 10)),
                ]),
              )),
            const Divider(height: 22, color: DughryColors.borderSubtle),
            const Text('تقرير الإقفال الأسبوعي — عرض فقط',
              style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
            if (_weekly.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 7),
                child: Text('سيظهر التقرير بعد تسجيل أول خدمة مكتملة.',
                  style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)))
            else
              ..._weekly.take(8).map((row) => Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text('${row['week_start']} • ${row['provider_name']} • ${row['completed_services']} خدمة • قيمة ${_money(double.tryParse(row['service_value_total']?.toString() ?? '') ?? 0)} • دوجري ${_money(double.tryParse(row['dughry_amount_total']?.toString() ?? '') ?? 0)}',
                  style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
              )),
            const SizedBox(height: 8),
            const Text('لا توجد أرصدة مدفوعة أو متبقية ولا أوامر تحصيل في هذه المرحلة.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          ],
        ]),
      ),
    );
  }
}

class _ProviderFinancePanel extends StatefulWidget {
  final String providerId;
  const _ProviderFinancePanel({required this.providerId});
  @override
  State<_ProviderFinancePanel> createState() => _ProviderFinancePanelState();
}

class _ProviderFinancePanelState extends State<_ProviderFinancePanel> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _today = [];
  List<Map<String, dynamic>> _daily = [];
  List<Map<String, dynamic>> _weekly = [];

  @override
  void initState() { super.initState(); _refresh(); }

  @override
  void didUpdateWidget(covariant _ProviderFinancePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.providerId != widget.providerId) _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final today = DateTime.now().toIso8601String().split('T').first;
      final todayRows = await dughrySupabase
          .from('provider_financial_daily_reports').select()
          .eq('provider_id', widget.providerId)
          .eq('report_date', today).limit(100);
      final dailyRows = await dughrySupabase
          .from('provider_financial_daily_reports').select()
          .eq('provider_id', widget.providerId)
          .order('report_date', ascending: false).limit(30);
      final weeklyRows = await dughrySupabase
          .from('provider_financial_weekly_reports').select()
          .eq('provider_id', widget.providerId)
          .order('week_start', ascending: false).limit(8);
      if (!mounted) return;
      setState(() {
        _today = (todayRows as List).map((row) =>
            Map<String, dynamic>.from(row as Map)).toList();
        _daily = (dailyRows as List).map((row) =>
            Map<String, dynamic>.from(row as Map)).toList();
        _weekly = (weeklyRows as List).map((row) =>
            Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'تعذر تحميل حسابك المالي: $error'; });
    }
  }

  double _sum(List<Map<String, dynamic>> rows, String key) =>
      rows.fold<double>(0, (total, row) =>
          total + (double.tryParse(row[key]?.toString() ?? '') ?? 0));
  String _money(double value) => '${value.toStringAsFixed(2)} ج.م';

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DughryColors.royalNavyDeep,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: DughryColors.goldPrimary.withValues(alpha: .45)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text('حسابك المالي',
            style: TextStyle(color: DughryColors.goldBright,
              fontWeight: FontWeight.w900, fontSize: 14))),
          IconButton(onPressed: _refresh, tooltip: 'تحديث الحساب',
            icon: const Icon(Icons.refresh_rounded, size: 19)),
        ]),
        const Text('هذا الحساب خاص بنشاطك وحدك. التقارير للمتابعة فقط.',
          style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          Text(_error!, style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 11))
        else if (_daily.isEmpty)
          const Text('ستظهر هنا خدماتك بعد اكتمال الخدمة وتأكيد العميل استلامها.',
            style: TextStyle(color: DughryColors.textSecondary, fontSize: 11))
        else ...[
          Text('قيمة خدمات اليوم: ${_money(_sum(_today, 'service_value_total'))}',
            style: const TextStyle(color: DughryColors.textLight, fontSize: 11)),
          Text('حصة دوجري اليوم: ${_money(_sum(_today, 'dughry_amount_total'))}',
            style: const TextStyle(color: DughryColors.goldBright,
              fontWeight: FontWeight.w800, fontSize: 12)),
          const Divider(height: 18, color: DughryColors.borderSubtle),
          const Text('التقرير اليومي', style: TextStyle(
            color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
          ..._daily.take(7).map((row) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${row['report_date']} • ${row['completed_services']} خدمة • ${_money(double.tryParse(row['service_value_total']?.toString() ?? '') ?? 0)} • دوجري ${row['dughry_rate']}% = ${_money(double.tryParse(row['dughry_amount_total']?.toString() ?? '') ?? 0)}',
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          )),
          const Divider(height: 18, color: DughryColors.borderSubtle),
          const Text('الإقفال الأسبوعي — تقرير فقط', style: TextStyle(
            color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
          ..._weekly.take(4).map((row) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${row['week_start']} • ${row['completed_services']} خدمة • حصة دوجري ${_money(double.tryParse(row['dughry_amount_total']?.toString() ?? '') ?? 0)}',
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
          )),
          const SizedBox(height: 6),
          const Text('لا يوجد دفع أو تحصيل أو تسوية مالية من داخل التطبيق حاليًا.',
            style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        ],
      ]),
    );
  }
}
