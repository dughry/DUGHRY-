part of dughry;

class DughryCustomerAuthStore {
  static Map<String, dynamic>? profile;

  static String? get userId {
    try {
      final user = dughrySupabase.auth.currentUser;
      if (user == null || user.appMetadata['role'] == 'admin') return null;
      return user.id;
    } catch (_) {
      // Unit tests and offline previews may run before Supabase initialization.
      return null;
    }
  }

  static bool get isSignedIn => userId != null;

  static Future<void> saveProfileImage(XFile pickedImage) async {
    final id = userId;
    if (id == null) throw StateError('سجّل الدخول أولاً.');
    final extension = pickedImage.name.contains('.')
        ? pickedImage.name.split('.').last.toLowerCase()
        : 'jpg';
    final safeExtension = const {'jpg', 'jpeg', 'png', 'webp'}.contains(extension)
        ? extension
        : 'jpg';
    final objectPath = '$id/profile.$safeExtension';
    final bytes = await pickedImage.readAsBytes();
    await dughrySupabase.storage.from('customer-profiles').uploadBinary(
      objectPath,
      bytes,
      fileOptions: FileOptions(
        upsert: true,
        contentType: safeExtension == 'png' ? 'image/png'
            : safeExtension == 'webp' ? 'image/webp' : 'image/jpeg',
      ),
    );
    final saved = await dughrySupabase.from('customer_profiles')
        .update({'profile_image_path': objectPath})
        .eq('user_id', id)
        .select()
        .single();
    profile = Map<String, dynamic>.from(saved);
  }

  static Future<String?> profileImageUrl() async {
    final path = profile?['profile_image_path'] as String?;
    if (path == null || path.isEmpty) return null;
    return dughrySupabase.storage.from('customer-profiles')
        .createSignedUrl(path, 3600);
  }

  static Future<void> restoreSession() async {
    final user = dughrySupabase.auth.currentUser;
    if (user == null || user.appMetadata['role'] == 'admin') {
      profile = null;
      return;
    }
    try {
      await _loadOrCreateProfile(user.id, user.userMetadata ?? const {});
    } catch (_) {
      // A suspended account is signed out by _loadOrCreateProfile.
      // Do not let a rejected restored session prevent the app from opening.
      if (dughrySupabase.auth.currentUser != null) rethrow;
      return;
    }
    try {
      await DughryAppStateStore.syncCustomerCart();
      await DughryAppStateStore.refreshCustomerOrders();
    } catch (_) {
      // Keep the authenticated session usable; cloud data can be retried later.
    }
  }

  static Future<void> _loadOrCreateProfile(
    String id,
    Map<String, dynamic> metadata,
  ) async {
    final existing = await dughrySupabase
        .from('customer_profiles')
        .select()
        .eq('user_id', id)
        .maybeSingle();
    if (existing != null) {
      profile = Map<String, dynamic>.from(existing);
      if (profile?['account_status'] == 'suspended') {
        profile = null;
        await dughrySupabase.auth.signOut();
        throw StateError('حسابك موقوف مؤقتًا. تواصل مع دعم دوجري.');
      }
      return;
    }
    final name = (metadata['full_name'] as String? ?? '').trim();
    if (name.isEmpty) {
      profile = null;
      return;
    }
    await dughrySupabase.from('customer_profiles').upsert({
      'user_id': id,
      'full_name': name,
      'phone': (metadata['phone'] as String? ?? '').trim(),
      'governorate_ar': (metadata['governorate_ar'] as String? ?? '').trim(),
      'center_ar': (metadata['center_ar'] as String? ?? '').trim(),
    }, onConflict: 'user_id');
    final saved = await dughrySupabase
        .from('customer_profiles')
        .select()
        .eq('user_id', id)
        .single();
    profile = Map<String, dynamic>.from(saved);
    if (profile?['account_status'] == 'suspended') {
      profile = null;
      await dughrySupabase.auth.signOut();
      throw StateError('حسابك موقوف مؤقتًا. تواصل مع دعم دوجري.');
    }
  }

  static Future<bool> signUp({
    required String fullName,
    required String phone,
    required String governorate,
    required String center,
    required String email,
    required String password,
  }) async {
    final response = await dughrySupabase.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        'phone': phone.trim(),
        'governorate_ar': governorate.trim(),
        'center_ar': center.trim(),
      },
    );
    final user = response.user;
    if (user == null) {
      throw StateError('تعذر إنشاء الحساب. راجع البيانات وحاول مرة أخرى.');
    }
    if (response.session == null) {
      return false;
    }
    await _loadOrCreateProfile(user.id, user.userMetadata ?? const {});
    try {
      await DughryAppStateStore.syncCustomerCart();
      await DughryAppStateStore.refreshCustomerOrders();
    } catch (_) {
      // Account creation succeeds even if optional initial sync is temporarily offline.
    }
    return true;
  }

  static Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final response = await dughrySupabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw StateError('لم يتم العثور على حساب صالح.');
    }
    if (user.appMetadata['role'] == 'admin') {
      await dughrySupabase.auth.signOut();
      throw StateError('استخدم مدخل الإدارة لتسجيل الدخول بهذا الحساب.');
    }
    await _loadOrCreateProfile(user.id, user.userMetadata ?? const {});
    try {
      await DughryAppStateStore.syncCustomerCart();
      await DughryAppStateStore.refreshCustomerOrders();
    } catch (_) {
      // Sign-in remains valid; the next refresh retries cloud synchronization.
    }
  }

  static Future<void> signOut() async {
    await DughryAppStateStore.clearLocalCartAfterSignOut();
    await dughrySupabase.auth.signOut();
    profile = null;
    DughryAppStateStore.orders.clear();
    // Clear only this device's cached order view; server orders remain untouched.
    await DughryAppStateStore._persistOrders();
  }
}

