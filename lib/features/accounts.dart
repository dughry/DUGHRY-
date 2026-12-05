part of dughry;

enum RegistrationStatus {
  active('نشط ومفعل فوراً'),
  pendingAdmin('بانتظار موافقة الإدارة'),
  rejected('مرفوض - يرجى مراجعة البيانات'),
  suspended('موقوف مؤقتاً');

  final String labelAr;
  const RegistrationStatus(this.labelAr);
}

class RegistrationRequestRecord {
  final String id;
  final UserRoleType role;
  final String fullName;
  final String phone;
  final String governorateAr;
  final String addressOrCenter;
  final String primaryDetail;
  final String secondaryDetail;
  final int gracePeriodDays;
  final RegistrationStatus status;
  final DateTime createdAt;
  final String? profileImagePath;
  final bool acceptedContract;
  final String? contractVersion;
  final DateTime? acceptedAt;
  final Map<String, dynamic> transportDetails;

  RegistrationRequestRecord({
    required this.id,
    required this.role,
    required this.fullName,
    required this.phone,
    required this.governorateAr,
    required this.addressOrCenter,
    required this.primaryDetail,
    required this.secondaryDetail,
    this.gracePeriodDays = 0,
    required this.status,
    DateTime? createdAt,
    this.profileImagePath,
    this.acceptedContract = false,
    this.contractVersion,
    this.acceptedAt,
    this.transportDetails = const {},
  }) : createdAt = createdAt ?? DateTime.now();

  RegistrationRequestRecord copyWithProfileImage(String? path) => RegistrationRequestRecord(
    id: id, role: role, fullName: fullName, phone: phone,
    governorateAr: governorateAr, addressOrCenter: addressOrCenter,
    primaryDetail: primaryDetail, secondaryDetail: secondaryDetail,
    gracePeriodDays: gracePeriodDays, status: status, createdAt: createdAt,
    profileImagePath: path ?? profileImagePath, acceptedContract: acceptedContract,
    contractVersion: contractVersion, acceptedAt: acceptedAt,
    transportDetails: transportDetails,
  );
}

class ProviderDirectoryRecord {
  final String id;
  final UserRoleType role;
  final String fullName;
  final String governorateAr;
  final String addressOrCenter;
  final String categoryKey;
  final String primaryDetail;
  final String? profileImagePath;
  final String? businessImagePath;

  const ProviderDirectoryRecord({
    required this.id,
    required this.role,
    required this.fullName,
    required this.governorateAr,
    required this.addressOrCenter,
    required this.categoryKey,
    required this.primaryDetail,
    this.profileImagePath,
    this.businessImagePath,
  });

  factory ProviderDirectoryRecord.fromRemote(Map<String, dynamic> row) {
    final categoryKey = UserRoleType.normalizeCategoryKey(
      row['category_key'] as String? ?? '',
    );
    return ProviderDirectoryRecord(
      id: row['provider_id'] as String,
      role: UserRoleType.fromCategoryKey(categoryKey) ??
          UserRoleType.values.firstWhere(
            (role) => role.name == row['role'],
            orElse: () => UserRoleType.customer,
          ),
      fullName: row['display_name'] as String? ?? '',
      governorateAr: row['governorate_ar'] as String? ?? '',
      addressOrCenter: DughryLocationStore.canonicalServiceCityLabel(row['center_ar'] as String? ?? ''),
      categoryKey: categoryKey,
      primaryDetail: row['primary_detail'] as String? ?? '',
      profileImagePath: row['profile_image_path'] as String?,
      businessImagePath: row['business_image_path'] as String?,
    );
  }
}

class DughryAdminSessionStore {
  static const String _sessionKey = 'dughry_admin_session_v1';
  static StreamSubscription<AuthState>? _subscription;

  static Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_sessionKey);
    if (saved != null && saved.isNotEmpty) {
      try {
        await dughryAdminSupabase.auth.recoverSession(saved);
        dughryAdminSupabase.auth.startAutoRefresh();
        await persistCurrent();
      } catch (_) {
        await prefs.remove(_sessionKey);
      }
    }
    _subscription ??= dughryAdminSupabase.auth.onAuthStateChange.listen((state) {
      unawaited(_save(state.session));
    });
  }

  static Future<void> persistCurrent() async {
    await _save(dughryAdminSupabase.auth.currentSession);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  static Future<void> _save(Session? session) async {
    final prefs = await SharedPreferences.getInstance();
    if (session == null) {
      await prefs.remove(_sessionKey);
    } else {
      await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    }
  }
}

class DughryPortalStore {
  static final List<RegistrationRequestRecord> records = [];
  static final List<ProviderDirectoryRecord> publicProviders = [];

  static RegistrationRequestRecord? latestCustomerSession;
  static RegistrationRequestRecord? latestActiveSession;
  static bool _adminPreviewSession = false;
  static bool get isAdminPreviewSession => _adminPreviewSession;

  // وضع معاينة محلي لفتح واجهة الإدارة دون اتصال بحساب خادمي.
  // لا يمنح صلاحيات Supabase ولا يتيح اعتماد الطلبات على الخادم.
  static void signInAdminPreview(String pin) {
    if (pin != '1234') {
      throw StateError('الرقم السري غير صحيح.');
    }
    _adminPreviewSession = true;
  }

