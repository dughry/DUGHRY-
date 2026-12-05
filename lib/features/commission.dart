part of dughry;

class _DughryAdminCommissionPanel extends StatefulWidget {
  const _DughryAdminCommissionPanel();
  @override
  State<_DughryAdminCommissionPanel> createState() => _DughryAdminCommissionPanelState();
}

class _DughryAdminCommissionPanelState extends State<_DughryAdminCommissionPanel> {
  bool _loading = true, _saving = false;
  String? _error;
  final TextEditingController _searchController = TextEditingController();
  double _defaultRate = 0;
  List<Map<String, dynamic>> _providers = [];
  Map<String, double> _overrides = {};
  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      if (mounted) setState(() { _loading = false; _error = 'سجّل الدخول بحساب الإدارة المعتمد لإدارة النسب.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final settings = await _client.from('dughry_commission_settings').select('default_rate').eq('singleton', true).single();
      final search = _searchController.text.trim();
      final providerQuery = _client.from('registration_requests')
          .select('id,full_name,role,provider_type,status')
          .eq('status', 'active').inFilter('role', ['merchant', 'doctor', 'technician']);
      final providers = search.isEmpty
          ? await providerQuery.order('full_name').range(0, 99)
          : await providerQuery
              .or('full_name.ilike.%$search%,primary_detail.ilike.%$search%')
              .order('full_name').range(0, 99);
      final rates = await _client.from('provider_commission_rates').select('provider_id,rate');
      if (!mounted) return;
      setState(() {
        _defaultRate = (settings['default_rate'] as num?)?.toDouble() ?? 0;
        _providers = (providers as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _overrides = {for (final e in rates as List) (e as Map)['provider_id'].toString(): ((e['rate'] as num?)?.toDouble() ?? 0)};
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل نسب دوجري من الخادم: ' + e.toString(); });
    }
  }

  String _role(Map<String, dynamic> p) {
    switch ((p['provider_type'] ?? p['role']).toString()) {
      case 'doctor': return 'طبيب';
      case 'technician': return 'فني';
      default: return 'تاجر / مقدم خدمة';
    }
  }

  Future<double?> _askRate(String title, double current) async {
    final c = TextEditingController(text: current.toStringAsFixed(2));
    final result = await showDialog<double>(context: context, builder: (d) => AlertDialog(
      backgroundColor: DughryColors.royalNavyCard,
      title: Text(title, style: const TextStyle(color: DughryColors.silverBright)),
      content: TextField(controller: c, autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'النسبة المتفق عليها', suffixText: '%', helperText: 'من 0 إلى 100')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('إلغاء')),
        FilledButton(onPressed: () {
          final v = double.tryParse(c.text.trim());
          if (v != null && v >= 0 && v <= 100) Navigator.pop(d, v);
        }, child: const Text('حفظ النسبة')),
      ],
    ));
    c.dispose();
    return result;
  }

  Future<void> _editDefault() async {
    final rate = await _askRate('النسبة الافتراضية لدوجري', _defaultRate);
    if (rate == null) return;
    setState(() => _saving = true);
    try {
      await _client.from('dughry_commission_settings').update({
        'default_rate': rate, 'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': _client.auth.currentUser?.id,
      }).eq('singleton', true);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ النسبة الافتراضية.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ النسبة: ' + e.toString())));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _editProvider(Map<String, dynamic> p) async {
    final id = p['id'].toString();
    final rate = await _askRate('نسبة دوجري لـ ' + (p['full_name']?.toString() ?? 'مقدم الخدمة'), _overrides[id] ?? _defaultRate);
    if (rate == null) return;
    setState(() => _saving = true);
    try {
      await _client.from('provider_commission_rates').upsert({
        'provider_id': id, 'rate': rate,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': _client.auth.currentUser?.id,
      });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ النسبة الخاصة بمقدم الخدمة.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ النسبة: ' + e.toString())));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _resetProvider(Map<String, dynamic> p) async {
    setState(() => _saving = true);
    try {
      await _client.from('provider_commission_rates').delete().eq('provider_id', p['id'].toString());
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('عاد مقدم الخدمة إلى النسبة الافتراضية.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إلغاء النسبة الخاصة: ' + e.toString())));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    if (_error != null) return Card(color: DughryColors.royalNavyCard, child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_error!, style: const TextStyle(color: DughryColors.textLight)),
        OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
      ])));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(color: DughryColors.royalNavyCard, child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('النسبة الافتراضية لدوجري', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 6),
          Text(_defaultRate.toStringAsFixed(2) + '%', style: const TextStyle(color: DughryColors.goldBright, fontSize: 28, fontWeight: FontWeight.w900)),
          const Text('تبدأ من 0% وتُطبق على الطلبات الجديدة التي ليس لها اتفاق خاص.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: _saving ? null : _editDefault, icon: const Icon(Icons.percent_rounded), label: const Text('تعديل النسبة الافتراضية')),
        ]))),
      const SizedBox(height: 12),
      const Text('النسب الخاصة بمقدمي الخدمة', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w900, fontSize: 15)),
      const Padding(padding: EdgeInsets.only(top: 4, bottom: 8), child: Text('حدد نسبة مختلفة حسب الاتفاق مع كل تاجر أو طبيب أو فني. يمكنك إرجاعه للنسبة الافتراضية.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 11))),
      Card(color: DughryColors.royalNavyCard, child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('ابحث عن التاجر أو مقدم الخدمة', style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            style: const TextStyle(color: DughryColors.textLight),
            decoration: const InputDecoration(
              hintText: 'اكتب اسم التاجر أو المطعم مثل Ahmed',
              prefixIcon: Icon(Icons.search),
              filled: true,
            ),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: _loading || _saving ? null : _load,
              icon: const Icon(Icons.search), label: const Text('بحث'),
            )),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _loading || _saving ? null : () {
                _searchController.clear();
                _load();
              },
              child: const Text('مسح'),
            ),
          ]),
          const SizedBox(height: 4),
          const Text('يتم البحث في سجلات الخادم مباشرة. عند ترك البحث فارغًا تظهر أول 100 نتيجة.', style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
        ]),
      )),
      const SizedBox(height: 8),
      if (_providers.isEmpty) Text(
        _searchController.text.trim().isEmpty
            ? 'لا يوجد مقدمو خدمة نشطون في أول النتائج.'
            : 'لا توجد نتيجة مطابقة. جرّب كتابة الاسم كما هو مسجل.',
        style: const TextStyle(color: DughryColors.textSecondary),
      ),
      ..._providers.map((p) {
        final id = p['id'].toString(), custom = _overrides.containsKey(id);
        final rate = _overrides[id] ?? _defaultRate;
        return Card(color: DughryColors.royalNavyCard, child: ListTile(
          title: Text(p['full_name']?.toString() ?? 'مقدم خدمة', style: const TextStyle(color: DughryColors.textLight, fontWeight: FontWeight.w800)),
          subtitle: Text(_role(p) + ' • ' + (custom ? 'نسبة خاصة: ' : 'النسبة الافتراضية: ') + rate.toStringAsFixed(2) + '%', style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
          trailing: PopupMenuButton<String>(enabled: !_saving, onSelected: (v) {
            if (v == 'edit') _editProvider(p);
            if (v == 'default') _resetProvider(p);
          }, itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('تحديد نسبة خاصة')),
            if (custom) const PopupMenuItem(value: 'default', child: Text('استخدام النسبة الافتراضية')),
          ], icon: const Icon(Icons.more_vert, color: DughryColors.goldBright)),
        ));
      }),
      if (_saving) const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _saving ? null : _load, icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة'))),
    ]);
  }
}