class CustomerAccountPanel extends StatefulWidget {
  final VoidCallback onChanged;

  const CustomerAccountPanel({super.key, required this.onChanged});

  @override
  State<CustomerAccountPanel> createState() => _CustomerAccountPanelState();
}

class _CustomerAccountPanelState extends State<CustomerAccountPanel> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _governorate = TextEditingController();
  final _center = TextEditingController();
  bool _isSignIn = false;
  bool _busy = false;
  bool _uploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      await DughryCustomerAuthStore.restoreSession();
    } catch (_) {
      // The account remains signed in; the customer can retry loading their profile.
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _governorate.dispose();
    _center.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_email.text.trim().isEmpty || _password.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('أدخل البريد الإلكتروني وكلمة مرور لا تقل عن 8 أحرف.'),
      ));
      return;
    }
    if (!_isSignIn && _name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('اكتب اسم العميل أولاً.'),
      ));
      return;
    }
    setState(() => _busy = true);
    try {
      if (_isSignIn) {
        await DughryCustomerAuthStore.signIn(
          email: _email.text,
          password: _password.text,
        );
      } else {
        final active = await DughryCustomerAuthStore.signUp(
          fullName: _name.text,
          phone: _phone.text,
          governorate: _governorate.text,
          center: _center.text,
          email: _email.text,
          password: _password.text,
        );
        if (!active) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('تم إنشاء طلب الحساب. إذا كان تأكيد البريد مفعلاً، افتح رسالة التأكيد أولاً. لا نستخدم رسائل SMS.'),
              duration: Duration(seconds: 6),
            ));
          }
          return;
        }
      }
      widget.onChanged();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تم تسجيل الدخول وحفظ بيانات الحساب على خادم دوجري.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickProfilePhoto() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 82,
      maxWidth: 900,
    );
    if (picked == null || !mounted) return;
    setState(() => _uploadingPhoto = true);
    try {
      await DughryCustomerAuthStore.saveProfileImage(picked);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تم حفظ الصورة الشخصية على خادم دوجري.'),
        ));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر حفظ الصورة: $error'),
      ));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await DughryCustomerAuthStore.signOut();
      widget.onChanged();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = DughryCustomerAuthStore.profile;
    if (DughryCustomerAuthStore.isSignedIn && profile != null) {
      return Card(
        color: DughryColors.royalNavyCard,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FutureBuilder<String?>(
                future: DughryCustomerAuthStore.profileImageUrl(),
                builder: (context, snapshot) => CircleAvatar(
                  radius: 43,
                  backgroundColor: DughryColors.royalNavySurface,
                  backgroundImage: snapshot.data == null ? null : NetworkImage(snapshot.data!),
                  child: snapshot.data == null
                      ? const Icon(Icons.person_rounded, color: DughryColors.silverBright, size: 38)
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _uploadingPhoto ? null : _pickProfilePhoto,
                icon: _uploadingPhoto
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.photo_camera_back_rounded),
                label: Text(_uploadingPhoto ? 'جارٍ حفظ الصورة...' : 'تغيير الصورة الشخصية'),
              ),
              const SizedBox(height: 10),
              Text(profile['full_name'] as String? ?? 'حساب العميل',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: DughryColors.silverBright,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  )),
              const SizedBox(height: 6),
              Text(dughrySupabase.auth.currentUser?.email ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: DughryColors.textSecondary)),
              const SizedBox(height: 12),
              Text('الهاتف: ${profile['phone'] ?? 'غير مسجل'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('المحافظة: ${profile['governorate_ar'] ?? 'غير محددة'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('المنطقة: ${profile['center_ar'] ?? 'غير محددة'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _busy ? null : _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('تسجيل الخروج'),
              ),
              const Text(
                'تسجيل الخروج لا يحذف بيانات الحساب المحفوظة على خادم دوجري.',
                textAlign: TextAlign.center,
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      color: DughryColors.royalNavyCard,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_isSignIn ? 'دخول حساب العميل' : 'إنشاء حساب عميل مجاني',
                style: const TextStyle(
                  color: DughryColors.silverBright,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                )),
            const SizedBox(height: 8),
            const Text(
              'حساب بالبريد الإلكتروني وكلمة مرور فقط، بدون رسائل SMS أو رسوم تحقق هاتف.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
            ),
            if (!_isSignIn) ...[
              const SizedBox(height: 12),
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم الكامل')),
              const SizedBox(height: 8),
              TextField(controller: _phone, keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف للتواصل (بدون OTP)')),
              const SizedBox(height: 8),
              TextField(controller: _governorate, decoration: const InputDecoration(labelText: 'المحافظة')),
              const SizedBox(height: 8),
              TextField(controller: _center, decoration: const InputDecoration(labelText: 'المركز / المنطقة')),
            ],
            const SizedBox(height: 8),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني')),
            const SizedBox(height: 8),
            TextField(controller: _password, obscureText: true,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'كلمة المرور (8 أحرف على الأقل)')),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_isSignIn ? 'تسجيل الدخول' : 'إنشاء الحساب'),
            ),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _isSignIn = !_isSignIn),
              child: Text(_isSignIn ? 'إنشاء حساب جديد' : 'عندي حساب بالفعل'),
            ),
          ],
        ),
      ),
    );
  }
}
