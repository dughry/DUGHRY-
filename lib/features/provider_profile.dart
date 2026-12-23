part of dughry;

class ProviderProfileManagementPanel extends StatefulWidget {
  final UserRoleType role;
  final VoidCallback onChanged;

  const ProviderProfileManagementPanel({super.key, required this.role, required this.onChanged});

  @override
  State<ProviderProfileManagementPanel> createState() => _ProviderProfileManagementPanelState();
}

class _ProviderProfileManagementPanelState extends State<ProviderProfileManagementPanel> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _governorate = TextEditingController();
  final _address = TextEditingController();
  final _primary = TextEditingController();
  final _secondary = TextEditingController();
  final _picker = ImagePicker();

  Map<String, dynamic>? _application;
  Map<String, dynamic>? _pendingChange;
  File? _profileImage;
  File? _businessImage;
  String? _profileImageUrl;
  String? _businessImageUrl;
  bool _loading = true;
  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(covariant ProviderProfileManagementPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) {
      _application = null;
      _pendingChange = null;
      _profileImage = null;
      _businessImage = null;
      _profileImageUrl = null;
      _businessImageUrl = null;
      _name.clear();
      _phone.clear();
      _governorate.clear();
      _address.clear();
      _primary.clear();
      _secondary.clear();
      _editing = false;
      _loading = true;
      _error = null;
      _load();
    }
  }

  @override
  void dispose() {
    _name.dispose(); _phone.dispose(); _governorate.dispose();
    _address.dispose(); _primary.dispose(); _secondary.dispose();
    super.dispose();
  }

  String? _publicUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    return dughrySupabase.storage.from('provider-profiles').getPublicUrl(path);
  }

  Future<void> _load() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) { if (mounted) setState(() => _loading = false); return; }
    try {
      final rows = await dughrySupabase.from('registration_requests')
          .select('id,role,provider_type,status,full_name,phone,email,governorate_ar,address_or_center,primary_detail,secondary_detail,profile_image_path,business_image_path')
          .eq('user_id', user.id)
          .order('created_at', ascending: false).limit(20);
      final matches = <Map<String, dynamic>>[];
      for (final raw in rows as List) {
        final row = Map<String, dynamic>.from(raw as Map);
        final providerType = row['provider_type'] as String?;
        final storedRole = row['role'] as String?;
        String? categoryKey;
        if (providerType == 'merchant' || storedRole == 'merchant') {
          final directory = await dughrySupabase
              .from('provider_directory')
              .select('category_key')
              .eq('provider_id', row['id'] as String)
              .maybeSingle();
          categoryKey = directory?['category_key'] as String?;
        }
        final resolvedRole = UserRoleType.fromProviderRecord(
          providerType: providerType,
          storedRole: storedRole,
          categoryKey: categoryKey,
        );
        if (resolvedRole == widget.role) matches.add(row);
      }
      if (matches.isEmpty) { if (mounted) setState(() => _loading = false); return; }
      final application = matches.first;
      Map<String, dynamic>? latestProfileChange;
      final pending = await dughrySupabase.from('provider_profile_change_requests')
          .select('id,status,submitted_at,rejection_reason')
          .eq('provider_request_id', application['id'] as String)
          .eq('status', 'pending').order('submitted_at', ascending: false)
          .limit(1).maybeSingle();
      if (pending != null) {
        latestProfileChange = Map<String, dynamic>.from(pending);
      } else if (widget.role != UserRoleType.transportProvider) {
        final reviewed = await dughrySupabase.from('provider_profile_change_requests')
            .select('id,status,submitted_at,rejection_reason')
            .eq('provider_request_id', application['id'] as String)
            .inFilter('status', ['approved', 'rejected'])
            .order('submitted_at', ascending: false)
            .limit(1).maybeSingle();
        latestProfileChange = reviewed == null
            ? null
            : Map<String, dynamic>.from(reviewed);
      }
      if (!mounted) return;
      setState(() {
        _application = application;
        _pendingChange = latestProfileChange;
        _name.text = application['full_name'] as String? ?? '';
        _phone.text = application['phone'] as String? ?? '';
        _governorate.text = application['governorate_ar'] as String? ?? '';
        _address.text = application['address_or_center'] as String? ?? '';
        _primary.text = application['primary_detail'] as String? ?? '';
        _secondary.text = application['secondary_detail'] as String? ?? '';
        _profileImageUrl = _publicUrl(application['profile_image_path'] as String?);
        _businessImageUrl = _publicUrl(application['business_image_path'] as String?);
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _loading = false; _error = 'تعذر تحميل بيانات النشاط: $error'; });
    }
  }

  Future<void> _pickImage({required bool business}) async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 1400, maxHeight: 1400);
      if (picked == null || !mounted) return;
      setState(() { if (business) { _businessImage = File(picked.path); } else { _profileImage = File(picked.path); } });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر اختيار الصورة: $error')));
    }
  }

  Future<String> _uploadImage(File file, String kind) async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) throw StateError('انتهت جلسة الحساب. سجّل الدخول مرة أخرى.');
    final ext = file.path.split('.').last.toLowerCase();
    final safeExt = RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext) ? ext : 'jpg';
    final path = '${user.id}/$kind-${DateTime.now().microsecondsSinceEpoch}.$safeExt';
    final contentType = safeExt == 'png' ? 'image/png' : (safeExt == 'webp' ? 'image/webp' : 'image/jpeg');
    await dughrySupabase.storage.from('provider-profiles').uploadBinary(
      path, await file.readAsBytes(), fileOptions: FileOptions(contentType: contentType),
    );
    return path;
  }

  Future<void> _submitChanges() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = dughrySupabase.auth.currentUser;
    final application = _application;
    if (user == null || application == null) return;
    setState(() => _saving = true);
    try {
      var profilePath = application['profile_image_path'] as String?;
      var businessPath = application['business_image_path'] as String?;
      if (_profileImage != null) profilePath = await _uploadImage(_profileImage!, 'profile');
      if (_businessImage != null) businessPath = await _uploadImage(_businessImage!, 'business');
      final changes = <String, dynamic>{
        'full_name': _name.text.trim(), 'phone': _phone.text.trim(),
        'email': user.email ?? application['email'],
        'governorate_ar': _governorate.text.trim(), 'address_or_center': _address.text.trim(),
        'primary_detail': _primary.text.trim(), 'secondary_detail': _secondary.text.trim(),
        'profile_image_path': profilePath, 'business_image_path': businessPath,
      };
      await dughrySupabase.from('provider_profile_change_requests').insert({
        'provider_request_id': application['id'], 'provider_user_id': user.id,
        'requested_changes': changes, 'status': 'pending',
      });
      await _load();
      if (!mounted) return;
      setState(() { _editing = false; _profileImage = null; _businessImage = null; });
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تم إرسال تعديل بياناتك للإدارة. ستظل بياناتك الحالية ظاهرة حتى الموافقة.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر إرسال التعديلات: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _imageField(String title, String? url, File? file, VoidCallback onPick) {
    final isTransport = widget.role == UserRoleType.transportProvider;
    final surfaceColor = isTransport ? const Color(0xFFFFFDF7) : DughryColors.royalNavyCard;
    final foregroundColor = isTransport ? const Color(0xFF1B3029) : DughryColors.textLight;
    final iconColor = isTransport ? const Color(0xFF123B32) : DughryColors.silverBright;
    ImageProvider? image;
    if (file != null) { image = FileImage(file); } else if (url != null) { image = NetworkImage(url); }
    return Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: surfaceColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: DughryColors.borderSubtle)),
      child: Row(children: [
        CircleAvatar(radius: 29, backgroundColor: surfaceColor, backgroundImage: image,
          child: image == null ? (isTransport ? const Text('بدون صورة', style: TextStyle(color: Color(0xFF123B32), fontSize: 9)) : Icon(Icons.image_outlined, color: iconColor)) : null),
        const SizedBox(width: 11),
        Expanded(child: Text(title, style: TextStyle(color: foregroundColor, fontWeight: FontWeight.w700))),
        if (_editing) TextButton.icon(onPressed: onPick, icon: const Icon(Icons.photo_library_outlined, size: 17), label: const Text('تغيير')),
      ]),
    );
  }

  Widget _field(String label, TextEditingController controller, {TextInputType? keyboardType, int maxLines = 1}) {
    final isTransport = widget.role == UserRoleType.transportProvider;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller, enabled: _editing, keyboardType: keyboardType, maxLines: maxLines,
        style: TextStyle(color: isTransport ? const Color(0xFF1B3029) : DughryColors.textLight),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: isTransport ? const Color(0xFFFFFDF7) : DughryColors.royalNavyCard,
          labelStyle: TextStyle(color: isTransport ? const Color(0xFF123B32) : DughryColors.textSecondary),
        ),
        validator: (value) => (value == null || value.trim().isEmpty) ? 'هذا الحقل مطلوب' : null,
      ),
    );
  }

  Future<void> _openCustomerMessages() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null) return;
    try {
      final rows = await dughrySupabase
          .from('homepage_ad_conversations')
          .select('id,ad_id,customer_user_id,last_message_at')
          .eq('provider_user_id', user.id)
          .order('last_message_at', ascending: false);
      if (!mounted) return;
      final conversations = (rows as List)
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('رسائل العملاء'),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: conversations.isEmpty
                ? const Center(child: Text('لا توجد رسائل من العملاء حتى الآن.'))
                : ListView.separated(
                    itemCount: conversations.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, index) {
                      final item = conversations[index];
                      return ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person_outline_rounded),
                        ),
                        title: Text('محادثة مع عميل'),
                        subtitle: Text('آخر رسالة: ${item['last_message_at'] ?? ''}'),
                        trailing: const Icon(Icons.chat_bubble_outline_rounded),
                        onTap: () async {
                          Navigator.pop(dialogContext);
                          await showDialog<void>(
                            context: context,
                            builder: (_) => _HomepageAdChatDialog(
                              conversationId: item['id'].toString(),
                              providerName: 'العميل',
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('إغلاق'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تحميل رسائل العملاء: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = dughrySupabase.auth.currentUser;
    final isTransport = widget.role == UserRoleType.transportProvider;
    final panelColor = isTransport ? const Color(0xFFFFFDF7) : DughryColors.royalNavyCard;
    final panelTextColor = isTransport ? const Color(0xFF1B3029) : DughryColors.textLight;
    final panelHeadingColor = isTransport ? const Color(0xFF123B32) : DughryColors.silverBright;
    if (_loading) return const Center(child: Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator()));
    if (_error != null) return Card(color: panelColor, child: Padding(padding: const EdgeInsets.all(14), child: Text(_error!, style: TextStyle(color: panelTextColor))));
    if (_application == null) return RoleRegistrationForm(role: widget.role, onSubmitted: widget.onChanged);
    final status = _application!['status'] as String? ?? 'pendingAdmin';
    final profileChangeStatus = _pendingChange?['status']?.toString();
    final hasPendingProfileChange = profileChangeStatus == 'pending';
    final rejectedProfileChange = !isTransport && profileChangeStatus == 'rejected';
    final approvedProfileChange = !isTransport && profileChangeStatus == 'approved';
    if (status != 'active') {
      return Card(color: panelColor, child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Icon(Icons.hourglass_top_rounded, color: isTransport ? const Color(0xFF123B32) : DughryColors.goldBright, size: 34),
          const SizedBox(height: 8),
          Text(status == 'pendingAdmin' ? 'طلب النشاط بانتظار موافقة الإدارة' : status == 'suspended' ? 'حساب النشاط موقوف مؤقتاً' : 'حالة حساب النشاط: $status',
            textAlign: TextAlign.center, style: TextStyle(color: panelTextColor, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('سيظهر تعديل البيانات بعد تفعيل الحساب من الإدارة.', textAlign: TextAlign.center, style: TextStyle(color: isTransport ? const Color(0xFF5E665E) : DughryColors.textSecondary, fontSize: 11)),
        ]),
      ));
    }
    return Card(color: panelColor, child: Padding(
      padding: const EdgeInsets.all(14),
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.manage_accounts_rounded, color: isTransport ? const Color(0xFF123B32) : DughryColors.goldBright),
          const SizedBox(width: 8),
          Expanded(child: Text('بيانات النشاط الأساسية', style: TextStyle(color: panelHeadingColor, fontWeight: FontWeight.w900))),
          if (hasPendingProfileChange) const Chip(label: Text('قيد المراجعة')),
          if (rejectedProfileChange) const Chip(label: Text('تم رفض التعديل')),
          if (approvedProfileChange) const Chip(label: Text('تم اعتماد التعديل')),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: _openCustomerMessages,
          icon: const Icon(Icons.mark_chat_unread_outlined),
          label: const Text('رسائل العملاء'),
        )),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(
          onPressed: hasPendingProfileChange ? null : () => setState(() => _editing = !_editing),
          icon: const Icon(Icons.edit_outlined), label: Text(_editing ? 'إلغاء التعديل' : 'تعديل بياناتي'),
        )),
        const SizedBox(height: 8),
        _imageField('الصورة الشخصية', _profileImageUrl, _profileImage, () => _pickImage(business: false)),
        _imageField('شعار / صورة النشاط', _businessImageUrl, _businessImage, () => _pickImage(business: true)),
        _field('الاسم الشخصي', _name),
        _field('التخصص / نوع النشاط / الحرفة', _primary),
        _field('رقم الهاتف', _phone, keyboardType: TextInputType.phone),
        TextFormField(
          initialValue: user?.email ?? _application!['email'] as String? ?? '',
          enabled: false, textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: 'البريد الإلكتروني المرتبط بالحساب',
            filled: true,
            fillColor: panelColor,
            labelStyle: TextStyle(color: panelHeadingColor),
          ),
          style: TextStyle(color: panelTextColor),
        ),
        const SizedBox(height: 10),
        _field('المحافظة', _governorate),
        _field('المركز / المدينة / العنوان التفصيلي', _address, maxLines: 2),
        _field('تفاصيل النشاط والخدمات / نطاق العمل', _secondary, maxLines: 3),
        if (hasPendingProfileChange) const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('تم إرسال تعديلك للإدارة. انتظر القرار قبل إرسال تعديل جديد.',
            style: TextStyle(color: DughryColors.goldBright, fontSize: 11)),
        ),
        if (rejectedProfileChange &&
            (_pendingChange?['rejection_reason'] as String?)?.trim().isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('سبب الرفض: ${_pendingChange!['rejection_reason']}',
              style: const TextStyle(color: DughryColors.crimsonRed, fontSize: 12,
                fontWeight: FontWeight.w700)),
          ),
        if (approvedProfileChange) const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('تم اعتماد آخر تعديل من الإدارة.',
            style: TextStyle(color: DughryColors.goldBright, fontSize: 11)),
        ),
        if (_editing) ...[
          const SizedBox(height: 8),
          FilledButton(onPressed: _saving || hasPendingProfileChange ? null : _submitChanges,
            child: Text(_saving ? 'جارٍ إرسال الطلب...' : 'إرسال الطلب')),
        ],
      ])),
    ));
  }
}