  static bool get isAdminAuthenticated {
    final user = dughryAdminSupabase.auth.currentUser;
    return user != null && user.appMetadata['role'] == 'admin';
  }

  static Future<void> signInAdmin({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw StateError('أدخل البريد الإلكتروني وكلمة المرور.');
    }
    final response = await dughryAdminSupabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null || user.appMetadata['role'] != 'admin') {
      await dughryAdminSupabase.auth.signOut();
      throw StateError('هذا الحساب غير مصرح له بدخول لوحة الإدارة.');
    }
    _adminPreviewSession = false;
    dughryAdminSupabase.auth.startAutoRefresh();
    await DughryAdminSessionStore.persistCurrent();
    try {
      await DughryNotificationStore.startRealtime();
    } catch (_) {
      // Authentication remains valid even if the inbox is temporarily offline.
    }
  }

  static Future<void> signOutAdmin() async {
    // Leave local cart and customer-side cached data untouched when switching
    // away from the admin identity. Preview mode must not hide a real admin
    // session that is still active underneath it.
    _adminPreviewSession = false;
    if (isAdminAuthenticated) {
      await DughryNotificationStore.stopRealtime();
      await dughryAdminSupabase.auth.signOut();
      dughryAdminSupabase.auth.stopAutoRefresh();
      await DughryAdminSessionStore.clear();
    }
  }

  static RegistrationRequestRecord _recordFromRemote(Map<String, dynamic> row) {
    final providerType = row['provider_type'] as String?;
    final roleName = providerType != null && providerType.isNotEmpty
        ? providerType
        : row['role'] as String? ?? 'customer';
    final statusName = row['status'] as String? ?? 'pendingAdmin';
    return RegistrationRequestRecord(
      id: row['id'] as String,
      role: UserRoleType.values.firstWhere(
        (role) => role.name == roleName,
        orElse: () => UserRoleType.customer,
      ),
      fullName: row['full_name'] as String? ?? '',
      phone: row['phone'] as String? ?? '',
      governorateAr: row['governorate_ar'] as String? ?? '',
      addressOrCenter: row['address_or_center'] as String? ?? '',
      primaryDetail: row['primary_detail'] as String? ?? '',
      secondaryDetail: row['secondary_detail'] as String? ?? '',
      gracePeriodDays: (row['grace_period_days'] as num?)?.toInt() ?? 0,
      status: RegistrationStatus.values.firstWhere(
        (status) => status.name == statusName,
        orElse: () => RegistrationStatus.pendingAdmin,
      ),
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      profileImagePath: row['profile_image_path'] as String?,
      acceptedContract: row['accepted_contract'] as bool? ?? false,
      contractVersion: row['contract_version'] as String?,
      acceptedAt: DateTime.tryParse(row['accepted_at'] as String? ?? ''),
      transportDetails: Map<String, dynamic>.from(row['transport_details'] as Map? ?? const {}),
    );
  }

  static const int _publicDirectoryPageSize = 500;
  static const Duration _publicDirectoryCacheDuration = Duration(seconds: 30);
  static DateTime? _publicDirectoryLoadedAt;
  static Future<void>? _publicDirectoryRefreshInFlight;

  // Load only providers relevant to the selected category and governorate.
  // This avoids downloading the entire public directory when a customer opens
  // one category. The UI applies the selected center/area filter locally.
  static Future<List<ProviderDirectoryRecord>> loadPublicProvidersForCategory({
    required String categoryId,
    required String governorateAr,
    int limit = 100,
  }) async {
    final rows = await dughrySupabase
        .from('provider_directory')
        .select('provider_id, role, display_name, governorate_ar, center_ar, category_key, primary_detail, profile_image_path, business_image_path')
        .eq('status', 'active')
        .eq('category_key', categoryId)
        .eq('governorate_ar', governorateAr)
        .order('display_name', ascending: true)
        .order('provider_id', ascending: true)
        .limit(limit);
    return (rows as List<dynamic>)
        .map((row) => ProviderDirectoryRecord.fromRemote(
              Map<String, dynamic>.from(row as Map),
            ))
        .toList(growable: false);
  }

  static Future<void> refreshPublicDirectory({bool force = false}) async {
    final now = DateTime.now();
    if (!force &&
        _publicDirectoryLoadedAt != null &&
        now.difference(_publicDirectoryLoadedAt!) < _publicDirectoryCacheDuration) {
      return;
    }
    final pending = _publicDirectoryRefreshInFlight;
    if (pending != null) return pending;

    final refresh = () async {
      final providers = <ProviderDirectoryRecord>[];
      for (var offset = 0; ; offset += _publicDirectoryPageSize) {
        final rows = await dughrySupabase
            .from('provider_directory')
            .select('provider_id, role, display_name, governorate_ar, center_ar, category_key, primary_detail, profile_image_path, business_image_path')
            .eq('status', 'active')
            .order('display_name', ascending: true)
            .order('provider_id', ascending: true)
            .range(offset, offset + _publicDirectoryPageSize - 1);
        final page = rows as List<dynamic>;
        providers.addAll(
          page.map((row) => ProviderDirectoryRecord.fromRemote(
                Map<String, dynamic>.from(row as Map),
              )),
        );
        if (page.length < _publicDirectoryPageSize) break;
      }
      publicProviders
        ..clear()
        ..addAll(providers);
      _publicDirectoryLoadedAt = DateTime.now();
    }();

    _publicDirectoryRefreshInFlight = refresh;
    try {
      await refresh;
    } finally {
      _publicDirectoryRefreshInFlight = null;
    }
  }

  static Future<void> refreshRemoteRequests() async {
    if (!isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final rows = await dughryAdminSupabase
        .from('registration_requests')
        .select()
        .order('created_at', ascending: false);
    final remoteRecords = (rows as List<dynamic>)
        .map((row) => _recordFromRemote(Map<String, dynamic>.from(row as Map)))
        .toList();
    final remoteIds = remoteRecords.map((record) => record.id).toSet();
    records.removeWhere((record) =>
        record.role != UserRoleType.customer && remoteIds.contains(record.id));
    records.addAll(remoteRecords);
    records.sort((left, right) => right.createdAt.compareTo(left.createdAt));
    await _persistRecords();
  }

  static Future<void> updateRemoteStatus(
    String id,
    RegistrationStatus newStatus,
  ) async {
    if (_adminPreviewSession) {
      updateStatus(id, newStatus);
      await _persistRecords();
      return;
    }
    if (!isAdminAuthenticated) {
      throw StateError('انتهت جلسة الإدارة. سجل الدخول مرة أخرى.');
    }
    final updated = await dughryAdminSupabase
        .from('registration_requests')
        .update({'status': newStatus.name})
        .eq('id', id)
        .select('id');
    if ((updated as List).isEmpty) {
      throw StateError('لم يتم تحديث الطلب على الخادم.');
    }
    updateStatus(id, newStatus);
  }

  static Future<void> restoreRecords() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = jsonDecode(prefs.getString('registration_records_v1') ?? '[]') as List<dynamic>;
      records
        ..clear()
        ..addAll(raw.map((item) {
          final value = Map<String, dynamic>.from(item as Map);
          return RegistrationRequestRecord(
            id: value['id'] as String,
            role: UserRoleType.values.firstWhere((role) => role.name == value['role'],
              orElse: () => UserRoleType.customer),
            fullName: value['fullName'] as String? ?? '',
            phone: value['phone'] as String? ?? '',
            governorateAr: value['governorateAr'] as String? ?? '',
            addressOrCenter: value['addressOrCenter'] as String? ?? '',
            primaryDetail: value['primaryDetail'] as String? ?? '',
            secondaryDetail: value['secondaryDetail'] as String? ?? '',
            gracePeriodDays: (value['gracePeriodDays'] as num?)?.toInt() ?? 0,
            status: RegistrationStatus.values.firstWhere((status) => status.name == value['status'],
              orElse: () => RegistrationStatus.pendingAdmin),
            createdAt: DateTime.tryParse(value['createdAt'] as String? ?? '') ?? DateTime.now(),
            profileImagePath: value['profileImagePath'] as String?,
            acceptedContract: value['acceptedContract'] as bool? ?? false,
            contractVersion: value['contractVersion'] as String?,
            acceptedAt: DateTime.tryParse(value['acceptedAt'] as String? ?? ''),
          );
        }));
      final activeRecords = records.where((r) => r.status == RegistrationStatus.active).toList();
      final customerRecords = records.where((r) => r.role == UserRoleType.customer).toList();
      latestActiveSession = activeRecords.isEmpty ? null : activeRecords.first;
      latestCustomerSession = customerRecords.isEmpty ? null : customerRecords.first;
    } catch (_) {
      records.clear();
    }
  }

  static Future<void> _persistRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('registration_records_v1', jsonEncode(records.map((record) => {
      'id': record.id, 'role': record.role.name, 'fullName': record.fullName,
      'phone': record.phone, 'governorateAr': record.governorateAr,
      'addressOrCenter': record.addressOrCenter, 'primaryDetail': record.primaryDetail,
      'secondaryDetail': record.secondaryDetail, 'gracePeriodDays': record.gracePeriodDays,
      'status': record.status.name, 'createdAt': record.createdAt.toIso8601String(),
      'profileImagePath': record.profileImagePath, 'acceptedContract': record.acceptedContract,
      'contractVersion': record.contractVersion, 'acceptedAt': record.acceptedAt?.toIso8601String(),
    }).toList()));
  }

  static Future<void> addRequest(RegistrationRequestRecord record) async {
    if (record.role != UserRoleType.customer) {
      final providerUser = dughrySupabase.auth.currentUser;
      if (providerUser == null || providerUser.appMetadata['role'] == 'admin') {
        throw StateError('سجّل الدخول بحسابك الشخصي أولاً، ثم أكمل طلب مقدم الخدمة.');
      }
      final existingProvider = await dughrySupabase
          .from('registration_requests')
          .select('id, provider_type, status')
          .eq('user_id', providerUser.id)
          .inFilter('role', ['merchant', 'doctor', 'technician'])
          .maybeSingle();
      if (existingProvider != null) {
        throw StateError('هذا الحساب لديه نشاط تجاري بالفعل. لا يمكن فتح نشاط ثانٍ بنفس الحساب.');
      }
      await dughrySupabase.from('registration_requests').insert({
        'id': record.id,
        'user_id': providerUser.id,
        'email': providerUser.email,
        // Keep the existing merchant storage role so current database policies
        // remain unchanged; provider_type stores the independent account type.
        'role': record.role.isProvider ? 'merchant' : record.role.name,
        'provider_type': record.role.isProvider ? record.role.name : null,
        'full_name': record.fullName,
        'phone': record.phone,
        'governorate_ar': record.governorateAr,
        'address_or_center': record.addressOrCenter,
        'primary_detail': record.primaryDetail,
        'secondary_detail': record.secondaryDetail,
        'grace_period_days': record.gracePeriodDays,
        'status': 'pendingAdmin',
        'created_at': record.createdAt.toUtc().toIso8601String(),
        'profile_image_path': record.profileImagePath ?? DughryCustomerAuthStore.profile?['profile_image_path'],
        'accepted_contract': record.acceptedContract,
        'contract_version': record.contractVersion,
        'accepted_at': record.acceptedAt?.toUtc().toIso8601String(),
        if (record.role == UserRoleType.transportProvider) 'transport_details': record.transportDetails,
      });
    }
    records.insert(0, record);
    latestActiveSession = record;
    if (record.role == UserRoleType.customer) {
      latestCustomerSession = record;
    }
    await _persistRecords();
  }

  static Future<Map<String, dynamic>> signInProvider({
    required String email,
    required String password,
    required UserRoleType role,
  }) async {
    final response = await dughrySupabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    if (user == null) {
      throw StateError('تعذر تسجيل الدخول. راجع البريد وكلمة المرور.');
    }
    final application = await dughrySupabase
        .from('registration_requests')
        .select('id, role, provider_type, status, full_name')
        .eq('user_id', user.id)
        .maybeSingle();
    if (application == null) {
      return <String, dynamic>{
        'id': '',
        'role': role.name,
        'status': 'not_submitted',
        'full_name': '',
      };
    }
    final providerType = application['provider_type'] as String?;
    final storedRole = application['role'] as String?;
    String? categoryKey;
    if (providerType == 'merchant' || storedRole == 'merchant') {
      final directory = await dughrySupabase
          .from('provider_directory')
          .select('category_key')
          .eq('provider_id', application['id'] as String)
          .maybeSingle();
      categoryKey = directory?['category_key'] as String?;
    }
    final resolvedRole = UserRoleType.fromProviderRecord(
      providerType: providerType,
      storedRole: storedRole,
      categoryKey: categoryKey,
    );
    if (resolvedRole != role) {
      await dughrySupabase.auth.signOut();
      throw StateError('نوع النشاط المرتبط بهذا البريد لا يطابق النوع المختار.');
    }
    if (application['status'] != 'active') {
      throw StateError('حساب مقدم الخدمة ما زال بانتظار اعتماد الإدارة أو تمت مراجعته.');
    }
    return Map<String, dynamic>.from(application);
  }

  static Future<void> deleteRemoteRecord(String id) async {
    if (_adminPreviewSession) {
      records.removeWhere((record) => record.id == id);
      await _persistRecords();
      return;
    }
    if (!isAdminAuthenticated) {
      throw StateError('يجب تسجيل الدخول بحساب إداري موثق أولاً.');
    }
    final deleted = await dughryAdminSupabase
        .from('registration_requests')
        .delete()
        .eq('id', id)
        .select('id');
    if ((deleted as List).isEmpty) {
      throw StateError('لم يتم حذف الحساب من خادم دوجري.');
    }
    records.removeWhere((record) => record.id == id);
    await _persistRecords();
  }

  static void updateStatus(String id, RegistrationStatus newStatus) {
    final idx = records.indexWhere((r) => r.id == id);
    if (idx != -1) {
      final old = records[idx];
      records[idx] = RegistrationRequestRecord(
        id: old.id,
        role: old.role,
        fullName: old.fullName,
        phone: old.phone,
        governorateAr: old.governorateAr,
        addressOrCenter: old.addressOrCenter,
        primaryDetail: old.primaryDetail,
        secondaryDetail: old.secondaryDetail,
        gracePeriodDays: old.gracePeriodDays,
        status: newStatus,
        createdAt: old.createdAt,
        profileImagePath: old.profileImagePath,
        acceptedContract: old.acceptedContract,
        contractVersion: old.contractVersion,
        acceptedAt: old.acceptedAt,
      );
      unawaited(_persistRecords());
    }
  }
}

