part of dughry;

// Admin-controlled commission announcements. Uses the existing notification
// event type so no database enum/constraint change is needed.
Future<List<String>> _activeCommissionUserIds(
  SupabaseClient client,
  Iterable<String> providerIds,
) async {
  final ids = providerIds.toSet()..removeWhere((id) => id.trim().isEmpty);
  if (ids.isEmpty) return [];
  final rows = await client.from('registration_requests')
      .select('id,user_id')
      .inFilter('id', ids.toList())
      .eq('status', 'active')
      .not('user_id', 'is', null);
  return (rows as List)
      .map((row) => (row as Map)['user_id']?.toString() ?? '')
      .where((id) => id.isNotEmpty)
      .toSet()
      .toList();
}

Future<int> _notifyCommissionUpdate(
  SupabaseClient client, {
  required Iterable<String> recipientUserIds,
  required String categoryId,
  required String title,
  required double rate,
  required bool enabled,
  String? effectiveAt,
}) async {
  final ids = recipientUserIds.toSet()..removeWhere((id) => id.trim().isEmpty);
  if (ids.isEmpty) return 0;
  final body = enabled
      ? 'أعلنت إدارة دوجري عمولة بنسبة ${rate.toStringAsFixed(2)}% على الطلبات الجديدة ${effectiveAt == null ? "من الآن" : "اعتبارًا من التاريخ المعلن"}. لا يوجد قبول أو رفض للنسبة داخل التطبيق؛ يمكنك الاستمرار أو التوقف عن استخدام دوجري.'
      : 'أعلنت إدارة دوجري إيقاف العمولة على الطلبات الجديدة حتى إشعار آخر. لا يوجد قبول أو رفض للنسبة داخل التطبيق؛ يمكنك الاستمرار أو التوقف عن استخدام دوجري.';
  try {
    await client.from('in_app_notifications').insert(ids.map((id) => {
      'event_type': 'order_status_update',
      'title': title,
      'body': body,
      'entity_table': 'commission_settings',
      'entity_id': categoryId,
      'audience': 'user',
      'recipient_user_id': id,
      'metadata': {
        'category_id': categoryId,
        'commission_rate': rate,
        'commission_enabled': enabled,
        'effective_at': effectiveAt,
        'notice_type': 'commission_update',
        'provider_can_accept_or_reject': false,
      },
    }).toList());
    return ids.length;
  } catch (_) {
    return -1;
  }
}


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
      final departmentRows = await _client.from('provider_directory')
          .select('provider_id').inFilter('category_key', ['restaurants', 'supermarkets', 'clothing', 'electrical_appliances', 'spare_parts', 'home_tools']);
      final productDepartmentProviderIds = (departmentRows as List)
          .map((row) => (row as Map)['provider_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet();
      final search = _searchController.text.trim();
      final providerQuery = _client.from('registration_requests')
          .select('id,full_name,store_name,primary_detail,role,provider_type,status')
          .eq('status', 'active').inFilter('role', ['merchant', 'doctor', 'technician']);
      final providers = search.isEmpty
          ? await providerQuery.order('full_name').range(0, 99)
          : await providerQuery
              .or('full_name.ilike.%$search%,store_name.ilike.%$search%,primary_detail.ilike.%$search%')
              .order('full_name').range(0, 99);
      final rates = await _client.from('provider_commission_rates').select('provider_id,rate');
      if (!mounted) return;
      setState(() {
        _defaultRate = (settings['default_rate'] as num?)?.toDouble() ?? 0;
        _providers = (providers as List).map((e) => Map<String, dynamic>.from(e as Map))
            .where((provider) => provider['provider_type'] != 'restaurantOwner' && provider['provider_type'] != 'supermarketOwner' && provider['provider_type'] != 'clothingShopOwner' && provider['provider_type'] != 'electricalApplianceShopOwner' && provider['provider_type'] != 'sparePartsShopOwner' && provider['provider_type'] != 'homeToolsShopOwner' && !productDepartmentProviderIds.contains(provider['id'].toString()))
            .toList();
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
      case 'clothingShopOwner': return 'صاحب متجر ملابس';
      case 'electricalApplianceShopOwner': return 'صاحب متجر أجهزة كهربائية';
      case 'sparePartsShopOwner': return 'صاحب متجر قطع غيار';
      case 'homeToolsShopOwner': return 'صاحب متجر أدوات منزلية';
      default: return 'تاجر / مقدم خدمة';
    }
  }

  Future<double?> _askRate(String title, double current) async {
    final c = TextEditingController(text: current.toStringAsFixed(2));
    final result = await showDialog<double>(context: context, builder: (d) => AlertDialog(
      backgroundColor: DughryColors.beigeSurface,
      title: Text(title, style: const TextStyle(color: DughryColors.inkText)),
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
      final affectedProviderIds = _providers
          .where((provider) => provider['provider_type'] != 'transportProvider' &&
              provider['provider_type'] != 'hotelOwner')
          .map((provider) => provider['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty && !_overrides.containsKey(id))
          .toList();
      final recipientIds = await _activeCommissionUserIds(_client, affectedProviderIds);
      await _notifyCommissionUpdate(
        _client,
        recipientUserIds: recipientIds,
        categoryId: 'professional_services',
        title: 'إعلان عمولة الخدمات المهنية',
        rate: rate,
        enabled: rate > 0,
      );
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ النسبة الافتراضية.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ النسبة: ' + e.toString())));
    } finally { if (mounted) setState(() => _saving = false); }
  }

  Future<void> _editProvider(Map<String, dynamic> p) async {
    final id = p['id'].toString();
    final providerName = p['store_name']?.toString().trim().isNotEmpty == true ? p['store_name'].toString() : (p['full_name']?.toString() ?? 'مقدم الخدمة');
    final rate = await _askRate('نسبة دوجري لـ ' + providerName, _overrides[id] ?? _defaultRate);
    if (rate == null) return;
    setState(() => _saving = true);
    try {
      await _client.from('provider_commission_rates').upsert({
        'provider_id': id, 'rate': rate,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'updated_by': _client.auth.currentUser?.id,
      });
      if (p['provider_type'] != 'transportProvider' && p['provider_type'] != 'hotelOwner') {
        final recipientIds = await _activeCommissionUserIds(_client, [id]);
        await _notifyCommissionUpdate(
          _client,
          recipientUserIds: recipientIds,
          categoryId: 'professional_services',
          title: 'تحديث عمولة دوجري',
          rate: rate,
          enabled: rate > 0,
        );
      }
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
      if (p['provider_type'] != 'transportProvider') {
        final recipientIds = await _activeCommissionUserIds(_client, [p['id'].toString()]);
        await _notifyCommissionUpdate(
          _client,
          recipientUserIds: recipientIds,
          categoryId: 'professional_services',
          title: 'تحديث عمولة دوجري',
          rate: _defaultRate,
          enabled: _defaultRate > 0,
        );
      }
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
    if (_error != null) return Card(color: DughryColors.beigeSurface, child: Padding(
      padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_error!, style: const TextStyle(color: DughryColors.inkText)),
        OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
      ])));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(16), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('النسبة الافتراضية لدوجري', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 6),
          Text(_defaultRate.toStringAsFixed(2) + '%', style: const TextStyle(color: DughryColors.goldBright, fontSize: 28, fontWeight: FontWeight.w900)),
          const Text('تبدأ من 0% وتُطبق على الطلبات الجديدة التي ليس لها اتفاق خاص.', style: TextStyle(color: DughryColors.inkText, fontSize: 11)),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: _saving ? null : _editDefault, icon: const Icon(Icons.percent_rounded), label: const Text('تعديل النسبة الافتراضية')),
        ]))),
      const SizedBox(height: 12),
      const Text('النسب الخاصة بمقدمي الخدمة', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 15)),
      const Padding(padding: EdgeInsets.only(top: 4, bottom: 8), child: Text('حدد نسبة مختلفة حسب الاتفاق مع كل تاجر أو طبيب أو فني. يمكنك إرجاعه للنسبة الافتراضية.', style: TextStyle(color: DughryColors.inkText, fontSize: 11))),
      Card(color: DughryColors.beigeSurface, child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('ابحث عن التاجر أو مقدم الخدمة', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _load(),
            style: const TextStyle(color: DughryColors.inkText),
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
          const Text('يتم البحث في سجلات الخادم مباشرة. عند ترك البحث فارغًا تظهر أول 100 نتيجة.', style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
        ]),
      )),
      const SizedBox(height: 8),
      if (_providers.isEmpty) Text(
        _searchController.text.trim().isEmpty
            ? 'لا يوجد مقدمو خدمة نشطون في أول النتائج.'
            : 'لا توجد نتيجة مطابقة. جرّب كتابة الاسم كما هو مسجل.',
        style: const TextStyle(color: DughryColors.inkText),
      ),
      ..._providers.map((p) {
        final id = p['id'].toString(), custom = _overrides.containsKey(id);
        final rate = _overrides[id] ?? _defaultRate;
        return Card(color: DughryColors.beigeSurface, child: ListTile(
          title: Text(p['store_name']?.toString().trim().isNotEmpty == true ? p['store_name'].toString() : (p['full_name']?.toString() ?? 'مقدم خدمة'), style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800)),
          subtitle: Text(_role(p) + ' • ' + (custom ? 'نسبة خاصة: ' : 'النسبة الافتراضية: ') + rate.toStringAsFixed(2) + '%', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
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

/// One mandatory restaurant-wide rate, isolated from all other provider rates.
class _DughryRestaurantCommissionPanel extends StatefulWidget {
  const _DughryRestaurantCommissionPanel();

  @override
  State<_DughryRestaurantCommissionPanel> createState() => _DughryRestaurantCommissionPanelState();
}

class _DughryRestaurantCommissionPanelState extends State<_DughryRestaurantCommissionPanel> {
  bool _loading = true, _saving = false, _enabled = false;
  double _rate = 0;
  DateTime? _effectiveAt;
  String? _error;
  final TextEditingController _rateController = TextEditingController();
  List<Map<String, dynamic>> _history = [];
  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated) {
      if (mounted) setState(() { _loading = false; _error = 'سجّل الدخول بحساب الإدارة لإدارة نسبة المطاعم.'; });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final settings = await _client.from('restaurant_commission_settings')
          .select('commission_enabled,commission_rate,effective_at')
          .eq('singleton', true).single();
      final history = await _client.from('restaurant_commission_history')
          .select('commission_enabled,commission_rate,effective_at,changed_at,note')
          .order('changed_at', ascending: false).limit(10);
      if (!mounted) return;
      setState(() {
        _enabled = settings['commission_enabled'] as bool? ?? false;
        _rate = (settings['commission_rate'] as num?)?.toDouble() ?? 0;
        _rateController.text = _rate.toStringAsFixed(2);
        _effectiveAt = settings['effective_at'] == null
            ? null : DateTime.tryParse(settings['effective_at'].toString())?.toLocal();
        _history = (history as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل إعدادات عمولة المطاعم: ' + error.toString(); });
    }
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'لم يُحدد بعد';
    return date.year.toString().padLeft(4, '0') + '-' +
        date.month.toString().padLeft(2, '0') + '-' +
        date.day.toString().padLeft(2, '0');
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context, initialDate: _effectiveAt ?? now,
      firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 10),
      helpText: 'تاريخ بدء تطبيق النسبة على الطلبات الجديدة',
    );
    if (picked != null && mounted) {
      setState(() => _effectiveAt = DateTime(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _save() async {
    final rate = double.tryParse(_rateController.text.trim().replaceAll(',', '.'));
    if (rate == null || rate < 0 || rate > 100) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل نسبة صحيحة من 0 إلى 100%.')));
      return;
    }
    if (_enabled && _effectiveAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حدد تاريخ بدء التطبيق قبل تفعيل العمولة.')));
      return;
    }
    setState(() => _saving = true);
    try {
      final effectiveUtc = _effectiveAt?.toUtc().toIso8601String();
      final nowUtc = DateTime.now().toUtc().toIso8601String();
      await _client.from('restaurant_commission_settings').upsert({
        'singleton': true, 'commission_enabled': _enabled, 'commission_rate': rate,
        'effective_at': effectiveUtc, 'updated_at': nowUtc,
        'updated_by': _client.auth.currentUser?.id,
      });
      await _client.from('restaurant_commission_history').insert({
        'commission_enabled': _enabled, 'commission_rate': rate,
        'effective_at': effectiveUtc, 'changed_at': nowUtc,
        'changed_by': _client.auth.currentUser?.id,
        'note': _enabled ? 'نسبة موحدة إلزامية لجميع المطاعم' : 'الفترة المجانية / العمولة متوقفة',
      });

      final restaurants = await _client.from('registration_requests').select('user_id')
          .eq('role', 'merchant').eq('provider_type', 'restaurantOwner')
          .eq('status', 'active').not('user_id', 'is', null);
      final userIds = (restaurants as List)
          .map((row) => (row as Map)['user_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty).toSet();
      var announcementResult = 'تم حفظ النسبة الموحدة؛ لا توجد مطاعم نشطة لإرسال الإعلان إليها حاليًا.';
      if (userIds.isNotEmpty) {
        final body = _enabled
            ? 'تم تحديد نسبة دوجري الموحدة للمطاعم: ' + rate.toStringAsFixed(2) +
              '%. يبدأ التطبيق على الطلبات الجديدة من ' + _dateLabel(_effectiveAt) +
              '. لا توجد نسب فردية.'
            : 'فترة المطاعم الحالية مجانية، وعمولة دوجري متوقفة حتى إشعار آخر.';
        try {
          await _client.from('in_app_notifications').insert(userIds.map((id) => {
            'event_type': 'order_status_update',
            'title': 'إعلان نسبة دوجري للمطاعم',
            'body': body,
            'entity_table': 'restaurant_commission_settings',
            'entity_id': 'global',
            'audience': 'user',
            'recipient_user_id': id,
            'metadata': {
              'category_id': 'restaurants', 'commission_rate': rate,
              'commission_enabled': _enabled, 'effective_at': effectiveUtc,
            },
          }).toList());
          announcementResult = 'تم حفظ النسبة الموحدة وإرسال الإعلان إلى ' +
              userIds.length.toString() + ' مطعم نشط.';
        } catch (notificationError) {
          announcementResult = 'تم حفظ النسبة، لكن تعذر إرسال الإعلان: ' +
              notificationError.toString();
        }
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(announcementResult)),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر حفظ إعدادات عمولة المطاعم: ' + error.toString())),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() { _rateController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
    if (_error != null) return Card(
      color: DughryColors.beigeSurface,
      child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_error!, style: const TextStyle(color: DughryColors.inkText)),
          TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
        ],
      )),
    );
    return Card(
      color: DughryColors.beigeSurface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('نظام عمولة المطاعم الموحد',
            style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          const SizedBox(height: 5),
          const Text(
            'نسبة واحدة إلزامية على جميع المطاعم. لا توجد نسبة فردية ولا زر قبول أو رفض للنسبة. تبدأ الفترة المجانية والعمولة لا تُحسب خلالها.',
            style: TextStyle(color: DughryColors.inkText, fontSize: 11, height: 1.5)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تفعيل عمولة المطاعم'),
            subtitle: Text(_enabled ? 'تُطبق بعد تاريخ البدء المحدد' : 'الفترة المجانية / العمولة متوقفة'),
            value: _enabled,
            onChanged: _saving ? null : (value) => setState(() => _enabled = value),
          ),
          TextField(
            controller: _rateController, enabled: !_saving,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'النسبة العامة لكل المطاعم', suffixText: '%',
              helperText: 'من 0 إلى 100 — نفس النسبة على كل المطاعم'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('تاريخ بدء التطبيق'),
            subtitle: Text(_dateLabel(_effectiveAt)),
            trailing: const Icon(Icons.calendar_month, color: DughryColors.goldBright),
            onTap: _saving ? null : _chooseDate,
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_rounded),
            label: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ النسبة وإعلانها للمطاعم النشطة'),
          ),
          if (_saving) const LinearProgressIndicator(),
          const Divider(height: 24),
          const Text('سجل تغييرات نسبة المطاعم',
            style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
          if (_history.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('لا توجد تغييرات مسجلة بعد.', style: TextStyle(color: DughryColors.inkText))),
          ..._history.map((entry) {
            final changed = DateTime.tryParse(entry['changed_at']?.toString() ?? '')?.toLocal();
            final date = changed == null ? '—' : changed.toString().substring(0, 16);
            final active = entry['commission_enabled'] == true;
            final value = (entry['commission_rate'] as num?)?.toDouble() ?? 0;
            final start = entry['effective_at'] == null
                ? 'غير محدد'
                : _dateLabel(DateTime.tryParse(entry['effective_at'].toString())?.toLocal());
            return ListTile(
              dense: true, contentPadding: EdgeInsets.zero,
              title: Text(active ? 'عمولة مفعلة: ' + value.toStringAsFixed(2) + '%' : 'العمولة متوقفة — فترة مجانية'),
              subtitle: Text('سُجل: ' + date + ' • يبدأ: ' + start),
            );
          }),
        ]),
      ),
    );
  }
}


/// Restaurant accounts are managed here, independently from the general
/// provider directory. Only registrations explicitly typed as restaurantOwner
/// are included.
class _DughryRestaurantAccountsPanel extends StatefulWidget {
  const _DughryRestaurantAccountsPanel();

  @override
  State<_DughryRestaurantAccountsPanel> createState() =>
      _DughryRestaurantAccountsPanelState();
}

class _DughryRestaurantAccountsPanelState
    extends State<_DughryRestaurantAccountsPanel> {
  bool _loading = true;
  final Set<String> _busyIds = {};
  final TextEditingController _searchController = TextEditingController();
  String _selectedGovernorate = 'الكل';
  String _selectedStatus = 'الكل';
  String? _error;
  List<Map<String, dynamic>> _accounts = [];
  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (!DughryPortalStore.isAdminAuthenticated ||
        DughryPortalStore.isAdminPreviewSession) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'إدارة حسابات المطاعم تحتاج جلسة إدارة موثقة.';
      });
      return;
    }
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      // Restaurant classification is shared by the provider directory and
      // the legacy registration taxonomy. Include pending legacy applications
      // as well as active providers, so no restaurant disappears from admin.
      final rows = await _client.from('registration_requests')
          .select('id,full_name,phone,email,governorate_ar,address_or_center,primary_detail,status,created_at,accepted_contract,contract_version,accepted_at,profile_image_path,business_image_path')
          .eq('role', 'merchant')
          .or('provider_type.eq.restaurantOwner,primary_detail.eq.مطاعم ووجبات,primary_detail.eq.صاحب مطعم')
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _accounts = (rows as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تحميل حسابات المطاعم: $error';
      });
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'active': return 'نشط';
      case 'suspended': return 'موقوف';
      case 'rejected': return 'مرفوض';
      case 'hidden': return 'مخفي';
      default: return 'بانتظار المراجعة';
    }
  }

  Future<void> _setStatus(Map<String, dynamic> account, String next) async {
    final id = account['id']?.toString() ?? '';
    final current = account['status']?.toString() ?? '';
    if (id.isEmpty || _busyIds.contains(id)) return;
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('سجّل الدخول بحساب الإدارة قبل تعديل حساب المطعم.')));
      return;
    }
    if (next == 'active' &&
        (account['accepted_contract'] != true ||
         (account['contract_version']?.toString().trim().isNotEmpty ?? false) == false ||
         account['accepted_at'] == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لا يمكن اعتماد المطعم قبل تسجيل موافقة العقد وإصداره وتاريخ الموافقة.')));
      return;
    }
    setState(() => _busyIds.add(id));
    try {
      final changed = await _client.from('registration_requests')
          .update({'status': next}).eq('id', id).eq('role', 'merchant')
          .eq('provider_type', 'restaurantOwner').eq('status', current).select('id');
      if ((changed as List).isEmpty) throw StateError('تغيرت حالة الحساب. حدّث القائمة وحاول مرة أخرى.');
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(next == 'active' ? 'تم اعتماد حساب المطعم.' :
          next == 'rejected' ? 'تم رفض طلب المطعم.' :
          next == 'suspended' ? 'تم إيقاف حساب المطعم.' : 'تمت إعادة تفعيل حساب المطعم.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحديث حساب المطعم: $error')));
    } finally {
      if (mounted) setState(() => _busyIds.remove(id));
    }
  }

  Future<void> _showDetails(Map<String, dynamic> account) async {
    final id = account['id']?.toString() ?? '';
    if (id.isEmpty) return;
    try {
      final results = await Future.wait([
        _client.from('provider_directory')
          .select('display_name,governorate_ar,center_ar,category_key,primary_detail,status')
          .eq('provider_id', id).maybeSingle(),
        _client.from('provider_catalog_items')
          .select('id,name,description,price,unit_label,image_url,status,created_at')
          .eq('provider_id', id).order('created_at', ascending: false),
      ]);
      if (!mounted) return;
      final directory = results[0] as Map<String, dynamic>?;
      final catalog = (results[1] as List)
          .map((row) => Map<String, dynamic>.from(row as Map)).toList();
      await showModalBottomSheet<void>(
        context: context, isScrollControlled: true,
        backgroundColor: DughryColors.beigeSurface,
        builder: (sheetContext) => SafeArea(
          child: FractionallySizedBox(heightFactor: 0.88,
            child: Padding(padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Expanded(child: Text('الملف التفصيلي للمطعم',
                    style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 17))),
                  IconButton(onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close, color: DughryColors.inkText)),
                ]),
                const Divider(),
                Expanded(child: ListView(children: [
                  Text(account['full_name']?.toString() ?? 'مطعم بدون اسم',
                    style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900, fontSize: 16)),
                  _detailLine('رقم الحساب', id),
                  _detailLine('الهاتف', account['phone']?.toString()),
                  _detailLine('البريد', account['email']?.toString()),
                  _detailLine('المحافظة', account['governorate_ar']?.toString()),
                  _detailLine('العنوان / المركز', account['address_or_center']?.toString()),
                  _detailLine('النشاط', account['primary_detail']?.toString()),
                  _detailLine('الحالة', _statusLabel(account['status']?.toString() ?? '')),
                  _detailLine('موافقة العقد', account['accepted_contract'] == true ? 'موافق عليه' : 'غير مسجل'),
                  _detailLine('إصدار العقد', account['contract_version']?.toString()),
                  _detailLine('تاريخ الموافقة', account['accepted_at']?.toString()),
                  const Divider(height: 24),
                  const Text('بيانات دليل مقدمي الخدمة',
                    style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                  _detailLine('الاسم الظاهر', directory?['display_name']?.toString()),
                  _detailLine('المحافظة', directory?['governorate_ar']?.toString()),
                  _detailLine('المركز', directory?['center_ar']?.toString()),
                  _detailLine('القسم', directory?['category_key']?.toString()),
                  _detailLine('حالة الظهور', directory?['status']?.toString()),
                  const Divider(height: 24),
                  const Text('قائمة المنتجات والأصناف',
                    style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
                  if (catalog.isEmpty)
                    const Padding(padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('لا توجد أصناف مسجلة لهذا المطعم حتى الآن.',
                        style: TextStyle(color: DughryColors.inkText))),
                  _DughryRestaurantCatalogManager(providerId: id, initialItems: catalog),
                ])),
              ]),
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر فتح الملف التفصيلي للمطعم: $error')));
    }
  }

  Widget _detailLine(String label, String? value) {
    final clean = value?.trim();
    return Padding(padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 116, child: Text(label,
          style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w800, fontSize: 11))),
        Expanded(child: Text(clean == null || clean.isEmpty ? '—' : clean,
          style: const TextStyle(color: DughryColors.inkText, fontSize: 11))),
      ]));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Padding(padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()));
    if (_error != null) return Card(
      color: DughryColors.beigeSurface,
      child: Padding(padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_error!, style: const TextStyle(color: DughryColors.inkText)),
          TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
        ])));
    final pending = _accounts.where((row) => row['status'] == 'pendingAdmin').length;
    final active = _accounts.where((row) => row['status'] == 'active').length;
    final governorates = <String>{'الكل'};
    for (final account in _accounts) {
      final value = account['governorate_ar']?.toString().trim() ?? '';
      if (value.isNotEmpty) governorates.add(value);
    }
    final query = _searchController.text.trim().toLowerCase();
    final filtered = _accounts.where((account) {
      final name = (account['full_name']?.toString() ?? '').toLowerCase();
      final phone = (account['phone']?.toString() ?? '').toLowerCase();
      final address = (account['address_or_center']?.toString() ?? '').toLowerCase();
      final gov = account['governorate_ar']?.toString() ?? '';
      final status = account['status']?.toString() ?? '';
      final matchesQuery = query.isEmpty || name.contains(query) || phone.contains(query) || address.contains(query);
      final matchesGov = _selectedGovernorate == 'الكل' || gov == _selectedGovernorate;
      final matchesStatus = _selectedStatus == 'الكل' ||
        (_selectedStatus == 'نشط' && status == 'active') ||
        (_selectedStatus == 'بانتظار المراجعة' && status == 'pendingAdmin') ||
        (_selectedStatus == 'موقوف' && status == 'suspended') ||
        (_selectedStatus == 'مرفوض' && status == 'rejected') ||
        (_selectedStatus == 'مخفي' && status == 'hidden');
      return matchesQuery && matchesGov && matchesStatus;
    }).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: Text('حسابات المطاعم',
          style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900))),
        TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('تحديث')),
      ]),
      Text('الإجمالي: ${_accounts.length} • النشطة: ${active} • بانتظار المراجعة: ${pending}',
        style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
      const SizedBox(height: 8),
      TextField(controller: _searchController, onChanged: (_) => setState(() {}),
        style: const TextStyle(color: DughryColors.inkText),
        decoration: const InputDecoration(labelText: 'بحث باسم المطعم أو الهاتف أو العنوان',
          prefixIcon: Icon(Icons.search), isDense: true)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: DropdownButtonFormField<String>(
          value: governorates.contains(_selectedGovernorate) ? _selectedGovernorate : 'الكل',
          decoration: const InputDecoration(labelText: 'المحافظة', isDense: true),
          items: governorates.map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
          onChanged: (value) => setState(() => _selectedGovernorate = value ?? 'الكل'))),
        const SizedBox(width: 8),
        Expanded(child: DropdownButtonFormField<String>(
          value: _selectedStatus,
          decoration: const InputDecoration(labelText: 'الحالة', isDense: true),
          items: const ['الكل','نشط','بانتظار المراجعة','موقوف','مرفوض','مخفي']
            .map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
          onChanged: (value) => setState(() => _selectedStatus = value ?? 'الكل'))),
      ]),
      const SizedBox(height: 8),
      Text('نتائج البحث: ${filtered.length}',
        style: const TextStyle(color: DughryColors.inkText, fontSize: 11, fontWeight: FontWeight.w800)),
      if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(10),
        child: Text('لا توجد مطاعم مطابقة للبحث أو الفلاتر الحالية.',
          style: TextStyle(color: DughryColors.inkText))),
      ...filtered.map((account) {
        final id = account['id']?.toString() ?? '';
        final status = account['status']?.toString() ?? '';
        final busy = _busyIds.contains(id);
        return Card(color: DughryColors.beigeSurface,
          child: Padding(padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(account['full_name']?.toString() ?? 'مطعم بدون اسم',
                style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('الهاتف: ${account['phone'] ?? '—'} • البريد: ${account['email'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('المحافظة: ${account['governorate_ar'] ?? '—'} • العنوان: ${account['address_or_center'] ?? '—'}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              Text('النشاط: ${account['primary_detail'] ?? '—'} • الحالة: ${_statusLabel(status)}',
                style: const TextStyle(color: DughryColors.inkText, fontSize: 10)),
              if (busy) const LinearProgressIndicator(),
              Wrap(spacing: 6, children: [
                TextButton.icon(onPressed: busy ? null : () => _showDetails(account),
                  icon: const Icon(Icons.article_outlined), label: const Text('الملف الكامل')),
                if (status == 'pendingAdmin') ...[
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'rejected'), child: const Text('رفض')),
                  FilledButton(onPressed: busy ? null : () => _setStatus(account, 'active'), child: const Text('اعتماد')),
                ],
                if (status == 'active')
                  TextButton(onPressed: busy ? null : () => _setStatus(account, 'suspended'), child: const Text('إيقاف مؤقت')),
                if (status == 'suspended')
                  FilledButton(onPressed: busy ? null : () => _setStatus(account, 'active'), child: const Text('إعادة تفعيل')),
              ]),
            ])));
      }),
    ]);
  }
}


