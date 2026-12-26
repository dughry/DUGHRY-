part of dughry;

class DughryHomepageAdsAdminPanel extends StatefulWidget {
  const DughryHomepageAdsAdminPanel({super.key});
  @override
  State<DughryHomepageAdsAdminPanel> createState() => _DughryHomepageAdsAdminPanelState();
}

class _DughryHomepageAdsAdminPanelState extends State<DughryHomepageAdsAdminPanel> {
  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _picker = ImagePicker();
  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _ads = [];
  String? _providerId;
  String? _editingAdId;
  String? _existingImageUrl;
  File? _banner;
  int _slot = 1;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  SupabaseClient get _client => dughryAdminSupabase;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  String? _publicProfileUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    return _client.storage.from('provider-profiles').getPublicUrl(path);
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _client.from('registration_requests')
            .select('id,full_name,phone,role,provider_type,governorate_ar,primary_detail,profile_image_path,status')
            .eq('status', 'active').order('full_name'),
        _client.from('homepage_ads').select('*').order('slot').order('sort_order'),
      ]);
      if (!mounted) return;
      setState(() {
        _providers = (results[0] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _ads = (results[1] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (_editingAdId == null) {
          final occupied = _ads.map((ad) => (ad['slot'] as num?)?.toInt() ?? 0).toSet();
          var nextSlot = 1;
          while (occupied.contains(nextSlot)) { nextSlot++; }
          _slot = nextSlot;
        }
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل الإعلانات أو مقدمي الخدمة: $e'; });
    }
  }

  Future<void> _pickBanner() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 86, maxWidth: 1600, maxHeight: 1000);
    if (picked != null && mounted) setState(() => _banner = File(picked.path));
  }

  Future<String?> _resolveImage(Map<String, dynamic> provider) async {
    if (_banner != null) {
      final user = _client.auth.currentUser;
      if (user == null) throw StateError('جلسة الإدارة غير متاحة.');
      final ext = _banner!.path.split('.').last.toLowerCase();
      final safeExt = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext) ? ext : 'jpg';
      final path = '${user.id}/homepage-ads/${DateTime.now().microsecondsSinceEpoch}.$safeExt';
      await _client.storage.from('provider-profiles').uploadBinary(
        path, await _banner!.readAsBytes(),
        fileOptions: FileOptions(contentType: safeExt == 'png' ? 'image/png' : 'image/jpeg'),
      );
      return _client.storage.from('provider-profiles').getPublicUrl(path);
    }
    return _existingImageUrl ?? _publicProfileUrl(provider['profile_image_path'] as String?);
  }

  Future<void> _save() async {
    if (_providerId == null || _title.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر مقدم الخدمة واكتب عنوان الإعلان.')));
      return;
    }
    final provider = _providers.firstWhere((p) => p['id'].toString() == _providerId);
    final wasEditing = _editingAdId != null;
    setState(() => _saving = true);
    try {
      final imageUrl = await _resolveImage(provider);
      if (imageUrl == null || imageUrl.isEmpty) {
        throw StateError('لا توجد صورة شخصية لهذا الحساب. اختر بانر من الهاتف.');
      }
      final user = _client.auth.currentUser;
      final payload = {
        'slot': _slot,
        'provider_request_id': _providerId,
        'target_provider_id': _providerId,
        'target_phone': (provider['phone'] ?? '').toString(),
        'title': _title.text.trim(),
        'subtitle': _subtitle.text.trim(),
        'image_url': imageUrl,
        'sort_order': _slot,
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (_editingAdId != null) {
        await _client.from('homepage_ads').update(payload).eq('id', _editingAdId!);
      } else {
        await _client.from('homepage_ads').insert({...payload, 'is_active': false, 'created_by': user?.id});
      }
      _title.clear();
      _subtitle.clear();
      if (mounted) setState(() { _banner = null; _editingAdId = null; _existingImageUrl = null; });
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(wasEditing ? 'تم تحديث الإعلان.' : 'تم حفظ الإعلان كمسودة. فعّله بعد مراجعة صورته ونصه.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حفظ الإعلان: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setActive(Map<String, dynamic> ad, bool active) async {
    try {
      await _client.from('homepage_ads').update({'is_active': active, 'updated_at': DateTime.now().toIso8601String()}).eq('id', ad['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث الإعلان: $e')));
    }
  }

  void _edit(Map<String, dynamic> ad) {
    setState(() {
      _editingAdId = ad['id'].toString();
      _providerId = ad['provider_request_id']?.toString();
      _slot = (ad['slot'] as num?)?.toInt() ?? 1;
      _title.text = (ad['title'] ?? '').toString();
      _subtitle.text = (ad['subtitle'] ?? '').toString();
      _existingImageUrl = (ad['image_url'] ?? '').toString();
      _banner = null;
    });
  }

  Future<void> _delete(Map<String, dynamic> ad) async {
    try {
      await _client.from('homepage_ads').delete().eq('id', ad['id']);
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر حذف الإعلان: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()));
    if (_error != null) return Card(child: Padding(padding: const EdgeInsets.all(14), child: Text(_error!)));
    Map<String, dynamic>? selected;
    for (final provider in _providers) {
      if (provider['id'].toString() == _providerId) { selected = provider; break; }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(color: DughryColors.beigeSurface, child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_editingAdId == null ? 'إنشاء إعلان جديد للواجهة' : 'تعديل الإعلان الحالي', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _providerId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'اختيار مقدم الخدمة المعتمد'),
          items: _providers.map((p) => DropdownMenuItem<String>(
            value: p['id'].toString(),
            child: Text('${p['full_name'] ?? 'بدون اسم'} • ${p['governorate_ar'] ?? ''}', overflow: TextOverflow.ellipsis),
          )).toList(),
          onChanged: (v) => setState(() => _providerId = v),
        ),
        if (selected != null) Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            CircleAvatar(radius: 25, backgroundImage: _publicProfileUrl(selected['profile_image_path'] as String?) == null ? null : NetworkImage(_publicProfileUrl(selected['profile_image_path'] as String?)!)),
            const SizedBox(width: 9),
            Expanded(child: Text('${selected['primary_detail'] ?? selected['role'] ?? ''} • ${selected['phone'] ?? 'لا يوجد هاتف'}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11))),
          ]),
        ),
        DropdownButtonFormField<int>(
          value: _slot,
          decoration: const InputDecoration(labelText: 'ترتيب الإعلان في الواجهة'),
          items: List.generate(
            _ads.fold<int>(_ads.length + 1, (highest, ad) {
              final existing = (ad['slot'] as num?)?.toInt() ?? 0;
              return existing > highest ? existing : highest;
            }),
            (index) => index + 1,
          )
              .where((slot) => slot == _slot || !_ads.any((ad) => (ad['slot'] as num?)?.toInt() == slot))
              .map((slot) => DropdownMenuItem(value: slot, child: Text('ترتيب رقم $slot')))
              .toList(),
          onChanged: (value) => setState(() => _slot = value ?? _slot),
        ),
        const SizedBox(height: 8),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان الإعلان')),
        const SizedBox(height: 8),
        TextField(controller: _subtitle, maxLines: 2, decoration: const InputDecoration(labelText: 'وصف مختصر / العرض')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _pickBanner, icon: const Icon(Icons.photo_library_outlined), label: Text(_banner == null ? 'اختيار بانر من الهاتف (اختياري)' : 'تم اختيار صورة البانر')),
        const Text('إذا لم تختر بانر، ستُستخدم الصورة الشخصية الموجودة في ملف مقدم الخدمة.', style: TextStyle(color: DughryColors.inkText, fontSize: 10)),
        const SizedBox(height: 10),
        FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'جارٍ الحفظ...' : _editingAdId == null ? 'حفظ الإعلان كمسودة' : 'حفظ التعديلات')),
      ]))),
      const SizedBox(height: 8),
      const Text('الإعلانات الحالية — يمكنك إضافة وتفعيل العدد الذي تحتاجه', style: TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.w900)),
      ..._ads.map((ad) => Card(color: DughryColors.beigeSurface, child: ListTile(
        leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network((ad['image_url'] ?? '').toString(), width: 54, height: 54, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported))),
        title: Text('المساحة ${ad['slot']} • ${ad['title']}', style: const TextStyle(color: DughryColors.inkText, fontWeight: FontWeight.bold)),
        subtitle: Text('${ad['subtitle'] ?? ''}', style: const TextStyle(color: DughryColors.inkText, fontSize: 11)),
        trailing: SizedBox(width: 132, child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(tooltip: 'تعديل', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(ad)),
          Switch(value: ad['is_active'] == true, onChanged: (v) => _setActive(ad, v)),
          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _delete(ad)),
        ])),
      ))),
      if (_ads.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('لا توجد إعلانات محفوظة بعد.', style: TextStyle(color: DughryColors.inkText))),
      TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('تحديث القائمة')),
    ]);
  }
}