class RoleRegistrationForm extends StatefulWidget {
  final UserRoleType role;
  final VoidCallback onSubmitted;

  const RoleRegistrationForm({
    super.key,
    required this.role,
    required this.onSubmitted,
  });

  @override
  State<RoleRegistrationForm> createState() => _RoleRegistrationFormState();
}

class _RoleRegistrationFormState extends State<RoleRegistrationForm> {
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _activityOrSpecCtrl = TextEditingController();
  final _secondaryCtrl = TextEditingController();
  bool _googleBusy = false;
  StreamSubscription<AuthState>? _authSubscription;

  String _selectedGov = DughryLocationStore.currentGovernorate.nameAr;
  String _selectedCenter = '';
  int _experienceYears = 3;
  File? _profileImage;
  bool _acceptedContract = false;
  final ImagePicker _imagePicker = ImagePicker();
  final GlobalKey<_TransportRegistrationSectionState> _transportKey = GlobalKey<_TransportRegistrationSectionState>();

  final List<String> _medicalSpecialties = [
    'طب عام وأسرة',
    'باطنة وقلب',
    'أطفال وحديثي الولادة',
    'عظام وعلاج طبيعي',
    'أسنان وجراحة فم',
    'نساء وتوليد',
  ];

  final List<String> _technicianCrafts = [
    'كهرباء منازل ولوحات',
    'سباكة وصيانة صحية',
    'تكييف وتبريد',
    'نجارة وألوميتال',
    'صيانة أجهزة منزلية وموبايل',
  ];