class _DughryRestaurantCatalogManager extends StatefulWidget {
  final String providerId;
  final List<Map<String, dynamic>> initialItems;
  const _DughryRestaurantCatalogManager({required this.providerId, required this.initialItems});
  @override
  State<_DughryRestaurantCatalogManager> createState() => _DughryRestaurantCatalogManagerState();
}

class _DughryRestaurantCatalogManagerState extends State<_DughryRestaurantCatalogManager> {
  late List<Map<String, dynamic>> _items;
  bool _saving = false;
  SupabaseClient get _client => dughryAdminSupabase;
  @override
  void initState() { super.initState(); _items = widget.initialItems.map((e) => Map<String,dynamic>.from(e)).toList(); }

  Future<void> _reload() async {
    final rows = await _client.from('provider_catalog_items')
      .select('id,name,description,price,unit_label,image_url,status,created_at')
      .eq('provider_id', widget.providerId).eq('category_key','restaurants')
      .order('created_at', ascending: false);
    if (mounted) setState(() => _items = (rows as List).map((e) => Map<String,dynamic>.from(e as Map)).toList());
  }

  Future<void> _edit([Map<String,dynamic>? item]) async {
    if (!DughryPortalStore.isAdminAuthenticated || DughryPortalStore.isAdminPreviewSession) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('يلزم دخول الإدارة الموثق.'))); return;
    }
    final n=TextEditingController(text:item?['name']?.toString()??'');
    final d=TextEditingController(text:item?['description']?.toString()??'');
    final p=TextEditingController(text:item?['price']?.toString()??'');
    final u=TextEditingController(text:item?['unit_label']?.toString()??'لكل قطعة');
    final img=TextEditingController(text:item?['image_url']?.toString()??'');
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      backgroundColor:DughryColors.beigeSurface,
      title:Text(item==null?'إضافة صنف':'تعديل الصنف',style:const TextStyle(color:DughryColors.inkText)),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:n,decoration:const InputDecoration(labelText:'اسم الصنف *')),
        TextField(controller:d,decoration:const InputDecoration(labelText:'الوصف'),maxLines:2),
        TextField(controller:p,decoration:const InputDecoration(labelText:'السعر بالجنيه *'),keyboardType:const TextInputType.numberWithOptions(decimal:true)),
        TextField(controller:u,decoration:const InputDecoration(labelText:'وحدة البيع')),
        TextField(controller:img,decoration:const InputDecoration(labelText:'رابط الصورة (اختياري)'),keyboardType:TextInputType.url),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))],
    ));
    if(ok!=true){n.dispose();d.dispose();p.dispose();u.dispose();img.dispose();return;}
    final price=double.tryParse(p.text.trim().replaceAll(',','.'));
    if(n.text.trim().isEmpty||price==null||price<=0){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل اسم الصنف وسعرًا صحيحًا أكبر من صفر.')));
      n.dispose();d.dispose();p.dispose();u.dispose();img.dispose();return;
    }
    setState(()=>_saving=true);
    try{
      final values=<String,dynamic>{'provider_id':widget.providerId,'category_key':'restaurants','name':n.text.trim(),
        'description':d.text.trim(),'price':price,'unit_label':u.text.trim().isEmpty?'لكل قطعة':u.text.trim(),
        'image_url':img.text.trim().isEmpty?null:img.text.trim(),'updated_at':DateTime.now().toUtc().toIso8601String()};
      const returningColumns='id,name,description,price,unit_label,image_url,status,created_at';
      Map<String,dynamic> savedRow;
      if(item==null){
        final inserted=await _client.from('provider_catalog_items').insert(values)
          .select(returningColumns).single();
        savedRow=Map<String,dynamic>.from(inserted);
      } else {
        final updated=await _client.from('provider_catalog_items').update(values)
          .eq('id',item['id'].toString()).eq('provider_id',widget.providerId)
          .select(returningColumns).maybeSingle();
        if(updated==null) throw StateError('لم يتم تحديث أي صنف. تحقق من صلاحية الإدارة وبيانات المطعم.');
        savedRow=Map<String,dynamic>.from(updated);
      }
      if(mounted){
        setState((){
          _items.removeWhere((row)=>row['id']?.toString()==savedRow['id']?.toString());
          _items.insert(0,savedRow);
        });
      }
      try { await _reload(); } catch (reloadError) {
        debugPrint('DUGHRY restaurant catalog refresh failed after confirmed save: $reloadError');
      }
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text(item==null?'تمت إضافة الصنف وحفظه على الخادم.':'تم تعديل الصنف وحفظه على الخادم.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ الصنف: $e')));}
    finally{n.dispose();d.dispose();p.dispose();u.dispose();img.dispose();if(mounted)setState(()=>_saving=false);}
  }

  Future<void> _status(Map<String,dynamic> item,String status) async {
    if(!DughryPortalStore.isAdminAuthenticated||DughryPortalStore.isAdminPreviewSession)return;
    setState(()=>_saving=true);
    try{
      await _client.from('provider_catalog_items').update({'status':status,'updated_at':DateTime.now().toUtc().toIso8601String()})
        .eq('id',item['id'].toString()).eq('provider_id',widget.providerId);
      await _reload();
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تحديث الحالة: $e')));}
    finally{if(mounted)setState(()=>_saving=false);}
  }

  @override
  Widget build(BuildContext context){
    final active=_items.where((e)=>e['status']=='active').length;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[Expanded(child:Text('الأصناف: ${_items.length} • النشطة: $active',style:const TextStyle(color:DughryColors.inkText,fontWeight:FontWeight.w800))),
        IconButton(onPressed:_saving?null:()=>_edit(),icon:const Icon(Icons.add_circle,color:DughryColors.goldBright),tooltip:'إضافة صنف')]),
      if(_items.isEmpty)const Text('لا توجد أصناف مسجلة لهذا المطعم.',style:TextStyle(color:DughryColors.inkText)),
      ..._items.map((item){
        final st=item['status']?.toString()??'pending';
        return Card(color:Colors.white,child:ListTile(
          title:Text(item['name']?.toString()??'صنف بدون اسم',style:const TextStyle(color:DughryColors.inkText,fontWeight:FontWeight.w800)),
          subtitle:Text('${item['description']??''} • ${item['unit_label']??'لكل قطعة'} • الحالة: $st',style:const TextStyle(color:DughryColors.inkText,fontSize:11)),
          trailing:PopupMenuButton<String>(enabled:!_saving,onSelected:(v){if(v=='edit')_edit(item);else _status(item,v);},
            itemBuilder:(_)=>[const PopupMenuItem(value:'edit',child:Text('تعديل')),if(st!='active')const PopupMenuItem(value:'active',child:Text('تفعيل / إظهار')),if(st=='active')const PopupMenuItem(value:'suspended',child:Text('إيقاف مؤقت')),if(st!='rejected')const PopupMenuItem(value:'rejected',child:Text('رفض'))]),
        ));
      }),
      if(_saving)const LinearProgressIndicator(),
    ]);
  }
}
