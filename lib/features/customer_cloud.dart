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


  static final List<Map<String, dynamic>> addresses = [];

  static Future<void> loadAddresses() async {
    final id = userId;
    if (id == null) {
      addresses.clear();
      return;
    }
    final rows = await dughrySupabase
        .from('customer_addresses')
        .select('id,label,governorate_ar,center_ar,address_text,latitude,longitude,is_default,created_at')
        .eq('user_id', id)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);
    addresses
      ..clear()
      ..addAll((rows as List).map((row) => Map<String, dynamic>.from(row as Map)));
  }

  static Future<void> saveAddress({
    String? addressId,
    required String label,
    required String governorate,
    required String center,
    required String addressText,
    required bool makeDefault,
    double? latitude,
    double? longitude,
  }) async {
    final id = userId;
    if (id == null) throw StateError('سجّل الدخول أولاً.');
    if (makeDefault) {
      await dughrySupabase.from('customer_addresses')
          .update({'is_default': false}).eq('user_id', id);
    }
    final payload = <String, dynamic>{
      'user_id': id,
      'label': label.trim(),
      'governorate_ar': governorate.trim(),
      'center_ar': center.trim().isEmpty ? 'غير محدد' : center.trim(),
      'address_text': addressText.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'is_default': makeDefault,
    };
    if (addressId == null) {
      await dughrySupabase.from('customer_addresses')
          .upsert(payload, onConflict: 'user_id,address_text');
    } else {
      await dughrySupabase.from('customer_addresses')
          .update(payload).eq('id', addressId).eq('user_id', id);
    }
    await loadAddresses();
  }

  static Future<void> setDefaultAddress(String addressId) async {
    final id = userId;
    if (id == null) throw StateError('سجّل الدخول أولاً.');
    await dughrySupabase.from('customer_addresses')
        .update({'is_default': false}).eq('user_id', id);
    await dughrySupabase.from('customer_addresses')
        .update({'is_default': true}).eq('id', addressId).eq('user_id', id);
    await loadAddresses();
  }

  static Future<void> deleteAddress(String addressId) async {
    final id = userId;
    if (id == null) throw StateError('سجّل الدخول أولاً.');
    await dughrySupabase.from('customer_addresses')
        .delete().eq('id', addressId).eq('user_id', id);
    await loadAddresses();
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
      await loadAddresses();
    } catch (_) {
      // Keep the authenticated session usable; cloud data can be retried later.
    }
  }

  static Future<void> _loadOrCreateProfile(
    String id,
    Map<String, dynamic> metadata,
  ) async {
    final currentUser = dughrySupabase.auth.currentUser;
    if (currentUser?.appMetadata['role'] == 'admin') {
      throw StateError('لا يمكن استخدام حساب الإدارة كحساب مستخدم.');
    }
    final existing = await dughrySupabase
        .from('customer_profiles')
        .select()
        .eq('user_id', id)
        .maybeSingle();
    if (existing != null) {
      final current = Map<String, dynamic>.from(existing);
      final saved = await dughrySupabase.from('customer_profiles').update({
        'full_name': (metadata['full_name'] as String? ?? current['full_name'] as String? ?? '').trim(),
        'phone': (metadata['phone'] as String? ?? current['phone'] as String? ?? '').trim(),
        'governorate_ar': (metadata['governorate_ar'] as String? ?? current['governorate_ar'] as String? ?? '').trim(),
        'center_ar': (metadata['center_ar'] as String? ?? current['center_ar'] as String? ?? '').trim(),
        'country_ar': (metadata['country_ar'] as String? ?? current['country_ar'] as String? ?? 'مصر').trim(),
        'workplace_text': (metadata['workplace_text'] as String? ?? current['workplace_text'] as String? ?? '').trim(),
      }).eq('user_id', id).select().single();
      profile = Map<String, dynamic>.from(saved);
      if (profile?['account_status'] == 'suspended') {
        profile = null;
        await dughrySupabase.auth.signOut();
        throw StateError('حسابك موقوف مؤقتًا. تواصل مع دعم دوجري.');
      }
      return;
    }
    final name = (metadata['full_name'] as String? ?? metadata['name'] as String? ?? '').trim();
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
      'country_ar': (metadata['country_ar'] as String? ?? 'مصر').trim(),
      'workplace_text': (metadata['workplace_text'] as String? ?? '').trim(),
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
      await loadAddresses();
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
    if (user.userMetadata?['provider_role'] != null) {
      await dughrySupabase.auth.signOut();
      throw StateError('استخدم تسجيل دخول مقدم الخدمة، وليس حساب العميل.');
    }
    await _loadOrCreateProfile(user.id, user.userMetadata ?? const {});
    try {
      await DughryAppStateStore.syncCustomerCart();
      await DughryAppStateStore.refreshCustomerOrders();
      await loadAddresses();
    } catch (_) {
      // Sign-in remains valid; the next refresh retries cloud synchronization.
    }
  }

  static const String googleRedirectUrl = 'com.dughry.dughry.preview://login-callback';

  static Future<void> signInWithGoogle() async {
    final currentUser = dughrySupabase.auth.currentUser;
    if (currentUser?.userMetadata?['provider_role'] != null ||
        currentUser?.appMetadata['role'] == 'admin') {
      throw StateError('سجّل الخروج من حساب مقدم الخدمة أو الإدارة أولاً.');
    }
    await dughrySupabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: googleRedirectUrl,
    );
  }

  // Link Google to the already-created customer auth user instead of creating
  // a second identity. This preserves the existing customer_profiles user_id,
  // cart, addresses and order history.
  static Future<void> linkGoogleToCurrentAccount() async {
    final currentUser = dughrySupabase.auth.currentUser;
    if (currentUser == null) {
      throw StateError('سجّل الدخول إلى حساب العميل أولاً.');
    }
    if (currentUser.userMetadata?['provider_role'] != null ||
        currentUser.appMetadata['role'] == 'admin') {
      throw StateError('هذا الخيار مخصص لحساب العميل فقط.');
    }
    if ((currentUser.email ?? '').isNotEmpty) {
      throw StateError('حسابك مرتبط بالفعل ببريد إلكتروني.');
    }
    await dughrySupabase.auth.linkIdentity(
      OAuthProvider.google,
      redirectTo: googleRedirectUrl,
    );
  }

  static Future<void> createOrUpdateAccount({
    required String fullName,
    required String phone,
    required String governorate,
    required String center,
    required String country,
    required String workplace,
  }) async {
    final cleanName = fullName.trim();
    final cleanPhone = phone.trim();
    if (cleanName.isEmpty || cleanPhone.isEmpty) {
      throw StateError('اكتب اسمك ورقم هاتف للتواصل.');
    }

    final metadata = <String, dynamic>{
      'full_name': cleanName,
      'phone': cleanPhone,
      'governorate_ar': governorate.trim(),
      'center_ar': center.trim(),
      'country_ar': country.trim().isEmpty ? 'مصر' : country.trim(),
      'workplace_text': workplace.trim(),
    };

    // Preserve the local cart while the server identity is first created.
    final localCart = DughryAppStateStore.cartItems.map((entry) =>
      DughryCartEntry(product: entry.product, quantity: entry.quantity)
    ).toList();

    var user = dughrySupabase.auth.currentUser;
    if (user?.appMetadata['role'] == 'admin') {
      throw StateError('استخدم مدخل الإدارة لحساب الإدارة.');
    }
    if (user == null) {
      throw StateError(
        'ابدأ أولاً بزر المتابعة باستخدام Google، ثم أكمل بياناتك. '
        'بهذا يرتبط حسابك ببريدك وتستطيع الرجوع إليه بعد تسجيل الخروج.',
      );
    } else {
      if (user.appMetadata['role'] == 'admin') {
        throw StateError('استخدم مدخل الإدارة لحساب الإدارة.');
      }
      final mergedMetadata = <String, dynamic>{
        ...?user.userMetadata,
        ...metadata,
      };
      final response = await dughrySupabase.auth.updateUser(
        UserAttributes(data: mergedMetadata),
      );
      user = response.user ?? user;
    }

    if (user == null) {
      throw StateError('تعذر فتح حساب العميل. حاول مرة أخرى.');
    }
    await _loadOrCreateProfile(user.id, metadata);
    if (profile == null) {
      throw StateError('تعذر حفظ بيانات العميل. حاول مرة أخرى.');
    }

    await DughryAppStateStore.syncCustomerCart();
    for (final entry in localCart) {
      for (var i = 0; i < entry.quantity; i++) {
        await DughryAppStateStore.addToCart(entry.product);
      }
    }
    try {
      await DughryAppStateStore.refreshCustomerOrders();
      await loadAddresses();
    } catch (_) {
      // Keep the guest session usable; retry cloud refresh when connected.
    }
  }

  static Future<void> signOut() async {
    // Sign out only the current customer/provider auth session. The cloud
    // profile, saved addresses, cart and order history are deliberately kept.
    await dughrySupabase.auth.signOut();
    profile = null;
    addresses.clear();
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
  final _country = TextEditingController(text: 'مصر');
  final _workplace = TextEditingController();
  XFile? _pickedSignupPhoto;
  bool _busy = false;
  bool _googleBusy = false;
  bool _uploadingPhoto = false;
  bool _linkingGoogle = false;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
    _authSubscription = dughrySupabase.auth.onAuthStateChange.listen((state) async {
      if (state.event == AuthChangeEvent.signedOut) {
        DughryCustomerAuthStore.profile = null;
        DughryCustomerAuthStore.addresses.clear();
      } else if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.userUpdated ||
          state.event == AuthChangeEvent.tokenRefreshed) {
        try {
          await DughryCustomerAuthStore.restoreSession();
        } catch (_) {
          // Keep the OAuth session available; profile restoration can retry.
        }
      }
      if (mounted) setState(() {});
    });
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
    _authSubscription?.cancel();
    _name.dispose();
    _phone.dispose();
    _country.dispose();
    _workplace.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('اكتب الاسم ورقم الهاتف للتواصل فقط.'),
      ));
      return;
    }
    setState(() => _busy = true);
    try {
      await DughryCustomerAuthStore.createOrUpdateAccount(
        fullName: _name.text,
        phone: _phone.text,
        governorate: DughryLocationStore.currentGovernorate.nameAr,
        center: DughryLocationStore.selectedCenter,
        country: _country.text,
        workplace: _workplace.text,
      );
      var photoSaved = true;
      if (_pickedSignupPhoto != null) {
        try {
          await DughryCustomerAuthStore.saveProfileImage(_pickedSignupPhoto!);
        } catch (_) {
          photoSaved = false;
        }
      }
      widget.onChanged();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(photoSaved
              ? 'أهلاً بك في دوجري. تم حفظ حسابك وبياناتك على الخادم.'
              : 'تم حفظ حسابك وبياناتك، لكن تعذر رفع الصورة. يمكنك إضافتها لاحقًا.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        final message = error.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message.contains('Anonymous sign-ins are disabled')
              ? 'تعذر إنشاء الحساب حاليًا. حاول مرة أخرى بعد قليل.'
              : message),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _googleBusy = true);
    try {
      await DughryCustomerAuthStore.signInWithGoogle();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('جارٍ فتح تسجيل الدخول الآمن من Google...'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('تعذر بدء تسجيل الدخول باستخدام Google: $error'),
        ));
      }
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _editCustomerDetails() async {
    final profile = DughryCustomerAuthStore.profile ?? const <String, dynamic>{};
    _name.text = profile['full_name'] as String? ?? '';
    _phone.text = profile['phone'] as String? ?? '';
    _country.text = profile['country_ar'] as String? ?? 'مصر';
    _workplace.text = profile['workplace_text'] as String? ?? '';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: DughryColors.royalNavyCard,
        title: const Text('استكمال بيانات حساب العميل',
            style: TextStyle(color: DughryColors.silverBright)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم')),
            TextField(controller: _phone, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'رقم الهاتف للتواصل')),
            TextField(controller: _country, decoration: const InputDecoration(labelText: 'بلد الإقامة')),
            TextField(controller: _workplace, decoration: const InputDecoration(labelText: 'مكان العمل أو المنطقة')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('حفظ البيانات')),
        ],
      ),
    );
    if (saved == true) await _createAccount();
  }

  Future<void> _showAddressEditor({Map<String, dynamic>? existing}) async {
    final label = TextEditingController(text: existing?['label'] as String? ?? 'المنزل');
    final governorate = TextEditingController(
      text: existing?['governorate_ar'] as String? ??
          DughryCustomerAuthStore.profile?['governorate_ar'] as String? ??
          DughryLocationStore.currentGovernorate.nameAr,
    );
    final center = TextEditingController(
      text: existing?['center_ar'] as String? ??
          DughryCustomerAuthStore.profile?['center_ar'] as String? ??
          DughryLocationStore.selectedCenter,
    );
    final address = TextEditingController(
      text: existing?['address_text'] as String? ?? DughryLocationStore.currentAddress,
    );
    bool makeDefault = existing?['is_default'] as bool? ??
        DughryCustomerAuthStore.addresses.isEmpty;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: DughryColors.royalNavyCard,
          title: Text(existing == null ? 'إضافة عنوان جديد' : 'تعديل العنوان',
              style: const TextStyle(color: DughryColors.silverBright)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: label, decoration: const InputDecoration(labelText: 'اسم العنوان (المنزل / العمل)')),
              TextField(controller: governorate, decoration: const InputDecoration(labelText: 'المحافظة')),
              TextField(controller: center, decoration: const InputDecoration(labelText: 'المركز / المنطقة')),
              TextField(controller: address, maxLines: 3, decoration: const InputDecoration(labelText: 'العنوان بالتفصيل')),
              CheckboxListTile(
                value: makeDefault,
                onChanged: (value) => setDialogState(() => makeDefault = value ?? false),
                title: const Text('اجعله عنواني الافتراضي'),
                contentPadding: EdgeInsets.zero,
              ),
              const Text('يتم حفظ العنوان داخل حسابك، ولا يظهر للعملاء الآخرين.',
                  style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () {
                if (label.text.trim().isEmpty || governorate.text.trim().isEmpty ||
                    center.text.trim().isEmpty || address.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('أكمل اسم العنوان والمحافظة والمركز والعنوان التفصيلي.'),
                  ));
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('حفظ العنوان'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      try {
        await DughryCustomerAuthStore.saveAddress(
          addressId: existing?['id'] as String?,
          label: label.text,
          governorate: governorate.text,
          center: center.text,
          addressText: address.text,
          makeDefault: makeDefault,
          latitude: (existing?['latitude'] as num?)?.toDouble() ?? DughryLocationStore.currentLatitude,
          longitude: (existing?['longitude'] as num?)?.toDouble() ?? DughryLocationStore.currentLongitude,
        );
        if (mounted) setState(() {});
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذر حفظ العنوان: $error')),
        );
      }
    }
    label.dispose();
    governorate.dispose();
    center.dispose();
    address.dispose();
  }

  // Use Android's system gallery picker directly. Avoid launching a second
  // native cropper activity, which was closing the app on some devices.
  Future<XFile?> _pickCroppedProfilePhoto() async {
    return ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
      maxWidth: 1600,
      maxHeight: 1600,
    );
  }

  Future<void> _pickSignupPhoto() async {
    try {
      final picked = await _pickCroppedProfilePhoto();
      if (picked != null && mounted) setState(() => _pickedSignupPhoto = picked);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر قص الصورة: $error')),
      );
    }
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final picked = await _pickCroppedProfilePhoto();
      if (picked == null || !mounted) return;
      setState(() => _uploadingPhoto = true);
      await DughryCustomerAuthStore.saveProfileImage(picked);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('تم حفظ الصورة الشخصية على خادم دوجري.'),
        ));
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر اختيار أو حفظ الصورة: $error'),
      ));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  ThemeData _customerPanelTheme(BuildContext context) {
    final base = Theme.of(context);
    const radius = BorderRadius.all(Radius.circular(12));
    return base.copyWith(
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: DughryColors.goldBright,
        secondary: DughryColors.goldPrimary,
        surface: DughryColors.royalNavySurface,
        onSurface: DughryColors.silverBright,
        error: DughryColors.crimsonRed,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: DughryColors.silverBright,
        displayColor: DughryColors.silverBright,
      ),
      iconTheme: const IconThemeData(color: DughryColors.goldBright),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DughryColors.royalNavySurface,
        labelStyle: const TextStyle(color: DughryColors.silverMuted),
        floatingLabelStyle: const TextStyle(color: DughryColors.goldBright),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: DughryColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: DughryColors.goldBright, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = DughryCustomerAuthStore.profile ?? <String, dynamic>{};
    if (DughryCustomerAuthStore.isSignedIn) {
      return Theme(data: _customerPanelTheme(context), child: Card(
        color: DughryColors.royalNavyCard,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FutureBuilder<String?>(
                future: DughryCustomerAuthStore.profileImageUrl(),
                builder: (context, snapshot) => Container(
                  width: 86,
                  height: 86,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    color: DughryColors.royalNavySurface,
                    shape: BoxShape.circle,
                  ),
                  child: snapshot.data == null || snapshot.hasError
                      ? const Icon(Icons.person_rounded,
                          color: DughryColors.silverBright, size: 38)
                      : Image.network(
                          snapshot.data!,
                          width: 86,
                          height: 86,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.person_rounded,
                            color: DughryColors.silverBright,
                            size: 38,
                          ),
                        ),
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
              const Text('حسابك وبياناتك محفوظة على خادم دوجري.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _editCustomerDetails,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('استكمال أو تعديل بياناتي'),
              ),
              if ((dughrySupabase.auth.currentUser?.email ?? '').isEmpty) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _linkingGoogle ? null : () async {
                    setState(() => _linkingGoogle = true);
                    try {
                      await DughryCustomerAuthStore.linkGoogleToCurrentAccount();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('جارٍ ربط حسابك الحالي بحساب Google. أكمل اختيار البريد نفسه عند ظهوره.')),
                        );
                      }
                    } catch (error) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر ربط Google: $error')),
                      );
                    } finally {
                      if (mounted) setState(() => _linkingGoogle = false);
                    }
                  },
                  icon: _linkingGoogle
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.link_rounded),
                  label: Text(_linkingGoogle ? 'جارٍ ربط Google...' : 'ربط هذا الحساب ببريد Google'),
                ),
              ],
              const SizedBox(height: 12),
              Text('البريد: ${dughrySupabase.auth.currentUser?.email ?? 'اربط حساب Google لاستعادة الحساب لاحقًا'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('الهاتف: ${profile['phone'] ?? 'غير مسجل'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('المحافظة: ${profile['governorate_ar'] ?? 'غير محددة'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('المنطقة: ${profile['center_ar'] ?? 'غير محددة'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('بلد الإقامة: ${profile['country_ar'] ?? 'مصر'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              Text('مكان العمل: ${(profile['workplace_text'] as String?)?.isNotEmpty == true ? profile['workplace_text'] : 'غير محدد'}',
                  style: const TextStyle(color: DughryColors.textLight)),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(child: Text('عناويني المحفوظة',
                      style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w800))),
                  IconButton(
                    onPressed: _busy ? null : () => _showAddressEditor(),
                    icon: const Icon(Icons.add_location_alt_rounded, color: DughryColors.goldBright),
                    tooltip: 'إضافة عنوان',
                  ),
                ],
              ),
              if (DughryCustomerAuthStore.addresses.isEmpty)
                const Text('لم تحفظ عناوين بعد. أضف عنوانك لتسهيل الطلبات القادمة.',
                    style: TextStyle(color: DughryColors.textSecondary, fontSize: 11))
              else
                ...DughryCustomerAuthStore.addresses.map((address) => Card(
                  color: DughryColors.royalNavySurface,
                  child: ListTile(
                    dense: true,
                    title: Text('${address['label'] ?? 'عنوان'} ${address['is_default'] == true ? '• افتراضي' : ''}',
                        style: const TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.w700)),
                    subtitle: Text('${address['governorate_ar'] ?? ''}، ${address['center_ar'] ?? ''}\n${address['address_text'] ?? ''}',
                        style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                    isThreeLine: true,
                    trailing: PopupMenuButton<String>(
                      onSelected: (action) async {
                        try {
                          if (action == 'default') {
                            await DughryCustomerAuthStore.setDefaultAddress(address['id'] as String);
                          } else if (action == 'edit') {
                            await _showAddressEditor(existing: address);
                            return;
                          } else if (action == 'delete') {
                            await DughryCustomerAuthStore.deleteAddress(address['id'] as String);
                          }
                          if (mounted) setState(() {});
                        } catch (error) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('تعذر تحديث العنوان: $error')),
                          );
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'default', child: Text('تعيين كافتراضي')),
                        PopupMenuItem(value: 'edit', child: Text('تعديل')),
                        PopupMenuItem(value: 'delete', child: Text('حذف')),
                      ],
                    ),
                  ),
                )),
              const SizedBox(height: 14),
              const Text(
                'بيانات حسابك محفوظة على خادم دوجري، ويمكنك استخدام السلة وطلباتي مباشرة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: _busy || _uploadingPhoto ? null : () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: DughryColors.royalNavyCard,
                      title: const Text('تسجيل الخروج',
                          style: TextStyle(color: DughryColors.silverBright)),
                      content: const Text(
                        'هل تريد تسجيل الخروج من حساب العميل؟ بيانات حسابك وطلباتك وعناوينك ستظل محفوظة على الخادم.',
                        style: TextStyle(color: DughryColors.textLight),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('إلغاء'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('تسجيل الخروج'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true) return;
                  try {
                    await DughryCustomerAuthStore.signOut();
                    widget.onChanged();
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('تم تسجيل الخروج. بياناتك وطلباتك ما زالت محفوظة.')),
                      );
                    }
                  } catch (error) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('تعذر تسجيل الخروج: $error')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('تسجيل الخروج من حساب العميل'),
              ),
            ],
          ),
        ),
      ));
    }

    return Theme(data: _customerPanelTheme(context), child: Card(
      color: DughryColors.royalNavyCard,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('ابدأ استخدام دوجري مجانًا',
                style: TextStyle(
                  color: DughryColors.silverBright,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                )),
            const SizedBox(height: 8),
            const Text(
              'سجّل باستخدام حساب Google أولاً حتى يرتبط حسابك ببريدك، وتقدر تسجّل خروج وترجع لنفس الحساب. لا نرسل رسائل SMS أو OTP.',
              style: TextStyle(color: DughryColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: (_busy || _googleBusy) ? null : _signInWithGoogle,
              icon: _googleBusy
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('G', style: TextStyle(
                      color: Color(0xFF4285F4), fontSize: 18,
                      fontWeight: FontWeight.w900)),
              label: Text(_googleBusy ? 'جارٍ الاتصال بـ Google...' : 'المتابعة باستخدام Google'),
            ),
            const SizedBox(height: 6),
            const Text('استخدم نفس حساب Google في كل مرة للرجوع إلى حسابك وطلباتك.',
                textAlign: TextAlign.center,
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 10)),
            const SizedBox(height: 14),
            Center(
              child: InkWell(
                onTap: _busy ? null : _pickSignupPhoto,
                borderRadius: BorderRadius.circular(48),
                child: Container(
                  width: 86,
                  height: 86,
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    color: DughryColors.royalNavySurface,
                    shape: BoxShape.circle,
                  ),
                  child: _pickedSignupPhoto == null
                      ? const Icon(Icons.add_a_photo_rounded,
                          color: DughryColors.silverBright, size: 30)
                      : Image.file(
                          File(_pickedSignupPhoto!.path),
                          width: 86,
                          height: 86,
                          fit: BoxFit.contain,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            const Text('اضغط لاختيار صورتك الشخصية (اختياري)',
                textAlign: TextAlign.center,
                style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'اسمك'),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'رقم الهاتف للتواصل'),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: _country,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'بلد الإقامة'),
            ),
            const SizedBox(height: 9),
            TextField(
              controller: _workplace,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'مكان العمل أو المنطقة التي تتعامل منها (اختياري)'),
            ),
            const SizedBox(height: 9),
            Text(
              'المحافظة والمنطقة المختارة: ${DughryLocationStore.currentGovernorate.nameAr} — ${DughryLocationStore.selectedCenter}',
              style: const TextStyle(color: DughryColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy ? null : _createAccount,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.arrow_forward_rounded),
              label: Text(_busy ? 'جارٍ تجهيز حسابك...' : 'إنشاء حساب مجاني'),
            ),
          ],
        ),
      ),
    ));
  }
}