  @override
  void initState() {
    super.initState();
    _authSubscription = dughrySupabase.auth.onAuthStateChange.listen((state) async {
      if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.userUpdated ||
          state.event == AuthChangeEvent.tokenRefreshed) {
        try {
          await DughryCustomerAuthStore.restoreSession();
        } catch (_) {
          // Keep the selected provider form available while profile sync retries.
        }
      }
      if (mounted) setState(() {});
    });
    final initialGov = DughryLocationStore.governorates.firstWhere(
      (gov) => gov.nameAr == _selectedGov,
      orElse: () => DughryLocationStore.governorates.first,
    );
    final initialAreas = DughryLocationStore.areasForGovernorate(initialGov.id);
    _selectedCenter = initialAreas.contains(DughryLocationStore.selectedCenter)
        ? DughryLocationStore.selectedCenter
        : (initialAreas.isNotEmpty ? initialAreas.first : '');
    if (widget.role == UserRoleType.doctor) {
      _activityOrSpecCtrl.text = _medicalSpecialties.first;
    } else if (widget.role == UserRoleType.technician) {
      _activityOrSpecCtrl.text = _technicianCrafts.first;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _activityOrSpecCtrl.dispose();
    _secondaryCtrl.dispose();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _continueWithGoogle() async {
    if (dughrySupabase.auth.currentUser != null) return;
    setState(() => _googleBusy = true);
    try {
      await DughryCustomerAuthStore.signInWithGoogle();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('تعذر بدء الدخول باستخدام Google: $error'),
        ));
      }
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _pickProfileImage() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (picked != null && mounted) {
        setState(() => _profileImage = File(picked.path));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح الاستوديو. حاول مرة أخرى.')),
      );
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isCustomer = widget.role == UserRoleType.customer;
    if (!isCustomer && !_acceptedContract) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يجب قراءة اتفاقية دوجري والموافقة عليها أولاً.'),
        ),
      );
      return;
    }
    final primaryDetail = switch (widget.role) {
      UserRoleType.doctor => _activityOrSpecCtrl.text.trim().isEmpty
          ? _medicalSpecialties.first
          : _activityOrSpecCtrl.text.trim(),
      UserRoleType.technician => _activityOrSpecCtrl.text.trim().isEmpty
          ? _technicianCrafts.first
          : _activityOrSpecCtrl.text.trim(),
      UserRoleType.customer => 'حساب عميل مباشر',
      UserRoleType.admin => 'إدارة المنصة',
      _ => widget.role.labelAr,
    };

    final secondaryDetail = switch (widget.role) {
      UserRoleType.doctor => _secondaryCtrl.text.trim().isEmpty
          ? 'بيانات العيادة'
          : _secondaryCtrl.text.trim(),
      UserRoleType.technician =>
        'خبرة $_experienceYears سنوات - ${_secondaryCtrl.text.trim().isEmpty ? _selectedCenter : _secondaryCtrl.text.trim()}',
      UserRoleType.customer || UserRoleType.admin => _secondaryCtrl.text.trim(),
      _ => _activityOrSpecCtrl.text.trim().isEmpty
          ? 'نشاط في $_selectedGov - $_selectedCenter'
          : _activityOrSpecCtrl.text.trim(),
    };

    Map<String, dynamic> transportDetails = const {};
    if (widget.role == UserRoleType.transportProvider) {
      try {
        transportDetails = await (_transportKey.currentState?.prepareAndUpload() ?? Future.value(const {}));
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))));
        return;
      }
    }

    final record = RegistrationRequestRecord(
      id: 'REQ-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
      role: widget.role,
      fullName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      governorateAr: _selectedGov,
      addressOrCenter: '$_selectedCenter${_addressCtrl.text.trim().isEmpty ? '' : ' - ${_addressCtrl.text.trim()}'}',
      primaryDetail: primaryDetail,
      secondaryDetail: secondaryDetail,
      gracePeriodDays: 0,
      status: isCustomer
          ? RegistrationStatus.active
          : RegistrationStatus.pendingAdmin,
      profileImagePath: _profileImage?.path,
      acceptedContract: !isCustomer && _acceptedContract,
      contractVersion: isCustomer ? null : 'DEMO-1.0',
      acceptedAt: isCustomer ? null : DateTime.now(),
      transportDetails: transportDetails,
    );

    try {
      if (widget.role == UserRoleType.admin) {
        throw StateError('لا يمكن إنشاء حساب إدارة من شاشة تسجيل المستخدمين.');
      }
      if (isCustomer) {
        await DughryCustomerAuthStore.createOrUpdateAccount(
          fullName: record.fullName,
          phone: record.phone,
          governorate: record.governorateAr,
          center: _selectedCenter,
          country: 'مصر',
          workplace: _addressCtrl.text.trim(),
        );
        if (_profileImage != null) {
          try {
            await DughryCustomerAuthStore.saveProfileImage(XFile(_profileImage!.path));
          } catch (_) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('تم حفظ بيانات الحساب، لكن تعذر رفع الصورة. يمكنك إضافتها لاحقًا.'),
            ));
          }
        }
      } else {
        final existingUser = dughrySupabase.auth.currentUser;
        if (existingUser == null) {
          throw StateError('سجّل الدخول بحسابك الشخصي أولاً، ثم ارجع لإكمال بيانات النشاط.');
        }
        if (existingUser.appMetadata['role'] == 'admin') {
          throw StateError('استخدم حسابك الشخصي، وليس حساب الإدارة، لفتح النشاط.');
        }
        await DughryCustomerAuthStore.restoreSession();
        String? providerProfilePath;
        if (_profileImage != null) {
          final ext0 = _profileImage!.path.split('.').last.toLowerCase();
          final ext = ext0.length >= 2 && ext0.length <= 5 ? ext0 : 'jpg';
          providerProfilePath = existingUser.id + '/transport-profile-' + DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
          await dughrySupabase.storage.from('provider-profiles').uploadBinary(
            providerProfilePath!, await _profileImage!.readAsBytes(),
            fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'),
          );
        }
        await DughryPortalStore.addRequest(record.copyWithProfileImage(providerProfilePath));
      }
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
      ));
      return;
    }
    widget.onSubmitted();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFF1E2C8),
        content: Text(
          isCustomer
              ? 'تم إنشاء حسابك وحفظ بياناته على خادم دوجري'
              : 'تم حفظ طلبك على خادم دوجري بنجاح (${record.status.labelAr})',
          style: const TextStyle(color: const Color(0xFF202020)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final govNames = DughryLocationStore.governorates
        .map((g) => g.nameAr)
        .toSet()
        .toList();
    if (!govNames.contains(_selectedGov) && govNames.isNotEmpty) {
      _selectedGov = govNames.first;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFEAF5FA), borderRadius: BorderRadius.circular(18)),
      child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تسجيل حساب ${widget.role.labelAr}',
            style: const TextStyle(
              color: const Color(0xFF17344B),
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'الاسم الكامل',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'يرجى إدخال الاسم' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().length < 8) ? 'رقم هاتف غير صحيح' : null,
          ),
          if (widget.role.isProvider) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DughryColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('الحساب الشخصي المرتبط بدوجري',
                      style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(
                    dughrySupabase.auth.currentUser?.email ?? 'لم يتم تسجيل الدخول بعد',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: const Color(0xFF5F5548)),
                  ),
                  if (dughrySupabase.auth.currentUser == null) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _googleBusy ? null : _continueWithGoogle,
                      icon: const Icon(Icons.g_mobiledata_rounded),
                      label: Text(_googleBusy ? 'جارٍ فتح Google...' : 'المتابعة باستخدام Google'),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    const Text('سيُضاف النشاط إلى حساب العميل الحالي نفسه، دون إنشاء حساب جديد.',
                        style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  ],
                ],
              ),
            ),
          ],
          if (widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DughryColors.borderSubtle),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: const Color(0xFFEAF5FA),
                    backgroundImage: _profileImage == null
                        ? null
                        : FileImage(_profileImage!),
                    child: _profileImage == null
                        ? const Icon(
                            Icons.person_rounded,
                            color: DughryColors.silverBright,
                            size: 28,
                          )
                        : null,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'الصورة الشخصية أو شعار النشاط',
                          style: TextStyle(
                            color: DughryColors.textLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'اختياري - يمكنك إضافتها أو تخطيها',
                          style: TextStyle(
                            color: DughryColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickProfileImage,
                          icon: const Icon(Icons.photo_library_outlined, size: 17),
                          label: const Text('اختيار من الاستوديو'),
                        ),
                      ],
                    ),
                  ),
                  if (_profileImage != null)
                    IconButton(
                      tooltip: 'حذف الصورة',
                      onPressed: () => setState(() => _profileImage = null),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: DughryColors.crimsonRed,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _selectedGov,
            dropdownColor: DughryColors.royalNavyCard,
            decoration: const InputDecoration(
              labelText: 'المحافظة',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            items: govNames
                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                final selected = DughryLocationStore.governorates.firstWhere(
                  (gov) => gov.nameAr == val,
                  orElse: () => DughryLocationStore.governorates.first,
                );
                final areas = DughryLocationStore.areasForGovernorate(selected.id);
                setState(() {
                  _selectedGov = val;
                  _selectedCenter = areas.isNotEmpty ? areas.first : '';
                });
              }
            },
          ),
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final selected = DughryLocationStore.governorates.firstWhere(
              (gov) => gov.nameAr == _selectedGov,
              orElse: () => DughryLocationStore.governorates.first,
            );
            final areas = DughryLocationStore.areasForGovernorate(selected.id);
            return DropdownButtonFormField<String>(
              value: areas.contains(_selectedCenter) ? _selectedCenter : null,
              dropdownColor: DughryColors.royalNavyCard,
              decoration: const InputDecoration(
                labelText: 'اختر المركز أو المدينة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
              items: areas.map((area) =>
                DropdownMenuItem(value: area, child: Text(area))).toList(),
              onChanged: areas.isEmpty ? null : (value) {
                if (value != null) setState(() => _selectedCenter = value);
              },
              validator: (value) =>
                value == null || value.isEmpty ? 'اختر المركز أو المدينة' : null,
            );
          }),
          const SizedBox(height: 10),
          TextFormField(
            controller: _addressCtrl,
            decoration: const InputDecoration(
              labelText: 'اسم القرية / العنوان التفصيلي (اختياري)',
              hintText: 'اكتب اسم القرية أو الشارع ورقم العقار وأقرب علامة مميزة',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
          ),
          if (widget.role.isProvider &&
              widget.role != UserRoleType.doctor &&
              widget.role != UserRoleType.technician) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _activityOrSpecCtrl,
              decoration: InputDecoration(
                labelText: widget.role.registrationDetailLabel,
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
          ],
          if (widget.role == UserRoleType.doctor ||
              widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _activityOrSpecCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'التخصص الطبي'
                    : 'الحرفة / مجال الصيانة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _secondaryCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'رقم القيد أو بيانات العيادة'
                    : 'نطاق العمل أو ملاحظات الخبرة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
          ],
          if (widget.role == UserRoleType.transportProvider) ...[
            TransportRegistrationSection(key: _transportKey),
          ],
          if (widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('سنوات الخبرة: '),
                Expanded(
                  child: Slider(
                    value: _experienceYears.toDouble(),
                    min: 1,
                    max: 25,
                    divisions: 24,
                    label: '$_experienceYears',
                    onChanged: (v) =>
                        setState(() => _experienceYears = v.round()),
                  ),
                ),
                Text('$_experienceYears سنة'),
              ],
            ),
          ],
          if (widget.role != UserRoleType.customer &&
              widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFC49A45).withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اتفاقية مقدم الخدمة - إصدار تجريبي 1.0',
                    style: TextStyle(
                      color: DughryColors.silverBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'التسجيل في دوجري مجاني حالياً، والعمولة الحالية 0%. أي رسوم أو نسب مستقبلية يجب توضيحها في اتفاقية جديدة والحصول على موافقتك قبل تطبيقها.',
                    style: TextStyle(
                      color: DughryColors.textSecondary,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  CheckboxListTile(
                    value: _acceptedContract,
                    onChanged: (value) => setState(
                      () => _acceptedContract = value ?? false,
                    ),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: DughryColors.silverPrimary,
                    checkColor: const Color(0xFF17344B),
                    title: const Text(
                      'قرأت الشروط وأوافق على اتفاقية دوجري',
                      style: TextStyle(
                        color: DughryColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _submitForm,
            style: ElevatedButton.styleFrom(
              backgroundColor: DughryColors.silverPrimary,
              foregroundColor: DughryColors.royalNavyDeep,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'إرسال الطلب',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    ));
  }
}
).hasMatch(ext0) ? ext0 : 'jpg';
          providerProfilePath = '${existingUser.id}/transport-profile-${DateTime.now().microsecondsSinceEpoch}.$ext';
          await dughrySupabase.storage.from('provider-profiles').uploadBinary(
            providerProfilePath!, await _profileImage!.readAsBytes(),
            fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : ext == 'webp' ? 'image/webp' : 'image/jpeg'),
          );
        }
        await DughryPortalStore.addRequest(record.copyWithProfileImage(providerProfilePath));
      }
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message),
      ));
      return;
    }
    widget.onSubmitted();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: DughryColors.royalNavyCard,
        content: Text(
          isCustomer
              ? 'تم إنشاء حسابك وحفظ بياناته على خادم دوجري'
              : 'تم حفظ طلبك على خادم دوجري بنجاح (${record.status.labelAr})',
          style: const TextStyle(color: DughryColors.textLight),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final govNames = DughryLocationStore.governorates
        .map((g) => g.nameAr)
        .toSet()
        .toList();
    if (!govNames.contains(_selectedGov) && govNames.isNotEmpty) {
      _selectedGov = govNames.first;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تسجيل حساب ${widget.role.labelAr}',
            style: const TextStyle(
              color: DughryColors.silverBright,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'الاسم الكامل',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'يرجى إدخال الاسم' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            validator: (v) =>
                (v == null || v.trim().length < 8) ? 'رقم هاتف غير صحيح' : null,
          ),
          if (widget.role.isProvider) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: DughryColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('الحساب الشخصي المرتبط بدوجري',
                      style: TextStyle(color: DughryColors.silverBright, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(
                    dughrySupabase.auth.currentUser?.email ?? 'لم يتم تسجيل الدخول بعد',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: DughryColors.textSecondary),
                  ),
                  if (dughrySupabase.auth.currentUser == null) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _googleBusy ? null : _continueWithGoogle,
                      icon: const Icon(Icons.g_mobiledata_rounded),
                      label: Text(_googleBusy ? 'جارٍ فتح Google...' : 'المتابعة باستخدام Google'),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    const Text('سيُضاف النشاط إلى حساب العميل الحالي نفسه، دون إنشاء حساب جديد.',
                        style: TextStyle(color: DughryColors.textSecondary, fontSize: 11)),
                  ],
                ],
              ),
            ),
          ],
          if (widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DughryColors.borderSubtle),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 29,
                    backgroundColor: DughryColors.royalNavySurface,
                    backgroundImage: _profileImage == null
                        ? null
                        : FileImage(_profileImage!),
                    child: _profileImage == null
                        ? const Icon(
                            Icons.person_rounded,
                            color: DughryColors.silverBright,
                            size: 28,
                          )
                        : null,
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'الصورة الشخصية أو شعار النشاط',
                          style: TextStyle(
                            color: DughryColors.textLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'اختياري - يمكنك إضافتها أو تخطيها',
                          style: TextStyle(
                            color: DughryColors.textSecondary,
                            fontSize: 10,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _pickProfileImage,
                          icon: const Icon(Icons.photo_library_outlined, size: 17),
                          label: const Text('اختيار من الاستوديو'),
                        ),
                      ],
                    ),
                  ),
                  if (_profileImage != null)
                    IconButton(
                      tooltip: 'حذف الصورة',
                      onPressed: () => setState(() => _profileImage = null),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: DughryColors.crimsonRed,
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _selectedGov,
            dropdownColor: DughryColors.royalNavyCard,
            decoration: const InputDecoration(
              labelText: 'المحافظة',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
            items: govNames
                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                .toList(),
            onChanged: (val) {
              if (val != null) {
                final selected = DughryLocationStore.governorates.firstWhere(
                  (gov) => gov.nameAr == val,
                  orElse: () => DughryLocationStore.governorates.first,
                );
                final areas = DughryLocationStore.areasForGovernorate(selected.id);
                setState(() {
                  _selectedGov = val;
                  _selectedCenter = areas.isNotEmpty ? areas.first : '';
                });
              }
            },
          ),
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final selected = DughryLocationStore.governorates.firstWhere(
              (gov) => gov.nameAr == _selectedGov,
              orElse: () => DughryLocationStore.governorates.first,
            );
            final areas = DughryLocationStore.areasForGovernorate(selected.id);
            return DropdownButtonFormField<String>(
              value: areas.contains(_selectedCenter) ? _selectedCenter : null,
              dropdownColor: DughryColors.royalNavyCard,
              decoration: const InputDecoration(
                labelText: 'اختر المركز أو المدينة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
              items: areas.map((area) =>
                DropdownMenuItem(value: area, child: Text(area))).toList(),
              onChanged: areas.isEmpty ? null : (value) {
                if (value != null) setState(() => _selectedCenter = value);
              },
              validator: (value) =>
                value == null || value.isEmpty ? 'اختر المركز أو المدينة' : null,
            );
          }),
          const SizedBox(height: 10),
          TextFormField(
            controller: _addressCtrl,
            decoration: const InputDecoration(
              labelText: 'اسم القرية / العنوان التفصيلي (اختياري)',
              hintText: 'اكتب اسم القرية أو الشارع ورقم العقار وأقرب علامة مميزة',
              filled: true,
              fillColor: DughryColors.royalNavyCard,
            ),
          ),
          if (widget.role.isProvider &&
              widget.role != UserRoleType.doctor &&
              widget.role != UserRoleType.technician) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _activityOrSpecCtrl,
              decoration: InputDecoration(
                labelText: widget.role.registrationDetailLabel,
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
          ],
          if (widget.role == UserRoleType.doctor ||
              widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: _activityOrSpecCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'التخصص الطبي'
                    : 'الحرفة / مجال الصيانة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _secondaryCtrl,
              decoration: InputDecoration(
                labelText: widget.role == UserRoleType.doctor
                    ? 'رقم القيد أو بيانات العيادة'
                    : 'نطاق العمل أو ملاحظات الخبرة',
                filled: true,
                fillColor: DughryColors.royalNavyCard,
              ),
            ),
          ],
          if (widget.role == UserRoleType.transportProvider) ...[
            TransportRegistrationSection(key: _transportKey),
          ],
          if (widget.role == UserRoleType.technician) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('سنوات الخبرة: '),
                Expanded(
                  child: Slider(
                    value: _experienceYears.toDouble(),
                    min: 1,
                    max: 25,
                    divisions: 24,
                    label: '$_experienceYears',
                    onChanged: (v) =>
                        setState(() => _experienceYears = v.round()),
                  ),
                ),
                Text('$_experienceYears سنة'),
              ],
            ),
          ],
          if (widget.role != UserRoleType.customer &&
              widget.role != UserRoleType.admin) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: DughryColors.royalNavyCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DughryColors.silverPrimary.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اتفاقية مقدم الخدمة - إصدار تجريبي 1.0',
                    style: TextStyle(
                      color: DughryColors.silverBright,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'التسجيل في دوجري مجاني حالياً، والعمولة الحالية 0%. أي رسوم أو نسب مستقبلية يجب توضيحها في اتفاقية جديدة والحصول على موافقتك قبل تطبيقها.',
                    style: TextStyle(
                      color: DughryColors.textSecondary,
                      fontSize: 11,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 7),
                  CheckboxListTile(
                    value: _acceptedContract,
                    onChanged: (value) => setState(
                      () => _acceptedContract = value ?? false,
                    ),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: DughryColors.silverPrimary,
                    checkColor: DughryColors.royalNavyDeep,
                    title: const Text(
                      'قرأت الشروط وأوافق على اتفاقية دوجري',
                      style: TextStyle(
                        color: DughryColors.textLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _submitForm,
            style: ElevatedButton.styleFrom(
              backgroundColor: DughryColors.silverPrimary,
              foregroundColor: DughryColors.royalNavyDeep,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text(
              'إرسال الطلب',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
